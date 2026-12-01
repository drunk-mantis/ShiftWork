extends CanvasLayer
## Existing desktop instantiates this scene and GameState emits the ending ID.
const MailContent = preload("res://scripts/mail_content.gd")
const MAIN_MENU := "res://scenes/main_menu.tscn"
const LOGIN := "res://scenes/desktop.tscn"
const INK := Color("243449")
const PAPER := Color("e8eff6")
const BLUE := Color("355577")
const RED := Color("c95757")
var root: Control
var shade: ColorRect
var center: CenterContainer
var active := false
var ending_id := ""
var desktop: Node
var input_was_enabled := false
var music_bus := -1
var music_volume := 0.0

func _ready() -> void:
	layer = 20
	GameState.ending_sequence_requested.connect(present)
#	Recover if the game was closed during an ending.
	if GameState.ending_sequence_started and GameState.ending in ["COMPLETE", "RECRUITED", "TERMINATED", "FIELD"]:
		present.call_deferred(GameState.ending)

func _exit_tree() -> void:
	if music_bus >= 0:
		AudioServer.set_bus_volume_db(music_bus, music_volume)
	if is_instance_valid(desktop): desktop.set_process_input(input_was_enabled)

func present(id: String) -> void:
	if active or not (id in ["COMPLETE", "RECRUITED", "TERMINATED", "FIELD"]): return
	active = true
	ending_id = id
	desktop = get_parent()
	input_was_enabled = desktop.is_processing_input()
	desktop.set_process_input(false)
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null: focus_owner.release_focus()
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.025, 0.035, 0.0)
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	music_bus = AudioServer.get_bus_index("Music")
	if music_bus >= 0: music_volume = AudioServer.get_bus_volume_db(music_bus)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(shade, "color:a", 1.0, 0.9)
	if music_bus >= 0: fade.tween_method(_music_level, music_volume, -45.0, 0.9)
	await fade.finished
	if id == "COMPLETE" or id == "RECRUITED":
		_show_review()
	else:
		_show_failure()

func _music_level(value: float) -> void:
	if music_bus >= 0: AudioServer.set_bus_volume_db(music_bus, value)

func _clear_center() -> void:
	for child in center.get_children():
		center.remove_child(child)
		child.queue_free()

func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: s.set_content_margin(side, 14)
	return s

func _label(text: String, size: int, color: Color, centered: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centered: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.pressed.connect(action)
	return b

func _mail(title: String, sender: String, subject: String) -> VBoxContainer:
	_clear_center()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(760.0, root.size.x * 0.88), 0)
	panel.add_theme_stylebox_override("panel", _style(PAPER, Color("8299af")))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	panel.add_child(v)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(BLUE, BLUE))
	v.add_child(bar)
	bar.add_child(_label(title, 17, Color.WHITE, true))
	v.add_child(_label("From: %s\nTo: %s\nSubject: %s" % [sender, GameState.login_name if not GameState.login_name.is_empty() else "Clerk #000", subject], 15, INK))
	v.add_child(HSeparator.new())
	panel.modulate.a = 0.0
	panel.pivot_offset = panel.size / 2.0
	panel.resized.connect(func(): panel.pivot_offset = panel.size / 2.0)
	panel.scale = Vector2(0.94, 0.94)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.45)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.45)
	return v

func _show_review() -> void:
	_show_letter("end_complete", _show_recruitment if ending_id == "RECRUITED" else _show_credits)

func _show_recruitment() -> void:
	_show_letter("recruit_offer_response", _show_credits)

func _show_letter(id: String, next: Callable) -> void:
	var letter: Dictionary = MailContent.final_letter(id)
	var v := _mail("Internal Mail", str(letter.get("from", "Holloway Institute")), str(letter.get("subject", "Final Notice")))
	var body := RichTextLabel.new()
	body.custom_minimum_size = Vector2(0, minf(440.0, root.size.y * 0.57))
	body.bbcode_enabled = false
	body.selection_enabled = true
	body.scroll_active = true
	body.add_theme_font_size_override("normal_font_size", 16)
	body.add_theme_color_override("default_color", INK)
	body.text = str(letter.get("body", "Final correspondence unavailable."))
	v.add_child(body)
	v.add_child(_button("CONTINUE", next))

func _black_stack() -> VBoxContainer:
	_clear_center()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(minf(700.0, root.size.x * 0.86), 0)
	v.add_theme_constant_override("separation", 20)
	center.add_child(v)
	return v

func _show_failure() -> void:
	var v := _black_stack()
	var lines: Array[String] = []
	if ending_id == "TERMINATED":
		lines.assign(["Your appointment has been terminated.", "Please remain at your workstation.", "SESSION REVOKED", "FAILED"])
	else:
		lines.assign(["PERSONNEL RECORD UPDATED", "EMPLOYEE #000", "DEPARTMENT: FIELD OPERATIONS", "WORKSITE PRESENCE: CONFIRMED", "RETURN DATE: NOT PROVIDED"])
	var labels: Array[Label] = []
	for i in range(lines.size()):
		var final_line: bool = i == lines.size() - 1
		var color: Color = RED if ending_id == "TERMINATED" and i >= 2 else Color("c6c9ce")
		var l := _label(lines[i], 32 if final_line else 18, color, true)
		v.add_child(l)
		l.modulate.a = 0.0
		labels.append(l)
	var back := _button("RETURN TO MAIN MENU", _return_to_menu)
	v.add_child(back)
	back.disabled = true
	back.modulate.a = 0.0
	for l in labels:
		var tween := create_tween()
		tween.tween_property(l, "modulate:a", 1.0, 0.4)
		await tween.finished
		await get_tree().create_timer(0.65).timeout
	back.modulate.a = 1.0
	back.disabled = false

func _show_credits() -> void:
	var v := _black_stack()
	v.add_child(_label("SHIFT WORK", 42, Color.WHITE, true))
	v.add_child(_label("Holloway Project", 20, Color("9caabc"), true))
	v.add_child(_label("Thank you for playing.", 17, Color("c6c9ce"), true))
#	credits goes in here (not now tho)
	v.add_child(_button("RETURN TO MAIN MENU", _return_to_menu))
	v.modulate.a = 0.0
	create_tween().tween_property(v, "modulate:a", 1.0, 0.7)

func _return_to_menu() -> void:
	MusicManager.stop_track()
	if ResourceLoader.exists(MAIN_MENU):
		get_tree().change_scene_to_file(MAIN_MENU)
		return

	var v := _black_stack()
	v.add_child(_label("SHIFT WORK", 42, Color.WHITE, true))
	v.add_child(_button("NEW GAME", _new_game))
	v.add_child(_button("EXIT", get_tree().quit))

func _new_game() -> void:
	GameState.reset_demo()
	if ResourceLoader.exists(LOGIN):
		get_tree().change_scene_to_file(LOGIN)
	else:
		get_tree().reload_current_scene()


func debug_preview(id: String) -> void:
	if OS.is_debug_build(): present(id)
