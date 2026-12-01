extends Control
const Retro = preload("res://scripts/retro_ui.gd")
## Attendance is a normal desktop app. No automatic day advance from Planner.
signal return_requested

@onready var day_label: Label = $Padding/Root/Header/DayLabel
@onready var clerk_label: Label = $Padding/Root/Details/ClerkValue
@onready var duty_label: Label = $Padding/Root/Details/DutyValue
@onready var roster_label: Label = $Padding/Root/Details/RosterValue
@onready var signature_label: Label = $Padding/Root/Details/SignatureValue
@onready var status: Label = $Padding/Root/Status
@onready var sign_button: Button = $Padding/Root/Actions/SignButton
@onready var clockout_button: Button = $Padding/Root/Actions/ClockOutButton
@onready var return_button: Button = $Padding/Root/Actions/ReturnButton
@onready var report_button: Button = $Padding/Root/Actions/ReportButton
var _report_panel: PanelContainer
var _evidence_list: VBoxContainer
var _evidence_checks: Array[CheckBox] = []

func _ready() -> void:
	sign_button.pressed.connect(_sign_off)
	clockout_button.pressed.connect(_clock_out)
	return_button.pressed.connect(func(): return_requested.emit())
	report_button.pressed.connect(_open_report)
	_build_report_panel()
	# CLOCK OUT is a contextual sound; don't layer a generic click on it.
	clockout_button.set_meta("ui_sfx", "none")
	GameState.approval_changed.connect(refresh)
	GameState.day_changed.connect(refresh)
	GameState.login_changed.connect(refresh)
	refresh()

func on_app_opened() -> void:
	refresh()

func refresh() -> void:
	day_label.text = "WORKDAY %02d / 14" % GameState.day
	clerk_label.text = GameState.login_name if not GameState.login_name.is_empty() else "CLERK #000"
	var on_duty: bool = GameState.clocked_in_day == GameState.day
	duty_label.text = "ON DUTY" if on_duty else "CLOCK IN REQUIRED"
	roster_label.text = "APPROVED" if GameState.day_approved else "NOT SUBMITTED"
	var signed: bool = GameState.signed_today()
	signature_label.text = "SIGNED" if signed else "PENDING"
	sign_button.disabled = GameState.week_finished or not on_duty or not GameState.day_approved or signed or not GameState.worklog_review_complete()
	clockout_button.disabled = GameState.week_finished or not on_duty or not GameState.day_approved or not signed or not GameState.worklog_review_complete()
	report_button.disabled = GameState.week_finished or not on_duty
	if GameState.week_finished:
		status.text = "Personnel review closed. Check Internal Mail."
	elif not on_duty:
		status.text = "CLOCK IN from the daily start screen before working."
	elif not GameState.day_approved:
		status.text = "Submit tomorrow's schedule in Shift Planner first. You may return here at any time."
	elif not GameState.worklog_review_complete():
		status.text = "Review and approve today's Activity Records before signing."
	elif not signed:
		status.text = "Roster approved. Sign the daily attendance record to unlock CLOCK OUT."
	else:
		status.text = "Attendance signed. CLOCK OUT ends this workday; RETURN keeps the desktop open."

func _sign_off() -> void:
	if sign_button.disabled:
		return
	GameState.sign_current_day()
	refresh()

func _clock_out() -> void:
	if clockout_button.disabled:
		return
	var ritual: Node = get_tree().get_first_node_in_group("holloway_day_ritual")
	if ritual == null or not ritual.has_method("complete_workday"):
		push_error("Attendance cannot find DayRitual for the day transition.")
		return
	if ritual.call("complete_workday"):
		refresh()

# A simple in-app report panel. All optional flagged Mail/Work Log evidence
# is listed here. Multiple passages from one Mail remain the same case.
func _build_report_panel() -> void:
	_report_panel = PanelContainer.new()
	_report_panel.visible = false
	_report_panel.add_theme_stylebox_override("panel", Retro.frame(Color("#F2F6FB"), Retro.EDGE, 2))
	add_child(_report_panel)
	_report_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var pad := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 20)
	_report_panel.add_child(pad)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 9)
	pad.add_child(root)

	var title := Label.new()
	title.text = "INCIDENT REPORT / EVIDENCE ATTACHMENTS"
	title.add_theme_font_size_override("font_size", 15)
	root.add_child(title)
	var explanation := Label.new()
	explanation.text = "Choose passages previously flagged in Activity Records or Mail. Ivan replies after CLOCK OUT."
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.add_theme_font_size_override("font_size", 11)
	root.add_child(explanation)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_evidence_list = VBoxContainer.new()
	_evidence_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_evidence_list.add_theme_constant_override("separation", 7)
	scroll.add_child(_evidence_list)

	var actions := HBoxContainer.new()
	root.add_child(actions)
	var send := Button.new()
	send.text = "SEND TO IVAN"
	send.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send.pressed.connect(_send_incident_report)
	actions.add_child(send)
	var back := Button.new()
	back.text = "BACK"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func(): _report_panel.hide())
	actions.add_child(back)

func _open_report() -> void:
	_evidence_checks.clear()
	for item in _evidence_list.get_children():
		_evidence_list.remove_child(item)
		item.queue_free()
	var available: Array = GameState.available_report_evidence()
	if available.is_empty():
		var empty := Label.new()
		empty.text = "No evidence flagged yet. Open Activity Records or Mail and mark a passage first."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_evidence_list.add_child(empty)
	else:
		for entry in available:
			var checkbox := CheckBox.new()#下面是阻止反白
			checkbox.add_theme_color_override("font_color", Retro.INK)
			checkbox.add_theme_color_override("font_hover_color", Retro.INK)
			checkbox.add_theme_color_override("font_pressed_color", Retro.INK)
			checkbox.add_theme_color_override("font_hover_pressed_color", Retro.INK)
			checkbox.add_theme_color_override("font_focus_color", Retro.INK)
			checkbox.set_meta("evidence_id", str(entry.get("id", "")))
			var excerpt: String = str(entry.get("excerpt", "")).replace("\n", " ").strip_edges()
			checkbox.text = "%s / %s\n%s" % [str(entry.get("kind", "")).to_upper(), str(entry.get("title", "Record")), excerpt.substr(0, 110) + ("..." if excerpt.length() > 110 else "")]
			checkbox.tooltip_text = str(entry.get("excerpt", ""))
			checkbox.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_evidence_list.add_child(checkbox)
			_evidence_checks.append(checkbox)
	_report_panel.show()

func _send_incident_report() -> void:
	var selected: Array[String] = []
	for option in _evidence_checks:
		if option.button_pressed:
			selected.append(str(option.get_meta("evidence_id")))
	if selected.is_empty():
		return
	var response: String = GameState.submit_incident_report(selected)
	_report_panel.hide()
	refresh()
	status.text = response
