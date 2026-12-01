extends Node
## Main state and balancing data. The planner on Day N schedules operations on Day N+1.
## Edit SHIFT_DEMANDS, SHIFT_COSTS, SHIFT_AFFINITY, and daily directives here.
signal roster_changed
signal day_changed
signal notice(message: String)
signal weather_changed
signal approval_changed
signal profile_requested(employee_id: String)
signal mail_changed
signal condition_changed
signal ending_changed
# Fired when the player deliberately opens a final letter. Connect ending here
signal ending_sequence_requested(ending_id: String)
signal login_changed
signal clockout_requested

const MailContent = preload("res://scripts/mail_content.gd")
const DailyDirectives = preload("res://scripts/daily_directives.gd")
const FieldEventData = preload("res://scripts/field_event_data.gd")
const WorkLogText = preload("res://scripts/worklog_text.gd")
const ProfileData = preload("res://scripts/personnel_profile_data.gd")
# Work skill adjusts fatigue, independently of an employee's requested shift.
const SKILL_COST_MODIFIERS := {"EXCELLENT": -10, "GOOD": -5, "NORMAL": 0, "LIMITED": 8}
const TOTAL_DAYS := 14
const MAX_CONFIRMED_FALSE_REPORTS := 5

# flag events---------
const RECRUITMENT_TARGET := 14

const INVESTIGATION_CASES := [
	"D05_SECURITY_AUTHOR",
	"D06_CORRUPT_AUTHOR",
	"D06_ATTENDANCE",
	"D07_PORT_AUTHOR",
	"D08_UNKNOWN_PERSON",
	"D09_ATTENDANCE",
	"D10_OFF_SHIFT",
	"D12_CORRUPT_AUTHOR",
	"D13_UNKNOWN_PERSON",
	"MAIL_MEME_01",
	"MAIL_MEME_02",
    "MAIL_ADELINE",
	"D09_DIVINE_CHECKLIST",
	"D11_SEAL_CHECKLIST",
	"D12_BODY_CORRUPTION",
	"D13_ADELINE_MENTION",
	"D14_INJURY_CHECKLIST"
]
const OBSERVATION_CASE_MAP := {
	"observed_meme_01": "MAIL_MEME_01",
	"observed_meme_02": "MAIL_MEME_02",
	"observed_adeline_corrupted_mail": "MAIL_ADELINE"
}

# An optional marked excerpt from these threads belongs to the *same*
# mail anomaly already observed when the player opens the thread.
# No keyword list; the saved selection must appear in its source letter.
const MAIL_REPORT_THREADS := {
	"story__meme_01": "observed_meme_01",
	"story__meme_02": "observed_meme_02",
	"story__adeline_corrupted_mail": "observed_adeline_corrupted_mail"
}
#---------

const SAVE_PATH := "user://shiftwork_v2_save.json"
const MANUAL_SAVE_PATH := "user://holloway_manual_slot.json"
const MANUAL_MAIL_PATH := "user://holloway_manual_story_mail.json"
const STORY_MAIL_SAVE_PATH := "user://holloway_story_mail_v1.json"
const BASE_IDS := ["Vincent G.", "Henri G.", "Aston M.", "Vita S.", "Adeline W."]
const ZONES := ["POOL", "DAY", "NIGHT", "GRAVEYARD"]
const SHIFTS := ["DAY", "NIGHT", "GRAVEYARD"]
const SHIFT_JOBS := {"DAY":"FRONT DESK", "NIGHT":"HANDOVER", "GRAVEYARD":"OBSERVATION"}
const EMPLOYEES := {
	"Vincent G.": {"name":"Vincent G.", "full_name":"Vincent G.", "birthday":"March 30", "birthplace":"Zundert, Netherlands", "number":"B-#2993", "department":"Field Operations", "portrait":"res://assets/portraits/vincent.png"},
	"Henri G.": {"name":"Henri G.", "full_name":"Henri G.", "birthday":"June 7", "birthplace":"Paris, France", "number":"B-#3055", "department":"Field Operations", "portrait":"res://assets/portraits/henri.png"},
	"Aston M.": {"name":"Aston M.", "full_name":"Aston M.", "birthday":"July 24", "birthplace":"Ivančice, Czechia", "number":"B-#1203", "department":"Field Operations", "portrait":"res://assets/portraits/aston.png"},
	"Vita S.": {"name":"Vita S.", "full_name":"Vita S.", "birthday":"March 9", "birthplace":"Knole, United Kingdom", "number":"C-#4020", "department":"Field Operations", "portrait":"res://assets/portraits/vita.png"},
	"Adeline W.": {"name":"Adeline W.", "full_name":"Adeline W.", "birthday":"January 25", "birthplace":"London, United Kingdom", "number":"B-#7308", "department":"Field Operations", "portrait":"res://assets/portraits/vegi.png"},
	"Luciano D.": {"name":"Luciano D.", "full_name":"Luciano D.", "birthday":"August 26", "birthplace":"London, United Kingdom", "number":"A-#0029", "department":"Field Operations", "portrait":"res://assets/portraits/luciano.png"},
	"Min-Jun C.": {"name":"Min-Jun C.", "full_name":"Min-Jun C.", "birthday":"October 14", "birthplace":"Seoul, Korea", "number":"C-#2134", "department":"Field Operations", "portrait":"res://assets/portraits/minjun.png"}
}
const DAY_TITLES := [
	"ORIENTATION", "PREFERRED HOURS", "HANDOVER", "RELIEF ARRIVES", "PERSONNEL REVIEW", "ADDITIONAL INTAKE", "DOUBLE COVERAGE",
	"OVERLAPPING ASSIGNMENTS", "OVERLAP", "PRESENCE REVIEW", "MISSING RECORD", "LAST RELIEF SHIFT", "TRANSFER", "CONTINUITY"
]
const MORNING_NOTES := [
	"Please refer to the handbook if you have any questions about roster procedures.",
	"Shift preferences should be submitted through Internal Mail.",
	"A handover report requires confirmation from the previous shift.",
	"Please check leave requests before finalising today's roster.",
	"Relief arrangements have been updated. Check employee IDs before assigning shifts.",
	"Min-Jun C. is scheduled to begin work today. Please review his personnel file.",
	"Please ensure that each employee is assigned to one shift only.",
	"Some personnel records have been revised. Review the latest information before proceeding.",
	"Please verify the witness list against the current personnel directory.",
	"Shift changes should be reflected in both the roster and attendance records.",
	"Please check the active directory before making further assignments.",
	"Today's relief assignment is the final one under the current arrangement.",
	"Luciano D.'s transfer has been processed. Please update any remaining records.",
	"Please complete the allocation review before submitting the roster."
]

const AFTER_NOTES := [
	"Orientation has been completed. No further action is required.",
	"Please note that personal requests do not constitute official scheduling instructions.",
	"The previous attendance report has been amended.",
	"The leave request has been received. Approval is pending.",
	"Temporary intake arrangements have been concluded.",
	"An additional field officer has completed orientation.",
	"Please check both sign-in sheets before closing the daily report.",
	"A discrepancy was found between the local and server copies of the roster.",
	"The witness statement has been filed. Personnel details could not be verified.",
	"Attendance records have been received. Both entries have been retained.",
	"The employee's workstation has not yet been reassigned.",
	"The final relief assignment has been marked as completed.",
	"The transfer has been approved. Further details are unavailable.",
    "Employee #000 has been included in the next roster."
]
# 角色對班表的耐受度
const DEMANDS := DailyDirectives.DEMANDS
const SHIFT_COSTS := {
	"Vincent G.":   {"DAY":6, "NIGHT":14, "GRAVEYARD":28},
	"Henri G.":  {"DAY":28, "NIGHT":13, "GRAVEYARD":6},
	"Aston M.": {"DAY":12, "NIGHT":6, "GRAVEYARD":26},
	"Vita S.":   {"DAY":12, "NIGHT":7, "GRAVEYARD":26},
	"Adeline W.":  {"DAY":14, "NIGHT":23, "GRAVEYARD":7},
	"Luciano D.":   {"DAY":5, "NIGHT":5, "GRAVEYARD":8},
	"Min-Jun C.": {"DAY":11, "NIGHT":9, "GRAVEYARD":27}
}
const REST_BONUS := 20

const SOFT_REQUESTS := {}

var day: int = 1
var board: Dictionary = {}
var history: Array = []
var day_approved: bool = false
var clocked_in_day: int = 0 # Last day CLOCK IN was confirmed. Stored in save.
var week_finished: bool = false
var ending: String = "" # FIELD / TERMINATED / REVIEW / COMPLETE / RECRUITED
var ending_sequence_started: bool = false
var recruitment_offered: bool = false
var confirmed_case_ids: Dictionary = {} # unique case_id -> first confirmation day
var weather_override: String = ""
var personal_notes: Dictionary = {}
var notepad_text: String = ""
var conditions: Dictionary = {}  # employee_id -> integer 0..100
var reply_choices: Dictionary = {}  # kept for compatibility with earlier saves
var typed_replies: Dictionary = {}  # letter id -> scripted outgoing acknowledgement (legacy field)
var ignored_replies: Dictionary = {}  # letter id -> true; unanswered by clock-out
var login_name: String = ""  # chosen at the first Holloway OS login; local save only
var self_profile: Dictionary = {}  # voluntary #000 dossier; a separate narrative action
var mail_seen: Dictionary = {}  # unique letter id -> true
var apps_opened_day: Dictionary = {} # app id -> last workday inspected
var disciplinary_marks: int = 0
var confirmed_false_report_ids: Dictionary = {}  # idempotent supervisor confirmations only

var flagged_evidence: Array = []
var incident_reports: Array = []

var pending_followups: Array = []
var delivered_followups: Array = []
var mail_story_events: Dictionary = {}  # event_name -> first observed workday
var _followup_save_elapsed: float = 0.0

var _last_mail_timestamp: float = 0.0

func next_mail_timestamp() -> float:
	_last_mail_timestamp = maxf(Time.get_unix_time_from_system(), _last_mail_timestamp + 0.000001)
	return _last_mail_timestamp

func _ready() -> void:
	if not load_game():
		_init_conditions()
		_fresh_board()

# ===============================================================
# 信件管理
# ===============================================================
func _queue_followup(reply_id: String) -> void:
	var plan: Dictionary = MailContent.followup_plan(reply_id)
	if plan.is_empty():
		return
	var followup_id: String = str(plan["id"])
	for existing in pending_followups:
		if str(existing.get("id", "")) == followup_id:
			return
	for existing in delivered_followups:
		if str(existing.get("id", "")) == followup_id:
			return

	var item: Dictionary = plan.duplicate(true)
	var mode: String = str(item.get("mode", "delay"))
	item["queued_day"] = day
	item["ready_day"] = day
	if mode == "next_day":
		item["ready_day"] = day + maxi(1, int(item.get("days", 1)))
	elif mode == "event":
		item["ready_day"] = maxi(day, int(item.get("earliest_day", day)))
	else:
		item["mode"] = "delay"
		var low: float = maxf(0.0, float(item.get("min_seconds", 20.0)))
		var high: float = maxf(low, float(item.get("max_seconds", 45.0)))
		item["remaining_seconds"] = randf_range(low, high)
	pending_followups.append(item)
	_deliver_ready_followups()

func _deliver_ready_followups() -> bool:
	var waiting: Array = []
	var changed := false
	for item in pending_followups:
		var mode: String = str(item.get("mode", "delay"))
		var ready: bool = day >= int(item.get("ready_day", day))
		if mode == "delay":
			ready = ready and float(item.get("remaining_seconds", 0.0)) <= 0.0
		elif mode == "event":
			ready = ready and mail_story_events.has(str(item.get("event", "")))
		if ready:
			# One delivered mail item, later rendered in the same conversation.
			delivered_followups.append({
				"id": str(item["id"]), "thread_id": str(item["thread_id"]),
				"day": day, "received_at":next_mail_timestamp(), "from": str(item["from"]),
				"subject": str(item["subject"]), "body": str(item["body"])
			})
			changed = true
		else:
			waiting.append(item)
	pending_followups = waiting
	return changed

func _process(delta: float) -> void:
	if pending_followups.is_empty():
		return
	var ticking := false
	for i in range(pending_followups.size()):
		var item: Dictionary = pending_followups[i]
		if str(item.get("mode", "")) != "delay":
			continue
		item["remaining_seconds"] = maxf(0.0, float(item.get("remaining_seconds", 0.0)) - delta)
		pending_followups[i] = item
		ticking = true
	if _deliver_ready_followups():
		save_game()
		mail_changed.emit()
		_followup_save_elapsed = 0.0
	elif ticking:
		_followup_save_elapsed += delta
		if _followup_save_elapsed >= 5.0:
			_followup_save_elapsed = 0.0
			save_game()

# 紀錄動作
func record_mail_event(event_id: String) -> void:
	if event_id.is_empty():
		return
	if not mail_story_events.has(event_id):
		mail_story_events[event_id] = day
	# Opening an unusual mail thread counts once as an observation.
	# It is not an Attendance incident report and cannot count as a false report.
	if OBSERVATION_CASE_MAP.has(event_id):
		confirm_investigation_case(str(OBSERVATION_CASE_MAP[event_id]), false)
	var changed: bool = _deliver_ready_followups()
	save_game()
	if changed:
		mail_changed.emit()

# 關於回信
func _advance_followups_to_next_day() -> void:
	for i in range(pending_followups.size()):
		var item: Dictionary = pending_followups[i]
		if str(item.get("mode", "")) == "delay":
			item["mode"] = "next_day"
			item["ready_day"] = day
			item.erase("remaining_seconds")
			pending_followups[i] = item
	_deliver_ready_followups()

func _init_conditions() -> void:
	conditions.clear()
	for id in EMPLOYEES.keys():
		conditions[id] = 100

func condition_for(id: String) -> int:
	return clampi(int(conditions.get(id, 100)), 0, 100)

func affinity(id: String, shift: String) -> String:
	var cost: int = int(SHIFT_COSTS.get(id, {}).get(shift, 14))
	if cost <= 8:
		return "GOOD"
	if cost <= 15:
		return "NORMAL"
	return "POOR"

func condition_change(id: String, shift: String) -> int:

	if not SHIFTS.has(shift):
		return 0
	var base_cost: int = int(SHIFT_COSTS.get(id, {}).get(shift, 14))
	var assignment: Dictionary = FieldEventData.get_shift_assignment(day + 1, shift)
	var tasks: Array = assignment.get("tasks", [])
	var modifier: int = 0
	if not tasks.is_empty() and tasks[0] is Dictionary:
		var primary_skill: String = str(tasks[0].get("primary_skill", ""))
		var profile: Dictionary = ProfileData.get_profile(id)
		var ratings: Dictionary = profile.get("performance_assessment", {})
		var rating: String = str(ratings.get(primary_skill, "NORMAL")).to_upper()
		modifier = int(SKILL_COST_MODIFIERS.get(rating, 0))

	var cost: int = clampi(base_cost + modifier, 3, 32)

	cost += 3 if day <= 3 else (6 if day <= 10 else 8) #工作負荷量

	if id == "Luciano D." and required(shift) >= 2 and staff_on(shift).size() == 1 and staff_on(shift).has(id):
		cost += DailyDirectives.SOLO_COST
	return -cost #lool社畜

func _fresh_board() -> void:
	board = {"POOL":[], "DAY":[], "NIGHT":[], "GRAVEYARD":[]}
	for id in active_ids():
		board["POOL"].append(id)

func active_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in BASE_IDS:
		if day >= 11 and id == "Adeline W.":
			continue
		ids.append(id)
	if day >= 4 and day <= 11:
		ids.append("Luciano D.")
	if day >= 6:
		ids.append("Min-Jun C.")
	return ids

func can_schedule(id: String) -> bool:
	return active_ids().has(id) and condition_for(id) > 0 and not day_approved and not week_finished

func zone_ids(zone: String) -> Array:
	return board.get(zone, [])

func assigned_shift(id: String) -> String:
	for shift in SHIFTS:
		if zone_ids(shift).has(id):
			return shift
	return "OFF"


func assigned_location(id: String) -> String:
	var shift: String = assigned_shift(id)
	if shift == "OFF":
		return ""
	var assignment: Dictionary = FieldEventData.get_shift_assignment(day + 1, shift)
	return str(assignment.get("location", ""))

func staff_on(shift: String) -> Array[String]:
	var result: Array[String] = []
	for id in zone_ids(shift):
		result.append(str(id))
	return result

func coverage(shift: String) -> int:
	var count: int = 0
	for id in staff_on(shift):
		count += 2 if id == "Luciano D." else 1
	return count

func required(shift: String) -> int:
	var index: int = SHIFTS.find(shift)
	return int(DailyDirectives.DEMANDS[day - 1][index]) if index >= 0 else 0

func eligible_capacity() -> int:
	var count: int = 0
	for id in active_ids():
		if condition_for(id) > 0:
			count += 2 if id == "Luciano D." else 1
	return count

func minimum_capacity() -> int:
	var required_total: int = 0
	for shift in SHIFTS:
		required_total += required(shift)
	return required_total

func staffing_emergency() -> bool:
	return not DailyDirectives.exists(_directive_eligible(), DailyDirectives.DEMANDS[day - 1], _daily_directives())

func move_employee(id: String, target_zone: String, target_index: int = -1) -> void:
	if not can_schedule(id) or not ZONES.has(target_zone):
		return
	var old_zone: String = ""
	var old_index: int = -1
	for zone in ZONES:
		var i: int = zone_ids(zone).find(id)
		if i >= 0:
			old_zone = zone
			old_index = i
			break
	if old_index < 0:
		return
	if old_zone == target_zone and target_index > old_index:
		target_index -= 1
	board[old_zone].remove_at(old_index)
	if target_index < 0 or target_index > zone_ids(target_zone).size():
		board[target_zone].append(id)
	else:
		board[target_zone].insert(target_index, id)
	save_game()
	roster_changed.emit()

func reset_board(emit_change: bool = true) -> void:
	if day_approved or week_finished:
		return
	_fresh_board()
	save_game()
	if emit_change:
		roster_changed.emit()

func get_note(id: String) -> String:
	return str(personal_notes.get(id, ""))

func set_note(id: String, note: String) -> void:
	personal_notes[id] = note.substr(0, 120)
	save_game()

func staff_status(id: String) -> String:
	if id == "Luciano D." and day < 4:
		return "TRANSFER PENDING / ARRIVES DAY 04"
	if id == "Luciano D." and day > 11:
		return "TRANSFERRED / FILE CLOSED"
	if id == "Luciano D.":
		return "ACTIVE / TEMPORARY RELIEF"
	if id == "Adeline W." and day >= 11:
		return "RECORD UNAVAILABLE"
	if condition_for(id) == 0:
		return "UNAVAILABLE / MANDATORY REST"
	if id == "Min-Jun C." and day < 6:
		return "INTAKE PENDING / DAY 06"
	if id == "Min-Jun C." and day >= 11:
		return "ACTIVE"
	if id == "Aston M." and day >= 10:
		return "ACTIVE"
	return "ACTIVE"

func biography(id: String) -> String:
	return str(EMPLOYEES[id].get("note", ""))

func rules() -> Array[String]:
	var result: Array[String] = []
	for shift in SHIFTS:
		var location_data: Dictionary = FieldEventData.get_shift_assignment(day + 1, shift)
		var location_name: String = str(location_data.get("location", "UNASSIGNED"))
		result.append("%s / %s: %d coverage unit(s)." % [shift, FieldEventData.display_location(location_name), required(shift)])
	result.append("If Vita works, a second PERSON must share her shift.")
	result.append("Unavailable personnel must not be assigned to duty.")
	for rule in _daily_directives():
		result.append(str(rule["text"]))
	return result

func _check_if_available(errors: Array[String], id: String, shift: String) -> void:
	if condition_for(id) > 0 and active_ids().has(id) and assigned_shift(id) != shift:
		errors.append("%s must work %s." % [EMPLOYEES[id]["name"], shift])

func validate() -> Array[String]:
	var errors: Array[String] = []
	var eligible: Array = _directive_eligible()
	var seen: Array = []
	for shift in SHIFTS:
		if coverage(shift) < required(shift):
			errors.append("%s: %d/%d effective staff." % [shift, coverage(shift), required(shift)])
		for id in staff_on(shift):
			if not eligible.has(id):
				errors.append("%s is unavailable." % id)
			if seen.has(id):
				errors.append("%s is assigned more than once." % id)
			seen.append(id)
	if assigned_shift("Vita S.") != "OFF" and staff_on(assigned_shift("Vita S.")).size() < 2:
		errors.append("Vita needs a second physical employee on her shift.")
	for rule in _daily_directives():
		if not DailyDirectives.met(rule, board):
			errors.append(str(rule["text"]))
	return errors

func soft_request() -> Dictionary:
	return SOFT_REQUESTS.get(day, {})

func morning_note() -> String:
	return MORNING_NOTES[day - 1]

func submit_schedule() -> String:
	if week_finished:
		return "This personnel review has been closed. Open Internal Mail."
	if day_approved:
		return "Already approved. Open Attendance to clock out."
	if staffing_emergency():
		trigger_field_ending()
		return "CONTINGENCY PROTOCOL. Insufficient available personnel. Check your mail."
	var problems: Array[String] = validate()
	if not problems.is_empty():
		var report: String = "SCHEDULE REJECTED:\n"
		for issue in problems:
			report += "- " + issue + "\n"
		return report.strip_edges()
	history.append({"day":day, "operational_day":day + 1,
		"board":board.duplicate(true), "condition_before":conditions.duplicate(true)})
	day_approved = true
	_record_roster_mail_events()
	record_mail_event("roster_submitted")
	save_game()
	approval_changed.emit()
	return "Roster filed."

# 關於是否有照信件的要求進行
# The planner on Day N schedules the shifts for Day N+1
func _record_roster_mail_events() -> void:
	if day == 2 and assigned_shift("Vita S.") == "DAY":
		record_mail_event("vita_d3_day_assigned")
	if day == 7:
		if assigned_shift("Aston M.") == "OFF":
			record_mail_event("aston_d8_rest_granted")
		else:
			record_mail_event("aston_d8_rest_denied")
		if assigned_shift("Vita S.") == "OFF" and assigned_shift("Adeline W.") == "OFF":
			record_mail_event("vita_adeline_d8_both_off")
	# These are event-only emails, NOT fixed Day 11 or Day 14 mail.
	if not active_ids().has("Luciano D."):
		return
	var luciano_shift: String = assigned_shift("Luciano D.")
	if luciano_shift == "GRAVEYARD" and history.size() >= 2:
		var previous_record: Dictionary = history[history.size() - 2]
		var previous_board: Dictionary = previous_record.get("board", {})
		if previous_board.get("GRAVEYARD", []).has("Luciano D."):
			record_mail_event("luciano_two_consecutive_graveyards")
	var solo_double_days: int = 0
	for record in history:
		var plan_day: int = int(record.get("day", 0))
		if plan_day < 1 or plan_day > DailyDirectives.DEMANDS.size():
			continue
		var roster: Dictionary = record.get("board", {})
		for i in range(SHIFTS.size()):
			var staff: Array = roster.get(SHIFTS[i], [])
			if staff.size() == 1 and staff.has("Luciano D.") and int(DailyDirectives.DEMANDS[plan_day - 1][i]) >= 2:
				solo_double_days += 1
	if solo_double_days >= 2:
		record_mail_event("luciano_double_coverage_twice")

func _settle_condition_after_work() -> void:
	# Inactive staff also complete a full rest day (e.g. Adeline's D11 absence).
	for id in EMPLOYEES.keys():
		var old: int = condition_for(id)
		var shift: String = assigned_shift(id) if active_ids().has(id) else "OFF"
		if shift == "OFF":
			# Exhausted staff require precisely one complete day off to return to 100.
			conditions[id] = 100  # One full day OFF restores full Condition.
		else:
			conditions[id] = maxi(0, old + condition_change(id, shift))
	condition_changed.emit()

func _resolve_unanswered_mail() -> void:
	# No IGNORE button: an unanswered incoming letter is ignored automatically
	# when the clerk clocks out at the end of the day.
	for letter in MailContent.letters():
		if not bool(letter.get("replyable", false)) or int(letter.get("day", 0)) > day:
			continue
		var letter_id: String = str(letter["id"])
		if not typed_replies.has(letter_id) and not reply_choices.has(letter_id) and not ignored_replies.has(letter_id):
			ignored_replies[letter_id] = true

func clock_in() -> void:
	# Only once for each workday. No day or roster reset.
	if week_finished or clocked_in_day == day:
		return
	clocked_in_day = day
	save_game()

func signed_today() -> bool:
	for record in history:
		if int(record.get("day", -1)) == day and not str(record.get("signed_by", "")).is_empty():
			return true
	return false

func sign_current_day() -> void:
#	Work Log review is a prerequisite for the daily signature.
	if not day_approved or week_finished or clocked_in_day != day or not worklog_review_complete():
		return
	for i in range(history.size() - 1, -1, -1):
		if int(history[i].get("day", -1)) == day:
			history[i]["signed_by"] = login_name if not login_name.is_empty() else "CLERK #000"
			break
	save_game()

# Review metadata travels with the official roster, including manual saves.
func _worklog_review_index() -> int:
	for i in range(history.size() - 1, -1, -1):
		if int(history[i].get("operational_day", int(history[i].get("day", 0)) + 1)) == day:
			return i
	return -1

func current_worklog_keys() -> Array[String]:
	var keys: Array[String] = []
	var index: int = _worklog_review_index()
	if index < 0:
		return keys
	for record in WorkLogText.records_for_roster(day, history[index].get("board", {})):
		var key: String = str(record.get("key", ""))
		if not key.is_empty() and not keys.has(key):
			keys.append(key)
	return keys

func viewed_worklog_count() -> int:
	var index: int = _worklog_review_index()
	if index < 0:
		return 0
	var viewed: Array = history[index].get("worklog_viewed", [])
	var count: int = 0
	for key in current_worklog_keys():
		if viewed.has(key):
			count += 1
	return count

func mark_worklog_viewed(key: String) -> void:
	var index: int = _worklog_review_index()
	if week_finished or index < 0 or not current_worklog_keys().has(key):
		return
	var viewed: Array = history[index].get("worklog_viewed", [])
	if not viewed.has(key):
		viewed.append(key)
		history[index]["worklog_viewed"] = viewed
		save_game()

func worklog_review_complete() -> bool:
	var keys: Array[String] = current_worklog_keys()
	if keys.is_empty():
		return true
	var index: int = _worklog_review_index()
	return index >= 0 and bool(history[index].get("worklog_reviewed", false)) and viewed_worklog_count() == keys.size()

func approve_worklog() -> bool:
	var index: int = _worklog_review_index()
	var keys: Array[String] = current_worklog_keys()
	if week_finished or index < 0 or keys.is_empty() or viewed_worklog_count() != keys.size():
		return false
	history[index]["worklog_reviewed"] = true
	save_game()
	approval_changed.emit()
	return true

func clock_out() -> String:
	if week_finished:
		return "Personnel review closed. Check Internal Mail."
	if clocked_in_day != day or not signed_today():
		return "Sign the daily attendance record first."
	if not worklog_review_complete():
		return "Review and approve today's Activity Records before CLOCK OUT."
	if not day_approved:
		return "Submit a valid schedule first."
#	Both legacy and JSON-thread REPLY buttons expire on clock-out.
	var story_mail: Node = get_node_or_null("/root/StoryMailManager")
	if story_mail != null:
		story_mail.expire_unanswered_on_clock_out()
	_resolve_unanswered_mail()
	_settle_condition_after_work()
	if day == TOTAL_DAYS:
#	Judge the final batch of reports BEFORE deciding which letter to send.
		_deliver_ivan_reviews()
		if ending == "TERMINATED" or disciplinary_marks >= MAX_CONFIRMED_FALSE_REPORTS:
			return "PERSONNEL REVIEW CLOSED. Check Internal Mail."
		week_finished = true
		ending = "REVIEW"  # still waiting for the player's final-mail choice
		ending_sequence_started = false
		recruitment_offered = recruitment_eligible()
		save_game()
		approval_changed.emit()
		mail_changed.emit()
		ending_changed.emit()
		return "ASSESSMENT COMPLETE. New mail has arrived."
	day += 1
	_deliver_ivan_reviews()
	if week_finished:
		save_game()
		mail_changed.emit()
		return "Personnel review closed. Check Internal Mail."
	day_approved = false
	_fresh_board()
	_advance_followups_to_next_day()
#	Normal weather continues through Day 14
	if weather_override == "NO SIGNAL" and ending != "FIELD":
		weather_override = ""
	save_game()
	day_changed.emit()
	roster_changed.emit()
	mail_changed.emit()
	if staffing_emergency():
		trigger_field_ending()
		return "PERSONNEL SHORTAGE. Emergency reassignment letter received."
	notice.emit("DAY %02d / %s: New internal mail." % [day, DAY_TITLES[day - 1]])
	return morning_note()

func trigger_field_ending() -> void:
	if not ending.is_empty():
		return
	week_finished = true
	ending = "FIELD"
	weather_override = "NO SIGNAL"
	save_game()
	weather_changed.emit()
	approval_changed.emit()
	mail_changed.emit()
	ending_changed.emit()

# ===============================================================
# ENDING PROTOTYPE
# ===============================================================
func investigation_count() -> int:
	var total: int = 0
	for case_id in INVESTIGATION_CASES:
		if confirmed_case_ids.has(case_id):
			total += 1
	return total

func recruitment_eligible() -> bool:
	return investigation_count() >= RECRUITMENT_TARGET

func confirm_investigation_case(case_id: String, emit_signal: bool = true) -> bool:
	if not INVESTIGATION_CASES.has(case_id) or confirmed_case_ids.has(case_id):
		return false
	confirmed_case_ids[case_id] = day
	save_game()
	if emit_signal:
		mail_changed.emit()
	return true

func accept_recruitment() -> bool:
	# Final offer is the ONE exception to the normal clock-out reply lock.
	if ending != "REVIEW" or not recruitment_offered or ending_sequence_started:
		return false
	ending = "RECRUITED"
	typed_replies["recruit_offer"] = "I'm interested. Thank you for the offer."
	save_game()
	mail_changed.emit()
	ending_changed.emit()
	return true

func open_final_letter(letter_id: String) -> bool:
#	Called only when the user explicitly clicks a mail thread; marking an automatically-selected preview as read must NOT trigger the ending.
	if ending_sequence_started:
		return false
	var resolved: String = ""
	if letter_id == "end_complete" and ending == "REVIEW":
		ending = "COMPLETE"
		resolved = "COMPLETE"
	elif letter_id == "end_terminated" and ending == "TERMINATED":
		resolved = "TERMINATED"
	elif letter_id == "end_field" and ending == "FIELD":
		resolved = "FIELD"
	elif letter_id == "recruit_offer" and ending == "RECRUITED":
		# Confirmation is in the same conversation. Player reopens it to end.
		resolved = "RECRUITED"
	if resolved.is_empty():
		return false
	ending_sequence_started = true
	save_game()
	ending_sequence_requested.emit(resolved)
	return true

# Debug-only test tools:
func debug_confirm_investigation_case(case_id: String) -> void:
	if OS.is_debug_build():
		confirm_investigation_case(case_id)

func choose_reply(letter_id: String, option_index: int) -> void:
	if reply_choices.has(letter_id) or ignored_replies.has(letter_id) or week_finished:
		return
	reply_choices[letter_id] = option_index
	save_game()
	mail_changed.emit()

func get_text_reply(letter_id: String) -> String:
	return str(typed_replies.get(letter_id, ""))

func send_text_reply(letter_id: String, message: String) -> void:
	if week_finished or typed_replies.has(letter_id) or ignored_replies.has(letter_id) or reply_choices.has(letter_id):
		return
	var cleaned: String = message.strip_edges().substr(0, 240)
	if cleaned.is_empty():
		return
	typed_replies[letter_id] = cleaned
	_queue_followup(letter_id)
	save_game()
	mail_changed.emit()

func ignore_mail(letter_id: String) -> void:
	if week_finished or ignored_replies.has(letter_id) or typed_replies.has(letter_id) or reply_choices.has(letter_id):
		return
	ignored_replies[letter_id] = true
	save_game()
	mail_changed.emit()

func set_login_name(new_name: String) -> void:
	var cleaned: String = new_name.strip_edges().substr(0, 28)
	if cleaned.is_empty():
		return
	login_name = cleaned
	save_game()
	login_changed.emit()
	mail_changed.emit()

func set_self_profile(alias: String, origin: String) -> void:
	var account_name: String = login_name if not login_name.is_empty() else alias.strip_edges().substr(0, 28)
	self_profile = {"alias":account_name, "origin":origin.strip_edges().substr(0, 48), "submitted_day":day}
	save_game()
	mail_changed.emit()

func has_self_profile() -> bool:
	return not str(self_profile.get("alias", "")).is_empty()

func mail_is_read(letter_id: String) -> bool:
	return bool(mail_seen.get(letter_id, false))

func mark_mail_read(letter_id: String) -> void:
	if mail_is_read(letter_id):
		return
	mail_seen[letter_id] = true
	save_game()
	mail_changed.emit()

func mark_mail_thread_read(ids: Array[String]) -> void:
	var changed: bool = false
	for letter_id in ids:
		if not bool(mail_seen.get(letter_id, false)):
			mail_seen[letter_id] = true
			changed = true
	if changed:
		save_game()
		mail_changed.emit()

func unread_count() -> int:
	var count: int = 0
	for letter in MailContent.letters():
		var id: String = str(letter["id"])
#	A player's outgoing message is never an unread incoming email.
		if id.ends_with("_sent"):
			continue
		if not mail_is_read(id):
			count += 1
	return count

func mark_app_seen(app_id: String) -> void:
	if app_id == "mail":
		return
	if app_id == "worklog":
		record_mail_event("worklog_opened")
	apps_opened_day[app_id] = day
	save_game()
	mail_changed.emit()

func app_notice_count(app_id: String) -> int:
	if app_id == "mail":
		return unread_count()
	if app_id == "personnel" and day >= 3 and int(apps_opened_day.get("personnel", 0)) < day:
		return 1
	return 0

func set_weather_override(text_value: String) -> void:
	weather_override = text_value
	weather_changed.emit()
	save_game()

func save_game() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	var data: Dictionary = {
		"version":6, "day":day, "board":board, "history":history,
		"day_approved":day_approved, "clocked_in_day":clocked_in_day, "week_finished":week_finished, "ending":ending,
		"weather":weather_override, "notes":personal_notes, "notepad_text":notepad_text, "conditions":conditions,
		"replies":reply_choices, "typed_replies":typed_replies, "ignored_replies":ignored_replies, "login_name":login_name, "self_profile":self_profile, "mail_seen":mail_seen, "apps_seen":apps_opened_day,
		"disciplinary_marks":disciplinary_marks,
		"confirmed_false_report_ids":confirmed_false_report_ids,
		"flagged_evidence": flagged_evidence,
		"incident_reports": incident_reports,
		"pending_followups":pending_followups,
		"delivered_followups":delivered_followups,
		"mail_story_events":mail_story_events,
		"confirmed_case_ids": confirmed_case_ids,
		"recruitment_offered": recruitment_offered,
		"ending_sequence_started": ending_sequence_started
	}
	file.store_string(JSON.stringify(data))
	file.close()

# These are the stable internal keys used by earlier prototypes.
# Migrate saved data to the new canonical name IDs, including card order.
const LEGACY_ID_MAP := {
	"henry":"Vincent G.", "gustav":"Henri G.", "charles":"Aston M.",
	"diana":"Vita S.", "edward":"Adeline W.", "guest":"Luciano D.",
	"luciano":"Min-Jun C.", "Vegi W.":"Adeline W.", "Vita S":"Vita S."
}
const LEGACY_ZONE_MAP := {"EARLY":"DAY", "LATE":"NIGHT", "GRAVE":"GRAVEYARD"}

func _staff_id(raw_id: Variant) -> String:
	return str(LEGACY_ID_MAP.get(str(raw_id), str(raw_id)))

func _migrate_staff_dict(raw: Dictionary) -> Dictionary:
	var migrated: Dictionary = {}
	for original_key in raw.keys():
		var id: String = _staff_id(original_key)
		if EMPLOYEES.has(id) and not migrated.has(id):
			migrated[id] = raw[original_key]
	return migrated

func _migrate_roster(raw: Dictionary) -> Dictionary:
	var migrated: Dictionary = {"POOL":[], "DAY":[], "NIGHT":[], "GRAVEYARD":[]}
	var visited: Dictionary = {}
	for old_zone in ["POOL", "DAY", "NIGHT", "GRAVEYARD", "EARLY", "LATE", "GRAVE"]:
		for old_id in raw.get(old_zone, []):
			var id: String = _staff_id(old_id)
			if EMPLOYEES.has(id) and not visited.has(id):
				var zone: String = str(LEGACY_ZONE_MAP.get(old_zone, old_zone))
				migrated[zone].append(id)
				visited[id] = true
	return migrated

func _repair_board() -> void:
	var allowed: Array[String] = active_ids()
	var rebuilt: Dictionary = _migrate_roster(board)
	var visited: Dictionary = {}
	for zone in ZONES:
		for id in rebuilt[zone].duplicate():
			if not allowed.has(str(id)):
				rebuilt[zone].erase(id)
			else:
				visited[id] = true
	for id in allowed:
		if not visited.has(id):
			rebuilt["POOL"].append(id)
	board = rebuilt
	for shift in SHIFTS:
		for id in board[shift].duplicate():
			if condition_for(str(id)) == 0:
				board[shift].erase(id)
				board["POOL"].append(id)

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return false
	var version: int = int(parsed.get("version", 0))
	if version not in [2, 3, 4, 5, 6]:
		return false
	_init_conditions()
	day = clampi(int(parsed.get("day", 1)), 1, TOTAL_DAYS)
	history = parsed.get("history", [])
	for i in range(history.size()):
		if history[i] is Dictionary and history[i].get("board", null) is Dictionary:
			history[i]["board"] = _migrate_roster(history[i]["board"])
			if history[i].get("condition_before", null) is Dictionary:
				history[i]["condition_before"] = _migrate_staff_dict(history[i]["condition_before"])
	day_approved = bool(parsed.get("day_approved", false))

	clocked_in_day = int(parsed.get("clocked_in_day", day))
	week_finished = bool(parsed.get("week_finished", false))
	ending = str(parsed.get("ending", "COMPLETE" if week_finished else ""))
	weather_override = str(parsed.get("weather", ""))

	if weather_override == "NO SIGNAL" and ending != "FIELD":
		weather_override = ""
	personal_notes = _migrate_staff_dict(parsed.get("notes", {}))
	notepad_text = str(parsed.get("notepad_text", ""))
	var stored: Dictionary = _migrate_staff_dict(parsed.get("conditions", {}))
	for id in EMPLOYEES.keys():
		conditions[id] = clampi(int(stored.get(id, 100)), 0, 100)
	reply_choices = parsed.get("replies", {})
	typed_replies = parsed.get("typed_replies", {})
	ignored_replies = parsed.get("ignored_replies", {})
	login_name = str(parsed.get("login_name", ""))
	self_profile = parsed.get("self_profile", {})
	if version == 2 and bool(parsed.get("replied", false)):
		reply_choices["Henri_coffee"] = 0

	for map_var in [reply_choices, typed_replies, ignored_replies]:
		if map_var.has("gustav_hello"):
			map_var["Henri_coffee"] = map_var["gustav_hello"]
			map_var.erase("gustav_hello")
		if map_var.has("luciano_intro"):
			map_var["minjun_intro"] = map_var["luciano_intro"]
			map_var.erase("luciano_intro")
	mail_seen = parsed.get("mail_seen", {})
	if mail_seen.has("luciano_intro"):
		mail_seen["minjun_intro"] = mail_seen["luciano_intro"]
		mail_seen.erase("luciano_intro")
	apps_opened_day = parsed.get("apps_seen", {})
	disciplinary_marks = int(parsed.get("disciplinary_marks", 0)) if version >= 5 else 0
	confirmed_false_report_ids = parsed.get("confirmed_false_report_ids", {})
	flagged_evidence = parsed.get("flagged_evidence", [])
	incident_reports = parsed.get("incident_reports", [])
	pending_followups = parsed.get("pending_followups", [])
	delivered_followups = parsed.get("delivered_followups", [])
	mail_story_events = parsed.get("mail_story_events", {})
	confirmed_case_ids = parsed.get("confirmed_case_ids", {})
	recruitment_offered = bool(parsed.get("recruitment_offered", false))
	ending_sequence_started = bool(parsed.get("ending_sequence_started", false))

	for observation_id in OBSERVATION_CASE_MAP.keys():
		if mail_story_events.has(observation_id):
			var case_id: String = str(OBSERVATION_CASE_MAP[observation_id])
			if not confirmed_case_ids.has(case_id):
				confirmed_case_ids[case_id] = int(mail_story_events[observation_id])
	board = parsed.get("board", {})
	_repair_board()
	return true


# ===============================================================
# MANUAL SAVE / LOAD & AUTO SAVE _ not working rn but it's okay...v1.0...
# ===============================================================
func _copy_save_bytes(from_path: String, to_path: String) -> bool:
	if not FileAccess.file_exists(from_path):
		return false
	var file: FileAccess = FileAccess.open(to_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(FileAccess.get_file_as_bytes(from_path))
	file.close()
	return true

func manual_save_available() -> bool:
	return FileAccess.file_exists(MANUAL_SAVE_PATH)

func save_manual_slot() -> String:
	save_game()
	var story: Node = get_node_or_null("/root/StoryMailManager")
	if story != null and story.has_method("flush_progress"):
		story.flush_progress()
	if not _copy_save_bytes(SAVE_PATH, MANUAL_SAVE_PATH):
		return "Could not write the manual save."

	if FileAccess.file_exists(STORY_MAIL_SAVE_PATH):
		if not _copy_save_bytes(STORY_MAIL_SAVE_PATH, MANUAL_MAIL_PATH):
			return "Roster saved, but the mail snapshot could not be written."
	elif FileAccess.file_exists(MANUAL_MAIL_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MANUAL_MAIL_PATH))
	return "Manual save updated (Day %02d)." % day

func load_manual_slot() -> bool:
	if not manual_save_available():
		return false

	var snapshot: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANUAL_SAVE_PATH))
	if not (snapshot is Dictionary):
		return false
	if not _copy_save_bytes(MANUAL_SAVE_PATH, SAVE_PATH):
		return false
	if FileAccess.file_exists(MANUAL_MAIL_PATH):
		if not _copy_save_bytes(MANUAL_MAIL_PATH, STORY_MAIL_SAVE_PATH):
			return false
	elif FileAccess.file_exists(STORY_MAIL_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(STORY_MAIL_SAVE_PATH))
	if not load_game():
		return false
	var story: Node = get_node_or_null("/root/StoryMailManager")
	if story != null and story.has_method("reload_progress_from_disk"):
		story.reload_progress_from_disk()

	get_tree().reload_current_scene()
	return true

# ===============================================================
# EVIDENCE: select any phrase from Activity Records, attendance, or incoming Mail.
# A flagged item is NOT a submitted report and can always be unflagged. _ not working very good rn, nvm
# ===============================================================
func _evidence_id(kind: String, source_id: String, excerpt: String) -> String:
	return (kind + "|" + source_id + "|" + excerpt.strip_edges()).sha256_text().substr(0, 20)

func is_evidence_flagged(kind: String, source_id: String, excerpt: String) -> bool:
	var key: String = _evidence_id(kind, source_id, excerpt)
	for entry in flagged_evidence:
		if str(entry.get("id", "")) == key:
			return true
	return false

func toggle_evidence(kind: String, source_id: String, title: String, excerpt: String, source_day: int) -> bool:
	var quote: String = excerpt.strip_edges().substr(0, 650)
	if quote.is_empty() or source_id.is_empty():
		return false
	var key: String = _evidence_id(kind, source_id, quote)
	for i in range(flagged_evidence.size()):
		if str(flagged_evidence[i].get("id", "")) == key:
			flagged_evidence.remove_at(i)
			save_game()
			return false
	flagged_evidence.append({"id":key, "kind":kind, "source_id":source_id,
		"title":title, "excerpt":quote, "source_day":source_day})
	save_game()
	return true

# Position-aware evidence: independently highlight multiple sentences, even
# when two occurrences have identical text
func toggle_evidence_range(kind: String, source_id: String, title: String, excerpt: String, source_day: int, anchor_start: int) -> bool:
	var quote: String = excerpt.strip_edges()
	if quote.is_empty() or quote.length() > 650 or source_id.is_empty() or anchor_start < 0:
		return false
	var key: String = (kind + "|" + source_id + "|" + str(anchor_start) + "|" + quote).sha256_text().substr(0, 20)
	for i in range(flagged_evidence.size()):
		var existing: Dictionary = flagged_evidence[i]
		if str(existing.get("id", "")) == key or (str(existing.get("kind", "")) == kind and str(existing.get("source_id", "")) == source_id and str(existing.get("excerpt", "")) == quote and int(existing.get("anchor_start", anchor_start)) == anchor_start):
			flagged_evidence.remove_at(i)
			save_game()
			return false
	flagged_evidence.append({"id":key, "kind":kind, "source_id":source_id,
		"title":title, "excerpt":quote, "source_day":source_day,
		"anchor_start":anchor_start, "anchor_length":quote.length()})
	save_game()
	return true

func _reported_evidence_ids() -> Dictionary:
	var sent: Dictionary = {}
	for report in incident_reports:
		for entry in report.get("evidence", []):
			sent[str(entry.get("id", ""))] = true
	return sent

func available_report_evidence() -> Array:
	var sent: Dictionary = _reported_evidence_ids()
	var result: Array = []
	for item in flagged_evidence:
		if not sent.has(str(item.get("id", ""))):
			result.append(item)
	return result

func submit_incident_report(evidence_ids: Array[String]) -> String:
	if evidence_ids.is_empty():
		return "Select at least one flagged item."
	if week_finished:
		return "This personnel review has closed."
	var items: Array = []
	for evidence in available_report_evidence():
		if evidence_ids.has(str(evidence.get("id", ""))):
			items.append(evidence.duplicate(true))
	if items.is_empty():
		return "No new evidence selected."
	var report_id: String = "IR-%02d-%03d" % [day, incident_reports.size() + 1]
	incident_reports.append({"id":report_id, "day":day, "evidence":items, "delivered":false})
	save_game()
	return "Report queued for Ivan."

# These are explicit, testable discrepancies; vague or incomplete observations
# are inconclusive and never count against the player
func _has_duplicate_personnel(items: Array, day_key: String) -> bool:
	for item in items:
		if str(item.get("kind", "")) != "attendance":
			continue
		if not str(item.get("source_id", "")).begins_with(day_key):
			continue
		var in_list: bool = false
		var seen: Dictionary = {}
		for raw_line in str(item.get("excerpt", "")).split("\n"):
			var line: String = str(raw_line).strip_edges()
			if line == "Personnel Present:":
				in_list = true
				continue
			if line.begins_with("Submitted By:"):
				break
			if not in_list or line.is_empty():
				continue
			if seen.has(line):
				return true
			seen[line] = true
	return false

func _matched_mail_report_cases(items: Array) -> Array[String]:
	# Mail highlights are optional attachments. Reading the thread itself
	# already records the mail case via OBSERVATION_CASE_MAP; these marks
	# never create another case, even if several passages were selected.
	var matched: Array[String] = []
	var letters: Array = MailContent.letters()
	for item in items:
		if str(item.get("kind", "")) != "mail":
			continue
		var source_id: String = str(item.get("source_id", ""))
		var excerpt: String = str(item.get("excerpt", "")).strip_edges()
		if excerpt.length() < 3:
			continue
		var observation_id: String = ""
		for thread_root in MAIL_REPORT_THREADS.keys():
			var root_id: String = str(thread_root)
			if source_id == root_id or source_id.begins_with(root_id + "__"):
				observation_id = str(MAIL_REPORT_THREADS[root_id])
				break
		if observation_id.is_empty() or not mail_story_events.has(observation_id):
			continue
		var case_id: String = str(OBSERVATION_CASE_MAP.get(observation_id, ""))
		if case_id.is_empty() or matched.has(case_id):
			continue
		# Confirm this exact message exists and the quoted words came from it.
		var in_source: bool = false
		for letter in letters:
			if str(letter.get("id", "")) != source_id:
				continue
			if str(letter.get("from", "")) == "YOU":
				continue
			var body_text: String = str(letter.get("body", ""))
			if body_text.findn(excerpt) >= 0:
				in_source = true
				break
		if in_source:
			matched.append(case_id)
	return matched


func _matched_report_cases(items: Array) -> Array[String]:
	var matched: Array[String] = WorkLogText.matched_attendance_cases(items, history)
	for case_id in WorkLogText.matched_body_cases(items, history):
		if not matched.has(case_id):
			matched.append(case_id)
	for case_id in _matched_mail_report_cases(items):
		if not matched.has(case_id):
			matched.append(case_id)
	return matched

func _review_report(items: Array) -> String:
	if not _matched_report_cases(items).is_empty():
		return "confirmed"
	return "false" if WorkLogText.is_false_attendance_report(items, history) else "inconclusive"

func _ivan_review_body(category: String, detail: String, report_index: int, before_count: int, new_count: int) -> String:
	var data: Dictionary = {}
	var path: String = "res://data/report_mail/ivan_reviews.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			data = parsed
	var variants: Array = data.get(category, [])
	var body: String = "I have reviewed the material you sent ({records})."
	# Missing/invalid JSON cannot prevent the review or its delivery.
	if variants.is_empty():
		match category:
			"false": body = "The submitted attendance record ({records}) agrees with the approved roster. This report is incorrect."
			"inconclusive": body = "I cannot confirm a discrepancy from the material you submitted ({records})."
			"confirmed_repeat", "confirmed_mail": body = "I have added your material ({records}) to the existing record."
			_: body = "I checked the material you marked ({records}) and confirmed a discrepancy. Good work."
	else:
		body = str(variants[report_index % variants.size()])
	body = body.replace("{records}", detail)
	if new_count > 1:
		var extra: String = str(data.get("multi_case", ""))
		if not extra.is_empty():
			body += "\n\n" + extra
	if new_count > 0:
		# Use only the highest milestone crossed by this report; never repeat it.
		var milestone_text: String = ""
		var highest: int = 0
		for milestone in data.get("milestones", []):
			if not milestone is Dictionary:
				continue
			var threshold: int = int(milestone.get("count", 0))
			if before_count < threshold and threshold <= before_count + new_count and threshold > highest:
				highest = threshold
				milestone_text = str(milestone.get("text", ""))
		if not milestone_text.is_empty():
			body += "\n\n" + milestone_text
	return body + "\n\n" + str(data.get("signature", "Ivan"))

func _deliver_ivan_reviews() -> void:
	for i in range(incident_reports.size()):
		var report: Dictionary = incident_reports[i]
		if bool(report.get("delivered", false)):
			continue
		var items: Array = report.get("evidence", [])
		var attendance_matches: Array[String] = WorkLogText.matched_attendance_cases(items, history)
		var body_matches: Array[String] = WorkLogText.matched_body_cases(items, history)
		var mail_matches: Array[String] = _matched_mail_report_cases(items)
		var matches: Array[String] = []
		for group in [attendance_matches, body_matches, mail_matches]:
			for raw_id in group:
				var case_id: String = str(raw_id)
				if INVESTIGATION_CASES.has(case_id) and not matches.has(case_id):
					matches.append(case_id)
		var result: String = "confirmed" if not matches.is_empty() else ("false" if WorkLogText.is_false_attendance_report(items, history) else "inconclusive")
		var before_count: int = investigation_count()
		var new_count: int = 0
		for case_id in matches:
			if not confirmed_case_ids.has(case_id):
				new_count += 1
		var ref: String = str(report.get("id", ""))
		var sources: Array[String] = []
		for item in items:
			var source_title: String = str(item.get("title", "Record"))
			if not sources.has(source_title):
				sources.append(source_title)
		var detail: String = ", ".join(sources)
		var category: String = result
		if result == "confirmed":
			if attendance_matches.is_empty() and body_matches.is_empty():
				category = "confirmed_mail"
			elif new_count == 0:
				category = "confirmed_repeat"
			elif (not attendance_matches.is_empty() and not body_matches.is_empty()) or not mail_matches.is_empty():
				category = "confirmed_mixed"
			elif not body_matches.is_empty():
				category = "confirmed_text"
			else:
				category = "confirmed_attendance"
		var body: String = _ivan_review_body(category, detail, i, before_count, new_count)
		if OS.is_debug_build():
			print("[REPORT QA v3] ", ref, " result=", result, " cases=", matches, " new=", new_count, " score=", before_count + new_count, "/", INVESTIGATION_CASES.size())
		delivered_followups.append({"id":"ivan_review_" + ref, "thread_id":"ivan_review_" + ref,
			"day":day, "received_at":next_mail_timestamp(), "from":"Ivan Dale", "subject":"Re: Record review " + ref,
			"body":body, "story_mail":true, "replyable":false, "review_result":result})
		report["delivered"] = true
		report["result"] = result
		report["confirmed_case_ids"] = matches
		incident_reports[i] = report
		if result == "confirmed":
			for case_id in matches:
				confirm_investigation_case(case_id, false)
		if result == "false":
			record_confirmed_false_report(ref)
	save_game()
	mail_changed.emit()

# INCIDENT REVIEW HOOK (future Mail/FLAG integration): this function is ONLY
# for reports Ivan has explicitly verified to be false. FLAGging, failing to
# find evidence, and submitting an inconclusive report do not call this.
# Each report ID is counted once, even if its reply is re-opened or loaded.
func record_confirmed_false_report(report_id: String) -> void:
	var unique_id: String = report_id.strip_edges()
	if unique_id.is_empty() or confirmed_false_report_ids.has(unique_id) or week_finished:
		return
	confirmed_false_report_ids[unique_id] = day
	disciplinary_marks += 1
	if disciplinary_marks >= MAX_CONFIRMED_FALSE_REPORTS:
		week_finished = true
		ending = "TERMINATED"
		save_game()
		approval_changed.emit()
		mail_changed.emit()
		ending_changed.emit()
		return
	save_game()

func reset_demo() -> void:
	day = 1
	clocked_in_day = 0
	history.clear()
	day_approved = false
	week_finished = false
	ending = ""
	ending_sequence_started = false
	recruitment_offered = false
	confirmed_case_ids.clear()
	personal_notes.clear()
	notepad_text = ""
	reply_choices.clear()
	typed_replies.clear()
	ignored_replies.clear()
	self_profile.clear()
	mail_seen.clear()
	apps_opened_day.clear()
	pending_followups.clear()
	delivered_followups.clear()
	mail_story_events.clear()
	disciplinary_marks = 0
	confirmed_false_report_ids.clear()
	flagged_evidence.clear()
	incident_reports.clear()
	login_name = ""
	login_changed.emit()
	weather_override = ""
	_init_conditions()
	_fresh_board()
	# STORY MAIL / Reset the separate JSON-thread save together with the main save.
	# This also works when the player resets while still on Day 01.
	var story_mail: Node = get_node_or_null("/root/StoryMailManager")
	if story_mail != null:
		story_mail.reset_progress()
	save_game()
	day_changed.emit()
	roster_changed.emit()
	approval_changed.emit()
	weather_changed.emit()
	mail_changed.emit()
	condition_changed.emit()

## QA convenience, called only by buttons visible in Godot debug builds.
func debug_jump_to_day(target_day: int) -> void:
	day = clampi(target_day, 1, TOTAL_DAYS)
	day_approved = false
	week_finished = false
	ending = ""
	ending_sequence_started = false
	recruitment_offered = false
	confirmed_case_ids.clear()
	_init_conditions()
	_fresh_board()
	save_game()
	day_changed.emit()
	roster_changed.emit()
	approval_changed.emit()
	mail_changed.emit()
	condition_changed.emit()

func debug_exhaust_all() -> void:
	for id in EMPLOYEES.keys():
		conditions[id] = 0
	_fresh_board()
	save_game()
	condition_changed.emit()
	roster_changed.emit()
	approval_changed.emit()

func debug_finish(ending_id: String) -> void:
	if not ["FIELD", "TERMINATED", "REVIEW", "COMPLETE", "RECRUITED"].has(ending_id):
		return
	ending = ending_id
	ending_sequence_started = false
	recruitment_offered = recruitment_eligible() if ending_id == "REVIEW" else false
	week_finished = true
	save_game()
	approval_changed.emit()
	mail_changed.emit()
	ending_changed.emit()

func _directive_eligible() -> Array:
	var result: Array = []
	for id in active_ids():
		if condition_for(id) > 0:
			result.append(id)
	return result

func _daily_directives() -> Array:
	return DailyDirectives.applicable(day, _directive_eligible())

func rule_met(index: int) -> bool:
	if index < 0:
		return false
	if index < SHIFTS.size():
		var shift: String = SHIFTS[index]
		return coverage(shift) >= required(shift)
	if index == 3:
		var shift: String = assigned_shift("Vita S.")
		return shift == "OFF" or staff_on(shift).size() >= 2
	if index == 4:
		for shift in SHIFTS:
			for id in staff_on(shift):
				if condition_for(id) == 0 or not active_ids().has(id):
					return false
		return true
	var directives: Array = _daily_directives()
	var offset: int = index - 5
	if offset < directives.size():
		return DailyDirectives.met(directives[offset], board)
	return true
