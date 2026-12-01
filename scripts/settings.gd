extends Control
## UI PREFs
## apps/settings.tscn 
## The scanline checkbox controls scenes/crt_overlay.tscn via desktop.gd.


# SECTION 1 / UI NODE REFERENCE
@onready var account: Label = $Padding/Root/Account
@onready var fx_check: CheckButton = $Padding/Root/BodyScroll/Body/FXCheck
@onready var volume_slider: HSlider = $Padding/Root/BodyScroll/Body/VolumeSlider
@onready var weather_button: Button = $Padding/Root/BodyScroll/Body/WeatherTest
@onready var restart_button: Button = $Padding/Root/BodyScroll/Body/Restart
@onready var debug_section: VBoxContainer = $Padding/Root/BodyScroll/Body/DebugSection

func _ready() -> void:
	# SECTION 2 / INITIAL VALUES. The existing custom font is untouched.
	weather_button.hide()
	account.text = "SIGNED IN: " + GameState.login_name
	GameState.login_changed.connect(_refresh_account)
	var desktop: Node = get_tree().get_first_node_in_group("holloway_desktop")
	if desktop != null and desktop.has_method("is_crt_effect_enabled"):
		fx_check.set_pressed_no_signal(bool(desktop.call("is_crt_effect_enabled")))
	fx_check.toggled.connect(_on_scanline_toggled)
	volume_slider.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0)
	volume_slider.value_changed.connect(_on_volume_changed)
	weather_button.pressed.connect(_toggle_weather_preview)
	restart_button.pressed.connect(GameState.reset_demo)
	debug_section.visible = OS.is_debug_build()
	if OS.is_debug_build():
		for target in [6, 12, 14]:
			var button: Button = get_node("Padding/Root/BodyScroll/Body/DebugSection/DebugDays/Day%02d" % target)
			button.pressed.connect(GameState.debug_jump_to_day.bind(target))
		$Padding/Root/BodyScroll/Body/DebugSection/Exhaust.pressed.connect(GameState.debug_exhaust_all)
		$Padding/Root/BodyScroll/Body/DebugSection/Fire.pressed.connect(GameState.debug_finish.bind("TERMINATED"))

func _refresh_account() -> void:
	account.text = "SIGNED IN: " + GameState.login_name

# SECTION 3 / SCANLINES EFFECT
func _on_scanline_toggled(enabled: bool) -> void:
	var desktop: Node = get_tree().get_first_node_in_group("holloway_desktop")
	if desktop != null and desktop.has_method("set_crt_effect"):
		desktop.call("set_crt_effect", enabled)

func _on_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value / 100.0, 0.001)))

# SECTION 4 / WEATHER DEBUG
func _toggle_weather_preview() -> void:
	if GameState.weather_override.is_empty():
		GameState.set_weather_override("NO SIGNAL")
	else:
		GameState.set_weather_override("")
		
