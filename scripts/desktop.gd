extends Control
## Main OS scene. Desktop, floating windows and persistent taskbar.
const Retro = preload("res://scripts/retro_ui.gd")
const WindowScene = preload("res://scenes/app_window.tscn")
const EndingScreenScene = preload("res://scenes/ending_screen.tscn")
const WeatherData = preload("res://scripts/weather_data.gd")
const STORY_MONTH := 11 #天氣用 可改動
const APPS := [
	{"id":"planner", "name":"Shift Planner", "icon":"▦", "scene":preload("res://apps/shift_planner.tscn"), "rect":Rect2(24, 12, 976, 694)},
	{"id":"personnel", "name":"Personnel DB", "icon":"▣", "scene":preload("res://apps/personnel_db.tscn"), "rect":Rect2(165, 92, 700, 518)},
	{"id":"mail", "name":"Internal Mail", "icon":"✉", "scene":preload("res://apps/mail.tscn"), "rect":Rect2(166, 90, 690, 510)},
	{"id":"attendance", "name":"Attendance", "icon":"◷", "scene":preload("res://apps/attendance.tscn"), "rect":Rect2(225, 142, 600, 415)},
	{"id":"music", "name":"Music", "icon":"♪", "scene":preload("res://apps/music_player.tscn"), "rect":Rect2(340, 200, 350, 204)},
	{"id":"handbook", "name":"Handbook", "icon":"▤", "scene":preload("res://apps/handbook.tscn"), "rect":Rect2(200, 105, 645, 480)},
	{"id":"notepad", "name":"Notepad", "icon":"N", "scene":preload("res://apps/notepad.tscn"), "rect":Rect2(290, 160, 400, 450)},
	{"id":"worklog", "name":"Activity Records", "icon":"W", "scene":preload("res://apps/worklog.tscn"), "rect":Rect2(156, 70, 740, 535)},
	{"id":"mines", "name":"Minesweeper", "icon":"M", "scene":preload("res://apps/minesweeper.tscn"), "rect":Rect2(350, 155, 345, 390)},
	{"id":"settings", "name":"Settings", "icon":"⚙", "scene":preload("res://apps/settings.tscn"), "rect":Rect2(250, 148, 480, 352)}
]
const WEATHER_ICONS := {
	"SUNNY": "res://assets/ui/sun.png",
	"CLOUDY": "res://assets/ui/cloud.png",
	"RAIN": "res://assets/ui/rain.png",
	"FOG": "res://assets/ui/fog.png",
	"ANOMALY": "res://assets/ui/warning-sign.png"
}
# 右下
const STORY_START_YEAR := 2026
const STORY_START_MONTH := 11
const STORY_START_DAY := 17
const CLOCK_HOURS := [
	9, 9, 10, 14, 13, 9, 8,
	9, 8, 13, 15, 10, 13, 9
]
@onready var wallpaper: TextureRect = $Wallpaper
@onready var icon_column: GridContainer = $DesktopIcons
@onready var window_area: Control = $WindowArea
@onready var taskbar: PanelContainer = $TaskbarLayer/Taskbar
var windows: Dictionary = {}
var task_buttons: Dictionary = {}
var app_badges: Dictionary = {}
var clock_label: Label
var weather_label: Label
var weather_icon: TextureRect
var clock_timer: Timer
var _last_unread_count: int = 0

const DISPLAY_PREFS_PATH := "user://holloway_display.cfg"
@onready var crt_scanlines: ColorRect = $CRTOverlay/Scanlines
var crt_effect_enabled := true

func _ready() -> void:
	add_to_group("holloway_desktop")
	_load_display_preferences()

	$WindowArea/EditorPreviewWindow.hide()
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_SCALE
	taskbar.add_theme_stylebox_override("panel", Retro.frame(Color("#bacce0"), Retro.DEEP, 2))
	_build_desktop_icons()
	_build_taskbar()
	_build_windows()
	GameState.day_changed.connect(_refresh_day)
	GameState.notice.connect(_show_notice)
	GameState.weather_changed.connect(_refresh_weather)
	GameState.profile_requested.connect(_open_profile)
#	----mail noti--------------
	_last_unread_count = GameState.unread_count()
	GameState.mail_changed.connect(_on_mail_changed)
	GameState.ending_changed.connect(_on_ending_changed)
# ----weather-------------------
	_refresh_weather()
	clock_timer = Timer.new()
	clock_timer.wait_time = 1.0
	clock_timer.ignore_time_scale = true
	clock_timer.timeout.connect(_refresh_clock)
	add_child(clock_timer)
	clock_timer.start()
	_refresh_clock()
	_refresh_badges()
	# Layer 20 presents the final opened email above all OS windows.
	add_child(EndingScreenScene.instantiate())
	# Recover final inbox on a continued save even if its earlier signal was missed.
	if GameState.week_finished and not GameState.ending_sequence_started:
		_on_ending_changed.call_deferred()

func _build_desktop_icons() -> void:
#	desktop icon in scenes/desktop.tscn.
	for app in APPS:
		if str(app["id"]) == "settings":
			continue
		var root := get_node_or_null("DesktopIcons/Icon_" + str(app["id"])) as Control
		if root == null:
			push_warning("Desktop icon missing for " + str(app["id"]))
			continue
		var button := root.get_node_or_null("Launch") as Button
		if button == null:
			push_warning("Launch button missing for " + str(app["id"]))
			continue
		button.pressed.connect(_launch.bind(str(app["id"])))
		app_badges[str(app["id"])] = root.get_node("Badge")

func _refresh_badges() -> void:
	for app_id in app_badges.keys():
		var count: int = GameState.app_notice_count(str(app_id))
		var badge: Label = app_badges[app_id]
		badge.visible = str(app_id) != "personnel" and count > 0
		badge.text = "●"
		if task_buttons.has(app_id):
			var task: Button = task_buttons[app_id]
			var app_name: String = ""
			for app in APPS:
				if str(app["id"]) == str(app_id):
					app_name = str(app["name"])
					break
			task.text = app_name  # Badges live on desktop icons, not app titles.

func _on_ending_changed() -> void:
	_launch("mail")
	var window = windows["mail"]
	if window.app_content != null and window.app_content.has_method("open_ending_letter"):
		window.app_content.call("open_ending_letter")
	_refresh_badges()

func _build_taskbar() -> void:
#	Taskbar buttons & clock, scenes/desktop.tscn.
	var bar := $TaskbarLayer/Taskbar/Padding/Bar as HBoxContainer
	var settings := bar.get_node("Settings") as Button
	var power := bar.get_node("Power") as Button
	settings.tooltip_text = "User settings"
	power.tooltip_text = "Shut down simulation"
	settings.pressed.connect(_launch.bind("settings"))
	power.pressed.connect(_confirm_shutdown)
	var running := bar.get_node("RunningApps") as HBoxContainer
	for app in APPS:
		if str(app["id"]) == "settings":
			continue
		var task := Button.new()
		task.text = str(app["name"])
		task.tooltip_text = "Restore " + str(app["name"])
		task.custom_minimum_size = Vector2(92, 0)
		task.add_theme_font_size_override("font_size", 11)
		task.clip_text = true
		task.visible = false
		task.pressed.connect(_toggle_window.bind(str(app["id"])))
		task_buttons[app["id"]] = task
		running.add_child(task)
	weather_icon = bar.get_node("WeatherIcon")
	weather_label = bar.get_node("Weather")
	clock_label = bar.get_node("Clock")
	clock_label.tooltip_text = "Time from your local computer"


func _refresh_clock() -> void:
	if clock_label == null:
		return

#	只有分鐘與玩家同步
	var system_time: Dictionary = Time.get_datetime_dict_from_system(false)
	var minute: int = int(system_time["minute"])

	var start_date: Dictionary = {
		"year": STORY_START_YEAR,
		"month": STORY_START_MONTH,
		"day": STORY_START_DAY,
		"hour": 0,
		"minute": 0,
		"second": 0
	}

	var start_unix: int = Time.get_unix_time_from_datetime_dict(start_date)
	var current_unix: int = start_unix + (GameState.day - 1) * 86400
	var story_date: Dictionary = Time.get_datetime_dict_from_unix_time(current_unix)

	clock_label.text = "%02d:%02d\n%02d/%02d" % [
		CLOCK_HOURS[GameState.day - 1],
		minute,
		int(story_date["month"]),
		int(story_date["day"])
	]



func _refresh_weather() -> void:
	if weather_label == null or weather_icon == null:
		return

	var weather_type: String

	if not GameState.weather_override.is_empty():
		weather_label.text = GameState.weather_override
		weather_type = "ANOMALY"

	else:
		var weather: Dictionary = WeatherData.for_day(
			GameState.day,
			STORY_MONTH
		)

		weather_label.text = tr(str(weather["title"])) + "\n" + str(weather["temp"])
		weather_type = str(weather["title"]).strip_edges().to_upper()

	var icon_path: String = str(
		WEATHER_ICONS.get(weather_type, "")
	)

	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		weather_icon.texture = load(icon_path)
	else:
		weather_icon.texture = null
		push_warning("Weather icon missing: " + weather_type)


func _build_windows() -> void:
	for app in APPS:
		var w = WindowScene.instantiate()
		w.app_id = str(app["id"])
		w.display_title = str(app["name"]) + " — Holloway Institute"
		w.app_scene = app["scene"]
		w.initial_rect = app["rect"]
		window_area.add_child(w)
		w.visibility_requested.connect(_on_visibility_requested)
		w.closed_requested.connect(_on_closed_requested)
		w.focus_requested.connect(_bring_to_front)
		windows[app["id"]] = w
		if str(app["id"]) == "attendance" and w.app_content != null:
			w.app_content.connect("return_requested", _close_attendance_app)
		w.hide()

func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	# Find the TOPMOST window under the mouse, never bring a lower overlapping window forward by hover.
	var point: Vector2 = window_area.get_local_mouse_position()
	for i in range(window_area.get_child_count() - 1, -1, -1):
		var child: Node = window_area.get_child(i)
		if child == window_area.get_node("EditorPreviewWindow") or not (child is Control):
			continue
		var w: Control = child as Control
		if w.visible and Rect2(w.position, w.size).has_point(point):
			_bring_to_front(str(w.get("app_id")))
			break

func _launch(app_id: String) -> void:
	var w = windows[app_id]
	if task_buttons.has(app_id):
		task_buttons[app_id].hide()
	_bring_to_front(app_id)
	w.open_animated()
	GameState.mark_app_seen(app_id)
	if w.app_content != null and w.app_content.has_method("on_app_opened"):
		w.app_content.call("on_app_opened")
	_refresh_badges()

func _toggle_window(app_id: String) -> void:
	# Only minimized windows appear on the taskbar. Clicking restores them.
	var w = windows[app_id]
	if not w.visible:
		_bring_to_front(app_id)
		w.open_animated()
		if task_buttons.has(app_id):
			task_buttons[app_id].hide()
		GameState.mark_app_seen(app_id)
		if w.app_content != null and w.app_content.has_method("on_app_opened"):
			w.app_content.call("on_app_opened")
		_refresh_badges()
	else:
		w.hide()
		if task_buttons.has(app_id):
			task_buttons[app_id].show()

func _bring_to_front(app_id: String) -> void:
	var w: Control = windows[app_id]
	window_area.move_child(w, window_area.get_child_count() - 1)

func _on_visibility_requested(app_id: String, is_visible: bool) -> void:
	# Taskbar lists only windows that have been minimized.
	if task_buttons.has(app_id):
		task_buttons[app_id].visible = not is_visible

func _on_closed_requested(app_id: String) -> void:
	# Unlike minimize, true Close removes the taskbar entry.
	if task_buttons.has(app_id):
		task_buttons[app_id].hide()

func _refresh_day() -> void:
	# NEW DAY: close all open/minimized app windows before CLOCK IN.
	# Keep gameplay progress, mail and MusicManager audio unchanged.
	_close_windows_for_new_day()
	_refresh_weather()
	_refresh_badges()

func _show_notice(_message: String) -> void:
	# Arrival of mail now uses the desktop red dot, not a blocking system alert.
	_refresh_badges()

func _close_attendance_app() -> void:
	var w: Control = windows["attendance"] as Control
	w.hide()
	_on_closed_requested("attendance")

func _confirm_shutdown() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "! Shut down"
	dialog.dialog_text = "Leaving early?"
	dialog.ok_button_text = "EXIT"
	dialog.cancel_button_text = "CANCEL"

	var dialog_theme: Theme = theme.duplicate() as Theme

	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#E4ECF5")
	panel.border_color = Color("#829AB4")
	panel.set_border_width_all(2)
	panel.content_margin_left = 16
	panel.content_margin_right = 16
	panel.content_margin_top = 16
	panel.content_margin_bottom = 16

	dialog_theme.set_stylebox("panel", "AcceptDialog", panel)
	dialog_theme.set_color("font_color", "Label", Color("#243449"))

	dialog.theme = dialog_theme

	add_child(dialog)

	dialog.confirmed.connect(func(): get_tree().quit())
	dialog.canceled.connect(dialog.queue_free)

	dialog.popup_centered(Vector2i(340, 150))

func _open_profile(employee_id: String) -> void:
	_launch("personnel")
	var window = windows["personnel"]
	if window.app_content != null and window.app_content.has_method("show_employee"):
		window.app_content.call("show_employee", employee_id)


# ----u got a mail-------------------------------

func _on_mail_changed() -> void:
	var unread_now: int = GameState.unread_count()
#	只有未讀數量增加才播放
	if unread_now > _last_unread_count:
		AudioManager.play_sfx("mail", -5.0)

	_last_unread_count = unread_now
	_refresh_badges()


# ---- NEW WORKDAY & CLEAN DESKTOP -----------------
func _close_windows_for_new_day() -> void:
#	Hide all windows, whether they are open or minimized.
	for app_id in windows.keys():
		var app_window: Control = windows[app_id] as Control
		if is_instance_valid(app_window):
			app_window.hide()

#	The taskbar should show no minimized apps on a fresh workday.
	for app_id in task_buttons.keys():
		var task_button: Button = task_buttons[app_id] as Button
		if is_instance_valid(task_button):
			task_button.hide()


# ---- USER PREFERENCE ------------------------------
# This saves only the cosmetic scanline toggle, separate from story progress.
func _load_display_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(DISPLAY_PREFS_PATH) == OK:
		crt_effect_enabled = bool(config.get_value("display", "scanlines", true))
	crt_scanlines.visible = crt_effect_enabled

func is_crt_effect_enabled() -> bool:
	return crt_effect_enabled

func set_crt_effect(enabled: bool) -> void:
	crt_effect_enabled = enabled
	crt_scanlines.visible = enabled
	var config := ConfigFile.new()
	config.set_value("display", "scanlines", enabled)
	var save_error: int = config.save(DISPLAY_PREFS_PATH)
	if save_error != OK:
		push_warning("Could not save visual preferences: %s" % save_error)
