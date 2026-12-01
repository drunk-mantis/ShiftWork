extends Control
## 簽到簽退
@onready var curtain: ColorRect = $Curtain
@onready var title_label: Label = $Curtain/CurtainCenter/CurtainContent/DayTitle
@onready var subtitle: Label = $Curtain/CurtainCenter/CurtainContent/DaySub
@onready var clockin_button: Button = $Curtain/CurtainCenter/CurtainContent/ClockInButton

func _ready() -> void:
	add_to_group("holloway_day_ritual")
	clockin_button.pressed.connect(_clock_in)
	clockin_button.set_meta("ui_sfx", "none")
	hide()

func show_day_start() -> void:
	# starts here
	if GameState.week_finished or GameState.clocked_in_day == GameState.day:
		return
	_show_curtain(false)

func complete_workday() -> bool:
	# Called exclusively by Attendance. The user must first sign the roster.
	if GameState.week_finished or not GameState.day_approved or not GameState.signed_today() or not GameState.worklog_review_complete():
		return false
	AudioManager.play_sfx("clock_out")
	MusicManager.fade_for_clockout(true)
	GameState.clock_out()
	_show_curtain(GameState.week_finished)
	return true

func _show_curtain(is_last_day: bool) -> void:
	curtain.show()
	curtain.modulate.a = 1.0
	if is_last_day:
		title_label.text = "END OF SHIFT"
		subtitle.text = "Your final workday has been recorded."
		clockin_button.text = "RETURN TO DESKTOP"
	else:
		title_label.text = "DAY %02d" % GameState.day
		subtitle.text = "The office is ready. Check your mail and daily duties."
		clockin_button.text = "CLOCK IN"
	show()
	clockin_button.grab_focus.call_deferred()

func _clock_in() -> void:
	clockin_button.disabled = true
	if not GameState.week_finished:
		GameState.clock_in()
		AudioManager.play_sfx("clock_in")
	MusicManager.fade_for_clockout(false)
	var tween: Tween = create_tween()
	tween.tween_property(curtain, "modulate:a", 0.0, 0.35)
	await tween.finished
	clockin_button.disabled = false
	hide()
