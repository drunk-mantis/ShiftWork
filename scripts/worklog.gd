extends Control
## HOLLOWAY / ACTIVITY RECORDS: FILTERS, INDEX AND DETAIL WINDOW
## SCENE LAYOUT: apps/worklog.tscn (editable in Godot's 2D editor).
## INDEX ROW LOOK: scenes/worklog_entry.tscn (editable Button template).
## STORY CONTENT: scripts/worklog_text.gd (edit prose, times and anomalies there).
## DATA SOURCE: GameState.history; no second save system or duplicate roster.


const FieldEventData = preload("res://scripts/field_event_data.gd")
const Content = preload("res://scripts/worklog_text.gd")
const EntryScene = preload("res://scenes/worklog_entry.tscn")
const Retro = preload("res://scripts/retro_ui.gd")

# SECTION 1 / NODE CONNECTIONS. Do not rename these without updating paths.
@onready var day_filter: OptionButton = $Padding/Root/Filters/DayFilter
@onready var shift_filter: OptionButton = $Padding/Root/Filters/ShiftFilter
@onready var employee_filter: OptionButton = $Padding/Root/Filters/EmployeeFilter
@onready var search_input: LineEdit = $Padding/Root/Filters/Search
@onready var index_count: Label = $Padding/Root/Columns/IndexPanel/IndexPanelPadding/IndexRoot/IndexCount
@onready var entries: VBoxContainer = $Padding/Root/Columns/IndexPanel/IndexPanelPadding/IndexRoot/IndexScroll/Entries
@onready var selected_title: Label = $Padding/Root/Columns/DetailPanel/DetailPanelPadding/DetailRoot/SelectedTitle
@onready var selected_meta: Label = $Padding/Root/Columns/DetailPanel/DetailPanelPadding/DetailRoot/SelectedMeta
@onready var report_body: RichTextLabel = $Padding/Root/Columns/DetailPanel/DetailPanelPadding/DetailRoot/ReportBody
@onready var record_status: Label = $Padding/Root/Columns/DetailPanel/DetailPanelPadding/DetailRoot/RecordStatus

@onready var review_label: Label = $Padding/Root/ReviewRow/ReviewStatus
@onready var approve_button: Button = $Padding/Root/ReviewRow/ApproveButton

var all_records: Array[Dictionary] = []
var visible_records: Array[Dictionary] = []
var employee_filter_values: Array[String] = [""]
var selected_record_key: String = ""
var flag_text_button: Button
var _document_text: String = ""
var _sections: Array[Dictionary] = []
var _cached_selection: Dictionary = {}
const MARK_COLOR := "#F4E7A3"

func _ready() -> void:
	# SECTION 2 / UI EVENTS.
	approve_button.pressed.connect(_approve_review)
	shift_filter.add_item("ALL SHIFTS", 0)
	for i in range(GameState.SHIFTS.size()):
		shift_filter.add_item(str(GameState.SHIFTS[i]), i + 1)
	day_filter.item_selected.connect(_on_filter_changed)
	shift_filter.item_selected.connect(_on_filter_changed)
	employee_filter.item_selected.connect(_on_filter_changed)
	search_input.text_changed.connect(_on_search_changed)
	# All record text lives in one selectable, scrolling RichTextLabel.
	selected_title.hide()
	selected_meta.hide()
	record_status.hide()
	report_body.get_parent().get_node("DetailRule").hide()
	report_body.get_parent().get_node("DetailRuleBottom").hide()
	report_body.bbcode_enabled = true
	report_body.selection_enabled = true
	report_body.add_theme_color_override("default_color", Retro.INK)
	report_body.gui_input.connect(_on_document_input)
	flag_text_button = Button.new()
	flag_text_button.text = "mark text"
	flag_text_button.flat = true
	flag_text_button.focus_mode = Control.FOCUS_NONE
	flag_text_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	flag_text_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	flag_text_button.custom_minimum_size = Vector2(65, 17)
	flag_text_button.add_theme_font_size_override("font_size", 9)
	flag_text_button.add_theme_color_override("font_color", Retro.MUTED)
	flag_text_button.add_theme_color_override("font_hover_color", Retro.DEEP)
	flag_text_button.add_theme_color_override("font_pressed_color", Retro.DEEP)
	flag_text_button.tooltip_text = "Select text, then mark it. Select the same passage again to remove it."
	report_body.get_parent().add_child(flag_text_button)
	report_body.get_parent().move_child(flag_text_button, report_body.get_index() + 1)
	flag_text_button.pressed.connect(_flag_selected_text)
	flag_text_button.hide()
	GameState.day_changed.connect(refresh)
	GameState.approval_changed.connect(refresh)
	refresh()

func on_app_opened() -> void:
	refresh()

func _on_filter_changed(_index: int) -> void:
	filter_records()

func _on_search_changed(_text_value: String) -> void:
	filter_records()

# SECTION 3 / BUILD RECORDS FROM THE ACTUAL PREVIOUSLY SUBMITTED ROSTERS.
func refresh() -> void:
	var previous_day: int = day_filter.get_selected_id() if day_filter.item_count > 0 else -1
	var previous_employee: String = ""
	if employee_filter.item_count > 0:
		var index: int = employee_filter.get_selected_id()
		if index >= 0 and index < employee_filter_values.size():
			previous_employee = employee_filter_values[index]
	all_records.clear()
	for raw_history in GameState.history:
		if typeof(raw_history) != TYPE_DICTIONARY:
			continue
		var snapshot: Dictionary = raw_history
		var operational_day: int = int(snapshot.get("day", 0)) + 1
		# Reports are delivered when the NEXT in-game workday starts.
		if operational_day > GameState.day or operational_day < 1:
			continue
		var roster: Dictionary = snapshot.get("board", {})
		all_records.append_array(Content.records_for_roster(operational_day, roster))
	all_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["day"]) != int(b["day"]):
			return int(a["day"]) > int(b["day"])
		return str(a["time"]) > str(b["time"])
	)
	_update_day_filter(previous_day)
	_update_employee_filter(previous_employee)
	filter_records()

func _update_day_filter(old_day: int) -> void:
	day_filter.clear()
	day_filter.add_item("ALL DAYS", 0)
	var found: Dictionary = {}
	for record in all_records:
		var number: int = int(record["day"])
		if not found.has(number):
			day_filter.add_item("DAY %02d" % number, number)
			found[number] = true
	var chosen_day: int = old_day
	if old_day < 0 and not all_records.is_empty():
		chosen_day = int(all_records[0]["day"])
	for i in range(day_filter.item_count):
		if day_filter.get_item_id(i) == chosen_day:
			day_filter.select(i)
			return
	day_filter.select(0)

func _update_employee_filter(old_employee: String) -> void:
	employee_filter.clear()
	employee_filter_values = [""]
	employee_filter.add_item("ALL STAFF", 0)
	var found: Dictionary = {}
	for record in all_records:
		var employee: String = str(record["employee"])
		if found.has(employee):
			continue
		found[employee] = true
		employee_filter_values.append(employee)
		employee_filter.add_item(employee, employee_filter_values.size() - 1)
	var old_index: int = employee_filter_values.find(old_employee)
	employee_filter.select(maxi(0, old_index))

# SECTION 4 / FILTERING. Filter buttons are normal editable OptionButtons in .tscn.
func filter_records() -> void:
	visible_records.clear()
	var chosen_day: int = day_filter.get_selected_id()
	var chosen_shift_index: int = shift_filter.get_selected_id()
	var chosen_shift: String = "" if chosen_shift_index == 0 else str(GameState.SHIFTS[chosen_shift_index - 1])
	var employee_index: int = employee_filter.get_selected_id()
	var chosen_employee: String = ""
	if employee_index >= 0 and employee_index < employee_filter_values.size():
		chosen_employee = employee_filter_values[employee_index]
	var query: String = search_input.text.strip_edges().to_lower()
	for record in all_records:
		if chosen_day != 0 and int(record["day"]) != chosen_day:
			continue
		if not chosen_shift.is_empty() and str(record["shift"]) != chosen_shift:
			continue
		if not chosen_employee.is_empty() and str(record["employee"]) != chosen_employee:
			continue
		var searchable: String = "%s %s %s %s %s %s %s" % [record["title"], record["employee"], record["shift"], record["source"], FieldEventData.display_location(str(record["location"])), record["body"], str(record.get("personnel_present", []))]
		if not query.is_empty() and not searchable.to_lower().contains(query):
			continue
		visible_records.append(record)
	_build_index()

# SECTION 5 / INDEX CARDS FROM THE EDITABLE worklog_entry.tscn TEMPLATE.
func _build_index() -> void:
	Retro.clear(entries)
	index_count.text = "%02d RECORDS FOUND" % visible_records.size()
	if visible_records.is_empty():
		selected_record_key = ""
		_show_empty()
		_refresh_review()
		return
	var found_selected: bool = false
	for record in visible_records:
		if str(record["key"]) == selected_record_key:
			found_selected = true
	if not found_selected:
		selected_record_key = str(visible_records[0]["key"])
	for record in visible_records:
		var button: Button = EntryScene.instantiate() as Button
		if button == null:
			continue
		button.text = "%s  /  %s\n%s\n%s  ·  %s" % [record["time"], record["shift"], record["title"], record["employee"], record["status"]]
		button.tooltip_text = "DAY %02d / %s" % [int(record["day"]), str(record["source"])]
		if str(record["key"]) == selected_record_key:
			button.add_theme_stylebox_override("normal", Retro.frame(Color("#B5CDEE"), Retro.BAR, 2))
		button.pressed.connect(_select_record.bind(str(record["key"])))
		entries.add_child(button)
	_show_selected()

func _select_record(key: String) -> void:
	selected_record_key = key
	# STORY EVENT / Opening a particular report is deliberate evidence review.
	# The outgoing mail reply gate uses this; simply opening the App does not count.
	var story: Node = get_node_or_null("/root/StoryMailManager")
	if story != null:
		story.record_event("worklog_record_viewed")
	_build_index()

func _show_selected() -> void:
	for record in visible_records:
		if str(record["key"]) != selected_record_key:
			continue
		_build_document(record)
		GameState.mark_worklog_viewed(str(record["key"]))
		_refresh_review()
		flag_text_button.show()
		flag_text_button.text = "mark text"
		return

func _attendance_excerpt(record: Dictionary) -> String:
	var names: Array[String] = ["Personnel Present:"]
	for id in record.get("personnel_present", []):
		names.append(str(id))
	names.append("Submitted By: " + str(record.get("employee", "")))
	return "\n".join(names)

func _add_section(value: String, kind: String, source_id: String, style: String) -> void:
	if not _sections.is_empty():
		_document_text += "\n\n"
	_sections.append({"text": value, "kind": kind, "source_id": source_id,
		"start": _document_text.length(), "style": style})
	_document_text += value

func _build_document(record: Dictionary) -> void:
	_cached_selection.clear()
	_sections.clear()
	_document_text = ""
	var key: String = str(record["key"])
	_add_section(str(record["title"]), "worklog", key + "/title", "title")
	var meta: String = "Day %02d  /  %s  /  %s\nLocation: %s" % [int(record["day"]), record["time"], record["shift"], FieldEventData.display_location(str(record["location"]))]
	_add_section(meta, "worklog", key + "/meta", "muted")
	# Canonical wording must match WorkLogText.matched_attendance_cases().
	_add_section(_attendance_excerpt(record), "attendance", key, "muted")
	# Keep the existing source ID and body-relative offsets for old flags.
	_add_section(str(record["body"]), "worklog", key, "body")
	_add_section("SOURCE: %s  /  %s" % [record["source"], record["status"]], "worklog", key + "/footer", "muted")
	_render_document()

func _escape_bbcode(value: String) -> String:
	return value.replace("[", "[lb]")

func _render_section(section: Dictionary) -> String:
	var value: String = str(section["text"])
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(value.length())
	for entry in GameState.flagged_evidence:
		if str(entry.get("kind", "")) != str(section["kind"]) or str(entry.get("source_id", "")) != str(section["source_id"]):
			continue
		var quote: String = str(entry.get("excerpt", ""))
		if quote.is_empty():
			continue
		var start: int = int(entry.get("anchor_start", -1))
		if start < 0:
			# Legacy flags have no position. Only use an unambiguous match.
			start = value.find(quote)
			if start < 0 or value.find(quote, start + 1) >= 0:
				continue
		if value.substr(start, quote.length()) != quote:
			continue
		for i in range(start, mini(start + quote.length(), value.length())):
			mask[i] = 1
	var output: String = ""
	var cursor: int = 0
	while cursor < value.length():
		var end: int = cursor + 1
		while end < value.length() and mask[end] == mask[cursor]:
			end += 1
		var chunk: String = _escape_bbcode(value.substr(cursor, end - cursor))
		if mask[cursor] == 1:
			output += "[bgcolor=" + MARK_COLOR + "]" + chunk + "[/bgcolor]"
		else:
			output += chunk
		cursor = end
	match str(section["style"]):
		"title":
			return "[font_size=14]" + output + "[/font_size]"
		"muted":
			return "[font_size=10][color=#" + Retro.MUTED.to_html(false) + "]" + output + "[/color][/font_size]"
	return output

func _render_document() -> void:
	var blocks: Array[String] = []
	for section in _sections:
		blocks.append(_render_section(section))
	report_body.text = "\n\n".join(blocks)
	_cached_selection.clear()

func _on_document_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_cached_selection.clear()
			flag_text_button.text = "mark text"
		else:
			_cache_document_selection.call_deferred()
	elif event is InputEventKey:
		_cache_document_selection.call_deferred()

func _cache_document_selection() -> void:
	var quote: String = report_body.get_selected_text()
	var start: int = report_body.get_selection_from()
	_cached_selection.clear()
	if quote.is_empty() or start < 0:
		return
	# Never guess between repeated passages.
	if _document_text.substr(start, quote.length()) != quote:
		return
	_cached_selection = {"start": start, "length": quote.length()}

func _flag_selected_text() -> void:
	if _sections.is_empty():
		return
	if not report_body.get_selected_text().is_empty():
		_cache_document_selection()
	if _cached_selection.is_empty():
		flag_text_button.text = "select text"
		return
	var selection_start: int = int(_cached_selection["start"])
	var selection_end: int = selection_start + int(_cached_selection["length"])
	var changes: Array[Dictionary] = []
	for section in _sections:
		var value: String = str(section["text"])
		var section_start: int = int(section["start"])
		var left: int = maxi(selection_start, section_start) - section_start
		var right: int = mini(selection_end, section_start + value.length()) - section_start
		if right <= left:
			continue
		var raw: String = value.substr(left, right - left)
		var quote: String = raw.strip_edges()
		if quote.is_empty():
			continue
		var kind: String = str(section["kind"])
		left += raw.find(quote)
		if quote.length() > 650:
			flag_text_button.text = "select shorter text"
			return
		changes.append({"kind": kind, "source_id": section["source_id"], "quote": quote, "start": left})
	for record in visible_records:
		if str(record["key"]) != selected_record_key:
			continue
		for change in changes:
			var title: String = "%s / Day %02d / %s" % ["Attendance" if change["kind"] == "attendance" else "Activity", int(record["day"]), str(record["shift"])]
			GameState.toggle_evidence_range(str(change["kind"]), str(change["source_id"]), title, str(change["quote"]), int(record["day"]), int(change["start"]))
		var scroll_line: int = int(report_body.get_v_scroll_bar().value)
		_render_document()
		report_body.get_v_scroll_bar().set_deferred("value", scroll_line)
		flag_text_button.text = "mark text"
		return

func _show_empty() -> void:
	if flag_text_button != null:
		flag_text_button.hide()
	_sections.clear()
	_document_text = ""
	_cached_selection.clear()
	report_body.text = "[font_size=14]NO RECORD SELECTED[/font_size]\n\nReports arrive after you submit a roster and begin the next workday.\n\nChange the filters or search for another record."

# Daily acknowledgement is separate from evidence and incident reports.
func _refresh_review() -> void:
	var total: int = GameState.current_worklog_keys().size()
	var viewed: int = GameState.viewed_worklog_count()
	var approved: bool = GameState.worklog_review_complete()
	approve_button.disabled = GameState.week_finished or total == 0 or approved or viewed != total
	approve_button.text = "APPROVED" if total > 0 and approved else "APPROVE WORK LOG"
	if total == 0:
		review_label.text = "NO RECORDS TO REVIEW"
	elif approved:
		review_label.text = "DAY %02d / REVIEW COMPLETE" % GameState.day
	else:
		review_label.text = "DAY %02d / RECORDS VIEWED %d/%d" % [GameState.day, viewed, total]

func _approve_review() -> void:
	GameState.approve_worklog()
	_refresh_review()
