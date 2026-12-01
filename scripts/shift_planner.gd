extends Control

const Retro = preload("res://scripts/retro_ui.gd")

@onready var day_label: Label = $Padding/Main/Header/Day
@onready var day_note: Label = $Padding/Main/InfoRow/DayNote
@onready var reset_button: Button = $Padding/Main/InfoRow/ResetButton
@onready var rules_list: VBoxContainer = $Padding/Main/Columns/RulesColumn/RulesPadding/RulesLayout/RulesScroll/RulesList
@onready var report_box: RichTextLabel = $Padding/Main/Footer/FooterPadding/FooterRow/ReportColumn/Report
@onready var emergency_label: Label = $Padding/Main/Footer/FooterPadding/FooterRow/ReportColumn/EmergencyLabel
@onready var submit_button: Button = $Padding/Main/Footer/FooterPadding/FooterRow/SubmitButton

func _ready() -> void:
	reset_button.pressed.connect(_reset_board)
	submit_button.pressed.connect(_on_submit)
	submit_button.set_meta("ui_sfx", "none")
	_install_roster_history()
	GameState.roster_changed.connect(refresh)
	GameState.day_changed.connect(_on_day_changed)
	GameState.approval_changed.connect(refresh)
	GameState.condition_changed.connect(refresh)
	_on_day_changed()

func _reset_board() -> void:
	GameState.reset_board()
	_set_report("Today's board reset. Drag portraits into shifts, or back into the staff tray.")

func _on_day_changed() -> void:
	refresh()
	_set_report("PERSONNEL REVIEW CLOSED. Open Internal Mail for the final notice." if GameState.week_finished else GameState.morning_note())

func refresh() -> void:
	if day_label == null:
		return
	day_label.text = "DAY %02d   |   PLAN DAY %02d" % [GameState.day, GameState.day + 1]
#	day_note.text = GameState.DAY_TITLES[GameState.day - 1] + " — " + GameState.morning_note()
	day_note.text = GameState.morning_note()
	Retro.clear(rules_list)
	var current_rules: Array[String] = GameState.rules()
	for i in range(current_rules.size()):
		var requirement: String = current_rules[i]
		var completed: bool = _rule_met(i)
		var label := Label.new()
		label.text = ("■  " if completed else "□  ") + requirement
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", Color("#243449") if completed else Color("#687991"))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules_list.add_child(label)
	reset_button.disabled = GameState.day_approved or GameState.week_finished
	var emergency: bool = not GameState.week_finished and not GameState.day_approved and GameState.staffing_emergency()
	emergency_label.text = "! STAFFING SHORTAGE: emergency review required." if emergency else ""
	if GameState.week_finished:
		submit_button.text = "REVIEW CLOSED"
		submit_button.disabled = true
	elif GameState.day_approved:
		submit_button.text = "SCHEDULE APPROVED"
		submit_button.disabled = true
	elif emergency:
		submit_button.text = "EMERGENCY REVIEW"
		submit_button.disabled = false
	else:
		submit_button.text = "SUBMIT SCHEDULE"
		submit_button.disabled = false

func _rule_met(index: int) -> bool:
	return GameState.rule_met(index)

func _on_submit() -> void:
	if GameState.day_approved or GameState.week_finished:
		return
	var result: String = GameState.submit_schedule()
	_set_report(result)
	if GameState.day_approved:
		AudioManager.play_sfx("schedule_ok")
	else:
		AudioManager.play_sfx("schedule_fail")

func _set_report(full_text: String) -> void:
	var lines: PackedStringArray = full_text.split("\n", false)
	var preview := ""
	for i in range(mini(lines.size(), 2)):
		if not preview.is_empty():
			preview += " | "
		preview += lines[i]
	if lines.size() > 2:
		preview += "  (+%d, hover for details)" % (lines.size() - 2)
	report_box.text = preview
	report_box.tooltip_text = full_text

func _install_roster_history() -> void:
	var history_panel := preload("res://scripts/roster_history.gd").new()
	add_child(history_panel)
	var history_button := Button.new()
	history_button.text = "HISTORY"
	history_button.tooltip_text = "View previously submitted rosters"
	reset_button.get_parent().add_child(history_button)
	history_button.pressed.connect(history_panel.open_history)
