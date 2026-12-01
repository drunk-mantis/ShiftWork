extends Control
## LOGIN is shown on every launch during development. Ambient audio is independent.
@onready var username: LineEdit = $LoginPanel/Padding/Contents/Username
@onready var login_button: Button = $LoginPanel/Padding/Contents/LoginButton
@onready var feedback: Label = $LoginPanel/Padding/Contents/Feedback

func _ready() -> void:
	login_button.pressed.connect(_submit)
	username.text_submitted.connect(_submit)
	login_button.set_meta("ui_sfx", "none")
	# Logging in is the ONLY place where background music is started.
	MusicManager.stop_track()
	username.text = GameState.login_name
	(get_parent() as CanvasLayer).visible = true # LoginLayer (old saves may hide it).
	show()
	username.grab_focus.call_deferred()

func _submit(_value: String = "") -> void:
	var value: String = username.text.strip_edges()
	if value.is_empty():
		feedback.text = "Please enter a username to continue."
		AudioManager.play_sfx("warning")
		username.grab_focus()
		return
	GameState.set_login_name(value)
	AudioManager.play_sfx("login")
	hide()
	# Music begins only after LOGIN, not when the desktop loads.
	MusicManager.play_track(2)
	# For a genuinely new workday, show the CLOCK IN transition.
	get_tree().call_group("holloway_day_ritual", "show_day_start")
