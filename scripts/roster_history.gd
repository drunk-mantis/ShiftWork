extends PanelContainer
## 玩家輸出紀錄
const Retro = preload("res://scripts/retro_ui.gd")
const FieldEventData = preload("res://scripts/field_event_data.gd")
var _dates: OptionButton
var _body: RichTextLabel
var _snapshots: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel", Retro.frame(Color("#F2F6FB"), Retro.EDGE, 2))
	var pad := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 16)
	add_child(pad)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	pad.add_child(root)
	var header := Label.new()
	header.text = "PERSONNEL ROSTER / HISTORY"
	root.add_child(header)
	_dates = OptionButton.new()
	root.add_child(_dates)
	_dates.item_selected.connect(_display_snapshot)
	_body = RichTextLabel.new()
	_body.selection_enabled = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_color_override("default_color", Retro.INK)
	root.add_child(_body)
	var back := Button.new()
	back.text = "BACK"
	root.add_child(back)
	back.pressed.connect(hide)
	hide()

func open_history() -> void:
	_snapshots.clear()
	_dates.clear()
	for item in GameState.history:
		if item is Dictionary:
			_snapshots.append(item)
	_snapshots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("day", 0)) > int(b.get("day", 0)))
	for snapshot in _snapshots:
		var workday: int = int(snapshot.get("operational_day", int(snapshot.get("day", 0)) + 1))
		_dates.add_item("DAY %02d / OFFICIAL ROSTER" % workday)
	if _snapshots.is_empty():
		_body.text = "No submitted rosters yet."
	else:
		_dates.select(0)
		_display_snapshot(0)
	show()
	move_to_front()

func _display_snapshot(index: int) -> void:
	if index < 0 or index >= _snapshots.size():
		return
	var snapshot: Dictionary = _snapshots[index]
	var workday: int = int(snapshot.get("operational_day", int(snapshot.get("day", 0)) + 1))
	var board: Dictionary = snapshot.get("board", {})
	var lines: Array[String] = ["OPERATIONAL DAY %02d" % workday, "Submitted on Day %02d" % int(snapshot.get("day", 0)), ""]
	for shift in GameState.SHIFTS:
		var assignment: Dictionary = FieldEventData.get_shift_assignment(workday, str(shift))
		var location: String = FieldEventData.display_location(str(assignment.get("location", "")))
		lines.append(str(shift) + " / " + location)
		var staff: Array = board.get(shift, [])
		for id in staff:
			lines.append("    " + str(id))
		if staff.is_empty():
			lines.append("    --")
		lines.append("")
	lines.append("OFF DUTY")
	for id in board.get("POOL", []):
		lines.append("    " + str(id))
	if board.get("POOL", []).is_empty():
		lines.append("    --")
	_body.text = "\n".join(lines)
	_body.scroll_to_line(0)
