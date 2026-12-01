extends PanelContainer

const Retro = preload("res://scripts/retro_ui.gd")
const CardScene = preload("res://scenes/employee_card.tscn")
var employee_id: String = "Vincent G."
var zone_id: String = "POOL"
var tiny_mode := false
@onready var condition_light: Label = $Padding/CardContent/ConditionDisplay/Light
@onready var condition_text: Label = $Padding/CardContent/ConditionDisplay/Value
@onready var portrait: TextureRect = $Padding/CardContent/Portrait
@onready var name_label: Label = $Padding/CardContent/NameLabel
@onready var id_label: Label = $Padding/CardContent/IdLabel
@onready var condition_bar: ProgressBar = $Padding/CardContent/Condition
@onready var status_label: Label = $Padding/CardContent/Status



func setup(id: String, source_zone: String = "POOL", tiny: bool = false) -> void:
	employee_id = id
	zone_id = source_zone
	tiny_mode = tiny

# If the card is already in the scene, refresh its displayed data.
	if is_node_ready():
		_apply_card_layout()
		_update_card()



func _ready() -> void:
	_apply_card_layout()
	_update_card()
	mouse_filter = Control.MOUSE_FILTER_STOP

func _apply_card_layout() -> void:
	var photo_width := 54.0
	var font_size := 10

	if tiny_mode:
		custom_minimum_size = Vector2(72, 88)
		photo_width = 30.0
		font_size = 8
	elif zone_id == "POOL":
		custom_minimum_size = Vector2(104, 128)
		photo_width = 54.0
	else:
		custom_minimum_size = Vector2(84, 100)
		photo_width = 36.0
		font_size = 9

	portrait.custom_minimum_size = Vector2(
		photo_width,
		photo_width * 4.0 / 3.0
	)

	name_label.add_theme_font_size_override("font_size", font_size)
	id_label.add_theme_font_size_override("font_size", 8)
	condition_text.add_theme_font_size_override("font_size", 8)

	condition_bar.hide()
	status_label.hide()



func _update_card() -> void:
	var offline: bool = not GameState.active_ids().has(employee_id) or GameState.condition_for(employee_id) == 0
	portrait.texture = load(str(GameState.EMPLOYEES[employee_id]["portrait"]))
	name_label.text = str(GameState.EMPLOYEES[employee_id]["name"])
	name_label.tooltip_text = str(GameState.EMPLOYEES[employee_id]["full_name"])
	id_label.text = str(GameState.EMPLOYEES[employee_id]["number"])
	condition_bar.value = GameState.condition_for(employee_id)
	status_label.visible = offline
	_update_cursor.call_deferred()
#	player olny see the condition never the number
	add_theme_stylebox_override("panel", Retro.frame(Retro.DISABLED if offline else Retro.WHITE, Retro.EDGE, 2))
	condition_bar.add_theme_stylebox_override("background", Retro.frame(Color("#d6dde7"), Retro.EDGE))
	condition_bar.add_theme_stylebox_override("fill", Retro.frame(Retro.DISABLED if offline else (Retro.ALERT if GameState.condition_for(employee_id) < 31 else Retro.BAR), Retro.EDGE, 0))
	if offline:
		name_label.add_theme_color_override("font_color", Retro.MUTED)
		id_label.add_theme_color_override("font_color", Retro.MUTED)
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; void fragment() { vec4 c = texture(TEXTURE, UV); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)); COLOR = vec4(vec3(g), c.a); }"
		var mat := ShaderMaterial.new()
		mat.shader = shader
		portrait.material = mat
	else:
		portrait.material = null
	
# SIGNAL: status label
	var value: int = GameState.condition_for(employee_id)

	if offline:
		condition_light.add_theme_color_override("font_color", Color("#848D9B"))
		condition_text.text = "UNAVAILABLE"
	elif value <= 30:
		condition_light.add_theme_color_override("font_color", Color("#D36C63"))
		condition_text.text = "CRITICAL"
	elif value <= 69:
		condition_light.add_theme_color_override("font_color", Color("#E0BE56"))
		condition_text.text = "TIRED"
	else:
		condition_light.add_theme_color_override("font_color", Color("#46B58A"))
		condition_text.text = "STABLE"

	condition_bar.hide()
	status_label.hide()
	tooltip_text = ("Unavailable for assignment. Double click for full file." if offline else "Drag to assign. Double click for full file.") + "\nCondition: " + condition_text.text


func _get_drag_data(at_position: Vector2) -> Variant:
	if not GameState.can_schedule(employee_id):
		return null
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = size
	var preview_card = CardScene.instantiate()
	preview_card.setup(employee_id, zone_id, tiny_mode)
	preview_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_card.position = -at_position
	holder.add_child(preview_card)
	set_drag_preview(holder)
	modulate.a = 0.4
	return {"employee_id":employee_id, "from_zone":zone_id}

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		modulate.a = 1.0

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("employee_id") and GameState.can_schedule(str(data["employee_id"]))

func _drop_data(position: Vector2, data: Variant) -> void:
	var entries: Array = GameState.zone_ids(zone_id)
	var insert_at: int = entries.find(employee_id)
	if insert_at < 0:
		insert_at = entries.size()
	if zone_id == "POOL":
		if position.y > size.y * 0.5:
			insert_at += 1
	elif position.x > size.x * 0.5:
		insert_at += 1
	GameState.move_employee(str(data["employee_id"]), zone_id, insert_at)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		GameState.profile_requested.emit(employee_id)
		accept_event()

func _update_cursor() -> void:
	if not is_inside_tree() or is_zero_approx(get_global_transform_with_canvas().determinant()) or is_zero_approx(get_viewport().get_final_transform().determinant()):
		return
	mouse_default_cursor_shape = Control.CURSOR_DRAG if GameState.can_schedule(employee_id) else Control.CURSOR_ARROW
