extends RefCounted
## HOLLOWAY / WORK LOG LOADER
## Only the displayed record is corrupted. Saved rosters and Condition never change.

const FieldEventData = preload("res://scripts/field_event_data.gd")
const SHIFT_TIMES := {"DAY": "06:14", "NIGHT": "15:42", "GRAVEYARD": "23:08"}
const SHIFTS := ["DAY", "NIGHT", "GRAVEYARD"]

# EDIT ANOMALIES HERE.
# Key = operational day / shift (NOT the day the roster is submitted).
# Each key contains an ARRAY. Multiple anomalies in the SAME shift are allowed.
# case_id must match GameState.INVESTIGATION_CASES exactly.
# Remove an item to disable it. Never edit the real roster to simulate an error.
const ATTENDANCE_ANOMALIES := {
	"5/GRAVEYARD": [
		{"type": "wrong_submitter", "case_id": "D05_SECURITY_AUTHOR"}
	],
	"6/NIGHT": [
		{"type": "corrupt_submitter", "case_id": "D06_CORRUPT_AUTHOR"},
		{"type": "duplicate", "case_id": "D06_ATTENDANCE"}
	],
	"7/DAY": [
		{"type": "wrong_submitter", "case_id": "D07_PORT_AUTHOR"}
	],
	"8/NIGHT": [
		{"type": "unknown_person", "name": "Elian R.", "case_id": "D08_UNKNOWN_PERSON"}
	],
	"9/GRAVEYARD": [
		{"type": "duplicate", "case_id": "D09_ATTENDANCE"}
	],
	"10/DAY": [
		{"type": "off_shift_person", "case_id": "D10_OFF_SHIFT"}
	],
	"12/GRAVEYARD": [
		{"type": "corrupt_submitter", "case_id": "D12_CORRUPT_AUTHOR"}
	],
	"13/DAY": [
		{"type": "unknown_person", "name": "Leh C.", "case_id": "D13_UNKNOWN_PERSON"}
	]
}

static func _load_report(day: int, site: String) -> Dictionary:
	var path: String = "res://data/work_log/D%d/%s.json" % [day, site]
	if not FileAccess.file_exists(path):
		push_warning("Missing Work Log JSON: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Invalid Work Log JSON: " + path)
		return {}
	return parsed

static func _writer_field(author: Dictionary, field: String, actual_staff: Array[String]) -> String:
	var suffix: String = "_with_vincent" if actual_staff.has("Vincent G.") else "_without_vincent"
	var variant_field: String = field + suffix
	if author.has(variant_field):
		return str(author[variant_field]).strip_edges()
	return str(author.get(field, "")).strip_edges()

static func _text_for_report(document: Dictionary, writer: String, actual_staff: Array[String]) -> String:
	var lines: Array[String] = []
	lines.append("Checklist")
	for item in document.get("checklist", []):
		lines.append(str(item))

	var notes: String = str(document.get("additional_notes", "")).strip_edges()
	# Shared document notes: visible regardless of which employee wrote the log.
	for raw_anomaly in document.get("text_anomalies", []):
		if not raw_anomaly is Dictionary:
			continue
		var anomaly_text: String = str(raw_anomaly.get("text", "")).strip_edges()
		if not anomaly_text.is_empty():
			notes += (" " if not notes.is_empty() else "") + anomaly_text
	if not notes.is_empty():
		lines.append("")
		lines.append("Additional Notes")
		lines.append(notes)

	var staff_sections: Dictionary = document.get("personnel", {})
	var author: Dictionary = staff_sections.get(writer, {})
	var summary: String = _writer_field(author, "activity_summary", actual_staff)
	lines.append("")
	lines.append("Activity Summary")
	lines.append(summary if not summary.is_empty() else "No individual summary submitted.")
	var remarks: String = _writer_field(author, "personal_remarks", actual_staff)
	if not remarks.is_empty():
		lines.append("")
		lines.append("Personal Remarks")
		lines.append(remarks)
	return "\n".join(lines)

static func _other_shift_employee(roster: Dictionary, current_shift: String, actual_staff: Array[String]) -> String:
	for other_shift in SHIFTS:
		if other_shift == current_shift:
			continue
		for candidate_raw in roster.get(other_shift, []):
			var candidate: String = str(candidate_raw)
			if not candidate.is_empty() and not actual_staff.has(candidate):
				return candidate
	return ""

static func _corrupt_name(name: String) -> String:
	if name.length() < 3:
		return name + "▒"
	return name.substr(0, 2) + "▒" + name.substr(3)

static func records_for_roster(operational_day: int, roster: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for shift in SHIFTS:
		var staff: Array = roster.get(shift, [])
		if staff.is_empty():
			continue

		var assignment: Dictionary = FieldEventData.get_shift_assignment(operational_day, shift)
		var location: String = str(assignment.get("location", ""))
		if location.is_empty():
			push_warning("No location defined for day %d / %s" % [operational_day, shift])
			continue
		var document: Dictionary = _load_report(operational_day, location)
		if document.is_empty():
			continue
		if str(document.get("shift", "")) != shift:
			push_warning("Work Log shift mismatch: day %d / %s" % [operational_day, shift])
			continue

		var writer: String = str(staff[0])
		var actual_staff: Array[String] = []
		for employee_id in staff:
			actual_staff.append(str(employee_id))

		# Important: these values are display copies, not the official roster.
		var visible_staff: Array[String] = []
		visible_staff.append_array(actual_staff)
		var submitted_by: String = writer
		var case_ids: Array[String] = []
		var display_key: String = "%d/%s" % [operational_day, shift]
		var anomalies: Array = ATTENDANCE_ANOMALIES.get(display_key, [])

		for anomaly_data in anomalies:
			if typeof(anomaly_data) != TYPE_DICTIONARY:
				continue
			var anomaly: Dictionary = anomaly_data
			var mode: String = str(anomaly.get("type", ""))
			var applied: bool = false

			match mode:
				"duplicate":
					if not visible_staff.is_empty():
						visible_staff.insert(1, visible_staff[0])
						applied = true
				"wrong_submitter":
					var other_writer: String = _other_shift_employee(roster, shift, actual_staff)
					if not other_writer.is_empty():
						submitted_by = other_writer
						applied = true
				"unknown_person":
					var unknown: String = str(anomaly.get("name", "")).strip_edges()
					if not unknown.is_empty() and not actual_staff.has(unknown):
						visible_staff.insert(mini(1, visible_staff.size()), unknown)
						applied = true
				"off_shift_person":
					var other_attendee: String = _other_shift_employee(roster, shift, actual_staff)
					if not other_attendee.is_empty():
						visible_staff.append(other_attendee)
						applied = true
				"corrupt_submitter":
					var new_submitter: String = _corrupt_name(submitted_by)
					if new_submitter != submitted_by:
						submitted_by = new_submitter
						applied = true
				"missing_person":
					if not visible_staff.is_empty():
						visible_staff.remove_at(0)
						applied = true

			if applied:
				var new_id: String = str(anomaly.get("case_id", ""))
				if not new_id.is_empty() and not case_ids.has(new_id):
					case_ids.append(new_id)

		var time_str: String = str(document.get("time", "")).strip_edges()
		if time_str.is_empty():
			time_str = str(SHIFT_TIMES.get(shift, "--:--"))
		var title_str: String = str(document.get("task", assignment.get("public_assignment", "Activity record")))
		var body_text: String = _text_for_report(document, writer, actual_staff)
		result.append({
			"key": "D%02d/%s/%s" % [operational_day, shift, writer],
			"day": operational_day,
			"shift": shift,
			"time": time_str,
			"title": title_str,
			"employee": submitted_by,
			"personnel_present": visible_staff,
			"actual_roster": actual_staff,
			"status": "FILED",
			"source": "FIELD OPERATIONS",
			"location": location,
			"observation_ids": document.get("observation_ids", []),
			"task": document.get("task", ""),
			"body": body_text,
			"body_case_spans": _body_case_spans(document, body_text),
			# This ID is not shown in the UI; it verifies the saved attachment.
			"attendance_case_ids": case_ids
		})
	return result

# Canonical attendance text and name spans use the same section-relative
# character offsets as Work Log's highlighter. Never match body keywords.
static func _attendance_block(record: Dictionary) -> String:
	var lines: Array[String] = ["Personnel Present:"]
	for employee_id in record.get("personnel_present", []):
		lines.append(str(employee_id))
	lines.append("Submitted By: " + str(record.get("employee", "")))
	return "\n".join(lines)

static func _attendance_records(history: Array) -> Dictionary:
	var result: Dictionary = {}
	for saved in history:
		if not saved is Dictionary:
			continue
		var operational_day: int = int(saved.get("operational_day", int(saved.get("day", 0)) + 1))
		if operational_day < 1 or operational_day > 14:
			continue
		var roster: Dictionary = saved.get("board", {})
		for record in records_for_roster(operational_day, roster):
			result[str(record["key"])] = record
	return result

# A position-aware excerpt must exactly match its source. Legacy excerpts
# without an anchor may match a full block or an unambiguous occurrence.
static func _evidence_start(item: Dictionary, expected: String) -> int:
	var quote: String = str(item.get("excerpt", "")).strip_edges()
	if quote.is_empty():
		return -1
	var start: int = int(item.get("anchor_start", -1))
	if start >= 0:
		return start if start + quote.length() <= expected.length() and expected.substr(start, quote.length()) == quote else -1
	start = expected.find(quote)
	if start < 0 or expected.find(quote, start + 1) >= 0:
		return -1
	return start

# Each case has independent target spans; either occurrence of a duplicate
# counts, but a normal attendee or the header never proves another case.
static func _case_spans(record: Dictionary) -> Array[Dictionary]:
	var spans: Array[Dictionary] = []
	var staff: Array = record.get("personnel_present", [])
	var actual: Array = record.get("actual_roster", [])
	var key: String = "%d/%s" % [int(record["day"]), str(record["shift"])]
	var anomalies: Array = ATTENDANCE_ANOMALIES.get(key, [])
	var active_cases: Array = record.get("attendance_case_ids", [])
	for anomaly in anomalies:
		var case_id: String = str(anomaly.get("case_id", ""))
		if not active_cases.has(case_id):
			continue
		var mode: String = str(anomaly.get("type", ""))
		var cursor: int = "Personnel Present:\n".length()
		for raw_name in staff:
			var employee_name: String = str(raw_name)
			var target: bool = false
			match mode:
				"duplicate":
					target = staff.count(raw_name) > actual.count(raw_name) and actual.has(raw_name)
				"unknown_person":
					target = employee_name == str(anomaly.get("name", "")) and not actual.has(raw_name)
				"off_shift_person":
					target = not actual.has(raw_name)
			if target:
				spans.append({"case_id": case_id, "start": cursor, "end": cursor + employee_name.length()})
			cursor += employee_name.length() + 1
		if mode == "wrong_submitter" or mode == "corrupt_submitter":
			var author: String = str(record.get("employee", ""))
			if not author.is_empty() and not actual.has(author):
				var author_start: int = cursor + "Submitted By: ".length()
				spans.append({"case_id": case_id, "start": author_start, "end": author_start + author.length()})
	return spans

# Text anomalies are editorial metadata. The evidence MUST occur inside the
# exact displayed anomaly sentence, and that sentence must be unique in the body.
# For explicit contradictions, the configured checklist row is also evidence.
static func _body_case_spans(document: Dictionary, body_text: String) -> Array[Dictionary]:
	var spans: Array[Dictionary] = []
	for raw_anomaly in document.get("text_anomalies", []):
		if not raw_anomaly is Dictionary:
			continue
		var sentence: String = str(raw_anomaly.get("text", "")).strip_edges()
		var evidence: String = str(raw_anomaly.get("evidence", sentence)).strip_edges()
		var case_id: String = str(raw_anomaly.get("case_id", ""))
		if sentence.is_empty() or evidence.is_empty() or case_id.is_empty():
			continue
		var sentence_start: int = body_text.find(sentence)
		var evidence_offset: int = sentence.find(evidence)
		if sentence_start < 0 or evidence_offset < 0 or body_text.find(sentence, sentence_start + 1) >= 0:
			push_warning("Invalid or ambiguous Work Log text anomaly: " + case_id)
			continue
		if sentence.find(evidence, evidence_offset + 1) >= 0:
			push_warning("Ambiguous evidence within anomaly: " + case_id)
			continue
		var span_start: int = sentence_start + evidence_offset
		spans.append({"case_id": case_id, "start": span_start, "end": span_start + evidence.length()})
		var checklist: Array = document.get("checklist", [])
		var row_index: int = int(raw_anomaly.get("checklist_index", -1))
		if row_index >= 0 and row_index < checklist.size():
			var row: String = str(checklist[row_index])
			var row_start: int = body_text.find(row)
			if row_start >= 0 and body_text.find(row, row_start + 1) < 0:
				var row_prefix: int = 4 if row.begins_with("[") and row.substr(2, 2) == "] " else 0
				spans.append({"case_id": case_id, "start": row_start + row_prefix, "end": row_start + row.length()})
	return spans

# A real selection may miss up to TWO characters IN TOTAL at either edge.
# At least three characters (or the entire shorter target) and 60% of the
# target must be selected. Source/day/text/anchor still have to match exactly.
static func _covers_span(start: int, end: int, span: Dictionary) -> bool:
	var target_start: int = int(span["start"])
	var target_end: int = int(span["end"])
	var target_length: int = target_end - target_start
	if target_length <= 0:
		return false
	var overlap: int = maxi(0, mini(end, target_end) - maxi(start, target_start))
	return overlap >= mini(3, target_length) and overlap * 5 >= target_length * 3 and target_length - overlap <= 2

static func _matched_record_cases(items: Array, history: Array, kind: String) -> Array[String]:
	var records: Dictionary = _attendance_records(history)
	var matched: Array[String] = []
	for item in items:
		if str(item.get("kind", "")) != kind:
			continue
		var source_id: String = str(item.get("source_id", ""))
		if not records.has(source_id):
			# Other worklog sections (title, metadata, footer) are not body evidence.
			continue
		var record: Dictionary = records[source_id]
		if int(item.get("source_day", record["day"])) != int(record["day"]):
			continue
		var expected: String = _attendance_block(record) if kind == "attendance" else str(record["body"])
		var start: int = _evidence_start(item, expected)
		if start < 0:
			if OS.is_debug_build():
				print("[REPORT QA v3] invalid anchor: ", item)
			continue
		var quote: String = str(item.get("excerpt", "")).strip_edges()
		var end: int = start + quote.length()
		if kind == "attendance" and start == 0 and quote == expected:
			for raw_id in record.get("attendance_case_ids", []):
				var case_id: String = str(raw_id)
				if not matched.has(case_id):
					matched.append(case_id)
			continue
		var spans: Array = _case_spans(record) if kind == "attendance" else record.get("body_case_spans", [])
		for span in spans:
			var case_id: String = str(span["case_id"])
			if _covers_span(start, end, span) and not matched.has(case_id):
				matched.append(case_id)
	return matched

static func matched_attendance_cases(items: Array, history: Array) -> Array[String]:
	return _matched_record_cases(items, history, "attendance")

static func matched_body_cases(items: Array, history: Array) -> Array[String]:
	return _matched_record_cases(items, history, "worklog")

# Only a report consisting entirely of verified, complete, normal attendance
# blocks is demonstrably false. All partial or unverifiable claims are pending.
static func is_false_attendance_report(items: Array, history: Array) -> bool:
	if items.is_empty():
		return false
	var records: Dictionary = _attendance_records(history)
	for item in items:
		if str(item.get("kind", "")) != "attendance":
			return false
		var source_id: String = str(item.get("source_id", ""))
		if not records.has(source_id):
			return false
		var record: Dictionary = records[source_id]
		if int(item.get("source_day", record["day"])) != int(record["day"]):
			return false
		if not record.get("attendance_case_ids", []).is_empty():
			return false
		var expected: String = _attendance_block(record)
		if _evidence_start(item, expected) != 0 or str(item.get("excerpt", "")).strip_edges() != expected:
			return false
	return true
