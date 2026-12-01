extends Control
@onready var paper: TextEdit = $Padding/Root/Paper
@onready var save_button: Button = $Padding/Root/Toolbar/SaveButton
@onready var clear_button: Button = $Padding/Root/Toolbar/ClearButton
@onready var status: Label = $Padding/Root/Toolbar/Status
var timer: Timer

func _ready() -> void:
	paper.text = GameState.notepad_text
	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.6
	add_child(timer)
	timer.timeout.connect(_save)
	paper.text_changed.connect(_edited)
	save_button.pressed.connect(_save)
	clear_button.pressed.connect(_clear)

func _edited() -> void:
	status.text = "Editing..."
	timer.start()

func _save() -> void:
	GameState.notepad_text = paper.text.substr(0, 8000)
	GameState.save_game()
	status.text = "Saved locally"

func _clear() -> void:
	paper.clear()
	_save()
