extends PanelContainer
## 可改大小的設定區
signal visibility_requested(app_id: String, visible_state: bool)
signal closed_requested(app_id: String)
signal focus_requested(app_id: String)
const Retro = preload("res://scripts/retro_ui.gd")
var app_id: String = "planner"
var display_title: String = "Application"
var app_scene: PackedScene
var app_content: Control
var initial_rect: Rect2 = Rect2(100, 60, 720, 490)
var dragging := false
var drag_offset := Vector2.ZERO
var current_tween: Tween
var saved_rect: Rect2
var maximized := false
var resizing := false
var resize_side := ""
var resize_start_mouse := Vector2.ZERO
var resize_start_rect := Rect2()
var resize_layer: Control
var resize_handles: Dictionary = {}
const RESIZE_EDGE := 7.0

func _ready() -> void:
# 	關於視窗大小&捲軸
	custom_minimum_size = Vector2(800, 525) if app_id == "planner" else (Vector2(320, 190) if app_id == "music" else Vector2(380, 275))
	var available: Vector2 = (get_parent() as Control).size
	size = Vector2(minf(initial_rect.size.x, available.x - 12.0), minf(initial_rect.size.y, available.y - 12.0))
	position = Vector2(clampf(initial_rect.position.x, 0.0, maxf(0.0, available.x - size.x)), clampf(initial_rect.position.y, 0.0, maxf(0.0, available.y - size.y)))
	add_theme_stylebox_override("panel", Retro.frame(Retro.PANEL, Retro.DEEP, 2))
	var title_panel: PanelContainer = $Stack/TitlePanel
	var title_text: Label = $Stack/TitlePanel/TitleBar/Title
	var minimize: Button = $Stack/TitlePanel/TitleBar/Minimize
	var maximize: Button = $Stack/TitlePanel/TitleBar/Maximize
	var close: Button = $Stack/TitlePanel/TitleBar/Close
# ----no sound for window -ox
	minimize.set_meta("ui_sfx", "none")
	maximize.set_meta("ui_sfx", "none")
	close.set_meta("ui_sfx", "none")
#---
	var body: Control = $Stack/Body
#	音樂panel
	$Stack/MenuPanel.visible = app_id != "music"
	title_panel.add_theme_stylebox_override("panel", Retro.frame(Retro.BAR, Retro.DEEP, 1))
	title_text.add_theme_color_override("font_color", Retro.WHITE)
	title_text.text = "  ◆  " + display_title
	title_text.mouse_filter = Control.MOUSE_FILTER_PASS
	title_panel.gui_input.connect(_on_title_input)
	minimize.pressed.connect(func(): hide(); visibility_requested.emit(app_id, false))
	close.pressed.connect(func(): hide(); closed_requested.emit(app_id))
	maximize.pressed.connect(_toggle_maximize)
	if app_scene != null:
		var content := app_scene.instantiate() as Control
		if content == null:
			push_error("App scene must have a Control root: " + str(app_id))
			return
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		$Stack/Body/EditorPlaceholder.hide()
		body.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		app_content = content
	_create_resize_handles()
	resized.connect(_layout_resize_handles)
	_layout_resize_handles.call_deferred()
#	Do not focus on hover: it caused background windows to jump over active ones
# 	Desktop centralizes click-to-focus based on z-order

func _focus() -> void:
	if is_visible_in_tree():
		focus_requested.emit(app_id)

func _on_title_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if event.pressed:
			drag_offset = (get_parent() as Control).get_local_mouse_position() - position
			_focus()
		accept_event()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
		resizing = false

func _process(_delta: float) -> void:
	if resizing and not maximized and is_visible_in_tree():
		_update_edge_resize()
		return
	if not dragging or maximized or not is_visible_in_tree():
		return
	var parent_control: Control = get_parent() as Control
	var new_pos: Vector2 = parent_control.get_local_mouse_position() - drag_offset
	var available: Vector2 = parent_control.size
	position = Vector2(clampf(new_pos.x, 0.0, maxf(0.0, available.x - size.x)), clampf(new_pos.y, 0.0, maxf(0.0, available.y - size.y)))

func open_animated() -> void:
	if not is_visible():
		show()
	modulate.a = 0.45
	scale = Vector2(0.985, 0.985)
	pivot_offset = size * 0.5
	if current_tween != null and current_tween.is_running():
		current_tween.kill()
	current_tween = create_tween().set_parallel(true)
	current_tween.tween_property(self, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	current_tween.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _toggle_maximize() -> void:
	if not maximized:
		saved_rect = Rect2(position, size)
		position = Vector2(3, 3)
		size = get_parent().size - Vector2(6, 6)
		maximized = true
	else:
		position = saved_rect.position
		size = saved_rect.size
		maximized = false
	_layout_resize_handles()
	_focus()

func _create_resize_handles() -> void:
#	Transparent 7px edge / corner hit targets, The eight handles float above app content
	resize_layer = Control.new()
	resize_layer.name = "ResizeOverlay"
	resize_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(resize_layer)
	for side in ["left", "right", "top", "bottom", "tl", "tr", "bl", "br"]:
		var hit := ColorRect.new()
		hit.name = side
		hit.color = Color(0, 0, 0, 0)
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.mouse_default_cursor_shape = (
			Control.CURSOR_HSIZE if side in ["left", "right"] else
			Control.CURSOR_VSIZE if side in ["top", "bottom"] else
			Control.CURSOR_FDIAGSIZE if side in ["tl", "br"] else
			Control.CURSOR_BDIAGSIZE
		)
		resize_layer.add_child(hit)
		hit.gui_input.connect(_on_resize_input.bind(side))
		resize_handles[side] = hit

func _layout_resize_handles() -> void:
	if resize_layer == null:
		return
	var w: float = size.x
	var h: float = size.y
	var t: float = RESIZE_EDGE
	var rects := {
		"left": Rect2(0, t, t, h - 2 * t),
		"right": Rect2(w - t, t, t, h - 2 * t),
		"top": Rect2(t, 0, w - 2 * t, t),
		"bottom": Rect2(t, h - t, w - 2 * t, t),
		"tl": Rect2(0, 0, t, t),
		"tr": Rect2(w - t, 0, t, t),
		"bl": Rect2(0, h - t, t, t),
		"br": Rect2(w - t, h - t, t, t)
	}
	for side in rects.keys():
		var hit: Control = resize_handles[side]
		hit.position = rects[side].position
		hit.size = rects[side].size
		hit.visible = not maximized

func _on_resize_input(event: InputEvent, side: String) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		resize_side = side
		resizing = true
		dragging = false
		resize_start_mouse = (get_parent() as Control).get_local_mouse_position()
		resize_start_rect = Rect2(position, size)
		_focus()
	else:
		resizing = false
	get_viewport().set_input_as_handled()

func _update_edge_resize() -> void:
	var parent_control: Control = get_parent() as Control
	var available: Vector2 = parent_control.size
	var delta: Vector2 = parent_control.get_local_mouse_position() - resize_start_mouse
	var left: float = resize_start_rect.position.x
	var top: float = resize_start_rect.position.y
	var right: float = resize_start_rect.end.x
	var bottom: float = resize_start_rect.end.y
	var minimum: Vector2 = custom_minimum_size
	if "left" in resize_side or resize_side in ["tl", "bl"]:
		left = clampf(left + delta.x, 0.0, right - minimum.x)
	if "right" in resize_side or resize_side in ["tr", "br"]:
		right = clampf(right + delta.x, left + minimum.x, available.x)
	if "top" in resize_side or resize_side in ["tl", "tr"]:
		top = clampf(top + delta.y, 0.0, bottom - minimum.y)
	if "bottom" in resize_side or resize_side in ["bl", "br"]:
		bottom = clampf(bottom + delta.y, top + minimum.y, available.y)
	position = Vector2(left, top)
	size = Vector2(right - left, bottom - top)
