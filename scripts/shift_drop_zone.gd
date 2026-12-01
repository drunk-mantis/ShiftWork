extends PanelContainer
## shift_planner.tscn
const Retro = preload("res://scripts/retro_ui.gd")
const CardScene = preload("res://scenes/employee_card.tscn")
const FieldEventData = preload("res://scripts/field_event_data.gd")
@export_enum("DAY", "NIGHT", "GRAVEYARD") var shift_id: String = "DAY"
@onready var shift_title: Label = $Padding/Content/Header/ShiftTitle
@onready var coverage_label: Label = $Padding/Content/Header/Coverage
@onready var cards_row: HFlowContainer = $Padding/Content/CardsScroll/Cards
@onready var scroll: Control = $Padding/Content/CardsScroll
var location_label: Label

func setup(id: String) -> void:
	shift_id = id

func _ready() -> void:
	shift_title.text = shift_id
	_install_location_label()
	scroll.set("destination", shift_id)
	GameState.roster_changed.connect(refresh)
	GameState.condition_changed.connect(refresh)
	GameState.day_changed.connect(refresh)
	refresh()

func refresh() -> void:
	if cards_row == null:
		return
	_update_location_label()
	coverage_label.text = "%d / %d COVERED" % [GameState.coverage(shift_id), GameState.required(shift_id)]
	Retro.clear(cards_row)
	var assigned: Array = GameState.zone_ids(shift_id)
	for employee_id in assigned:
		var card = CardScene.instantiate()
		card.setup(str(employee_id), shift_id, assigned.size() > 4)
		cards_row.add_child(card)

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("employee_id") and GameState.can_schedule(str(data["employee_id"]))

func _drop_data(_position: Vector2, data: Variant) -> void:
	GameState.move_employee(str(data["employee_id"]), shift_id)

# Location is added dynamically so the existing .tscn layout is left untouched.
func _install_location_label() -> void:
	location_label = Label.new()
	location_label.name = "FieldLocation"
	location_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	location_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location_label.add_theme_font_size_override("font_size", 10)
	location_label.add_theme_color_override("font_color", Color("#607A9A"))
	location_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var content: VBoxContainer = $Padding/Content
	content.add_child(location_label)
	content.move_child(location_label, 1)

func _update_location_label() -> void:
	if location_label == null:
		return
	var operational_day: int = GameState.day + 1
	var info: Dictionary = FieldEventData.get_shift_assignment(operational_day, shift_id)
	var location_name: String = str(info.get("location", "TO BE CONFIRMED"))
	#location_label.text = "LOCATION: " + location_name
	location_label.text = "LOCATION: " + FieldEventData.display_location(location_name)
	var assignment: String = str(info.get("public_assignment", ""))
	location_label.tooltip_text = "DAY %02d / %s" % [operational_day, assignment] if operational_day <= 3 and not assignment.is_empty() else "DAY %02d" % operational_day
