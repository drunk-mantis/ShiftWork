extends Control
## Desktop already owns the login_screen overlay. Enter the desktop, not the overlay alone.
@export_file("*.tscn") var game_scene: String = "res://scenes/desktop.tscn"
@onready var new_button: Button = %NewGame
@onready var continue_button: Button = %Continue
@onready var exit_button: Button = %Exit
@onready var status: Label = %Status
@onready var confirm: ConfirmationDialog = %ConfirmNewGame

func _ready() -> void:
	new_button.pressed.connect(_new_requested)
	continue_button.pressed.connect(_continue_game)
	exit_button.pressed.connect(get_tree().quit)
	confirm.confirmed.connect(_new_game)
	continue_button.disabled = not _can_continue()
	status.text = "DAY %02d" % GameState.day if not continue_button.disabled else ""
	new_button.grab_focus()

func _can_continue() -> bool:
	return FileAccess.file_exists(GameState.SAVE_PATH) and not GameState.ending_sequence_started and not GameState.login_name.is_empty()

func _new_requested() -> void:
	if _can_continue():
		confirm.popup_centered()
	else:
		_new_game()

func _new_game() -> void:
	if not ResourceLoader.exists(game_scene):
		status.text = "Game scene not found. Check Inspector."
		return
	GameState.reset_demo()
	_enter_game()

func _continue_game() -> void:
	if _can_continue():
		_enter_game()

func _enter_game() -> void:
	var result: Error = get_tree().change_scene_to_file(game_scene)
	if result != OK:
		status.text = "Unable to open game scene."
