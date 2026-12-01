extends Control
## Minesweeper!!!!!!!!!!!!

const WIDTH := 8
const BOMBS := 10
const CELL_SIZE := 35

@onready var root: VBoxContainer = $Padding/Root
@onready var grid: GridContainer = $Padding/Root/Board
@onready var toolbar: HBoxContainer = $Padding/Root/Toolbar
@onready var state: Label = $Padding/Root/Toolbar/State
@onready var reset_button: Button = $Padding/Root/Toolbar/Reset

var buttons: Array[Button] = []
var bombs: Dictionary = {}
var revealed: Dictionary = {}
var flags: Dictionary = {}
var started := false
var ended := false


func _ready() -> void:
	root.move_child(toolbar, root.get_child_count() - 1)
	root.add_theme_constant_override("separation", 5)
	root.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	grid.columns = WIDTH
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)

	state.add_theme_font_size_override("font_size", 10)
	reset_button.pressed.connect(_reset)

	var raised := _raised_style()
	var lowered := _lowered_style()

	for i in range(WIDTH * WIDTH):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
		btn.text = ""
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.focus_mode = Control.FOCUS_NONE

		btn.add_theme_font_size_override("font_size", 13)

		btn.add_theme_color_override(
			"font_color", Color("#253A57")
		)
		btn.add_theme_color_override(
			"font_hover_color", Color("#253A57")
		)
		btn.add_theme_color_override(
			"font_pressed_color", Color("#253A57")
		)
		btn.add_theme_color_override(
			"font_disabled_color", Color("#253A57")
		)

		btn.add_theme_stylebox_override("normal", raised)
		btn.add_theme_stylebox_override("hover", raised)
		btn.add_theme_stylebox_override("pressed", lowered)
		btn.add_theme_stylebox_override("disabled", lowered)
		btn.add_theme_stylebox_override(
			"focus", StyleBoxEmpty.new()
		)

		btn.tooltip_text = "Right click to flag"

		grid.add_child(btn)
		buttons.append(btn)
		btn.gui_input.connect(_on_cell_input.bind(i))
		btn.set_meta("ui_sfx", "none")

	_reset()


# -----------------------------------
# box
# -----------------------------------

func _raised_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#D8E3F2")
	sb.set_border_width_all(1)
	sb.border_color = Color("#8099B8")

	sb.shadow_color = Color(0.08, 0.14, 0.24, 0.20)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(1, 1)

	return sb


func _lowered_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#B7C7DB")
	sb.set_border_width_all(1)
	sb.border_color = Color("#6E84A3")
	return sb


# -----------------------------------
# reset btn
# -----------------------------------

func _reset() -> void:
	bombs.clear()
	revealed.clear()
	flags.clear()

	started = false
	ended = false

	state.text = "RIGHT CLICK to FLAG"

	for btn in buttons:
		btn.disabled = false
		btn.text = ""


# -----------------------------------
# clicks
# -----------------------------------

func _on_cell_input(event: InputEvent, index: int) -> void:
	if not (event is InputEventMouseButton):
		return

	var mouse := event as InputEventMouseButton

	if not mouse.pressed or ended:
		return

	var flag_click := mouse.button_index == MOUSE_BUTTON_RIGHT

	flag_click = flag_click or (
		mouse.button_index == MOUSE_BUTTON_LEFT
		and (mouse.shift_pressed or mouse.ctrl_pressed)
	)

	if flag_click:
		_toggle_flag(index)
		buttons[index].accept_event()

	elif mouse.button_index == MOUSE_BUTTON_LEFT:
		_reveal(index)
		buttons[index].accept_event()


# -----------------------------------
# flag
# -----------------------------------

func _toggle_flag(index: int) -> void:
	if ended or revealed.has(index):
		return

	if flags.has(index):
		flags.erase(index)
	elif flags.size() < BOMBS:
		flags[index] = true
	else:
		return
	AudioManager.play_sfx("mine_flag")

	buttons[index].text = "🚩" if flags.has(index) else ""

	state.text = "%d MINES LEFT / SHIFT+CLICK: FLAG" % (
		BOMBS - flags.size()
	)


# -----------------------------------
# neighbors
# -----------------------------------

func _neighbors(index: int) -> Array[int]:
	var result: Array[int] = []

	var x: int = index % WIDTH
	var y: int = int(index / WIDTH)

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue

			var nx: int = x + dx
			var ny: int = y + dy

			if nx >= 0 and nx < WIDTH and ny >= 0 and ny < WIDTH:
				result.append(ny * WIDTH + nx)

	return result


# -----------------------------------
# mine generation
# -----------------------------------

func _scatter(safe_index: int) -> void:
	while bombs.size() < BOMBS:
		var index: int = randi_range(0, WIDTH * WIDTH - 1)

		if index != safe_index and not bombs.has(index):
			bombs[index] = true


# -----------------------------------
# reveal cells
# -----------------------------------

func _reveal(index: int) -> void:
	if ended or flags.has(index) or revealed.has(index):
		return

	if not started:
		started = true
		_scatter(index)

	if bombs.has(index):
		AudioManager.play_sfx("mine_explode")
		ended = true
		state.text = "YOU LOST!!!"

		for key in bombs.keys():
			buttons[int(key)].text = "*"
		return

	var pending: Array[int] = [index]

	while not pending.is_empty():
		var cell: int = pending.pop_back()

		if revealed.has(cell) or flags.has(cell):
			continue

		revealed[cell] = true
		buttons[cell].disabled = true

		var count := 0

		for neighbor in _neighbors(cell):
			if bombs.has(neighbor):
				count += 1

		buttons[cell].text = str(count) if count > 0 else ""

		if count == 0:
			for neighbor in _neighbors(cell):
				if not revealed.has(neighbor) and not bombs.has(neighbor):
					pending.append(neighbor)

	if revealed.size() == WIDTH * WIDTH - BOMBS:
		ended = true
		state.text = "ALL CLEAR / WELL DONE"
		AudioManager.play_sfx("mine_win")
	else:
		AudioManager.play_sfx("mine_reveal")
