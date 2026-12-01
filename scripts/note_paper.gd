extends VBoxContainer
#note in db
@export var employee_id: String = "Vincent G."
@onready var paper: TextEdit = $Paper
@onready var counter: Label = $Counter
const MAX_CHARACTERS := 120

func _ready() -> void:
    paper.text = GameState.get_note(employee_id)
    _refresh_counter()
    paper.text_changed.connect(_on_changed)

func _on_changed() -> void:
    var saved_text: String = paper.text.substr(0, MAX_CHARACTERS)
    if paper.text != saved_text:
        paper.text = saved_text
    GameState.set_note(employee_id, saved_text)
    _refresh_counter()

func _refresh_counter() -> void:
    counter.text = "%d / %d characters" % [paper.text.length(), MAX_CHARACTERS]
