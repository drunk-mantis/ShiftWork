
extends Node

# ==========================================
# AUDIO MANAGER
# ==========================================


# ------------------------------------------
# ambience
# ------------------------------------------

@export_category("Continuous ambience")
@export var office_loop: AudioStream
@export_range(-60.0, 0.0, 1.0) var office_volume_db: float = -20.0


# ------------------------------------------
# sfx
# ------------------------------------------

@export_category("Short sound effects")
@export var click_sound: AudioStream
@export var mail_sound: AudioStream
@export var clock_in_sound: AudioStream
@export var clock_out_sound: AudioStream
@export var warning_sound: AudioStream


# ------------------------------------------
# ui sfx
# ------------------------------------------

@export_category("Special UI sounds")
@export var login_sound: AudioStream
@export var schedule_ok_sound: AudioStream
@export var schedule_fail_sound: AudioStream
@export var typing_sound: AudioStream
@export var tab_sound: AudioStream


# ------------------------------------------
# minesweeper sfx
# ------------------------------------------

@export_category("Minesweeper sounds")
@export var mine_reveal_sound: AudioStream
@export var mine_flag_sound: AudioStream
@export var mine_explode_sound: AudioStream
@export var mine_win_sound: AudioStream


# ------------------------------------------
# music!
# ------------------------------------------

@onready var office_player: AudioStreamPlayer = $OfficeAmbience
@onready var event_player: AudioStreamPlayer = $EventAmbience
@onready var one_shots: Node = $OneShots

var event_fade: Tween
var typing_voice: AudioStreamPlayer


# ==========================================
# initinalization
# ==========================================

func _ready() -> void:
	# Continuous office ambience
	office_player.bus = &"Ambience"
	office_player.volume_db = office_volume_db

	if office_loop != null:
		_enable_loop(office_loop)
		office_player.stream = office_loop
		office_player.play()

	# Anomaly ambience
	event_player.bus = &"Ambience"

	# Detect buttons and tabs added later
	get_tree().node_added.connect(_on_ui_node_added)

	# Register controls already in the scene tree
	_register_existing_buttons()
	_register_existing_tabs()


# ==========================================
# sound loop
# ==========================================

func _enable_loop(audio: AudioStream) -> void:
	if audio is AudioStreamOggVorbis:
		(audio as AudioStreamOggVorbis).loop = true

	elif audio is AudioStreamMP3:
		(audio as AudioStreamMP3).loop = true

	elif audio is AudioStreamWAV:
		(audio as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD


func set_office_ambience_enabled(enabled: bool) -> void:
	if office_player.stream == null:
		return

	if enabled:
		if not office_player.playing:
			office_player.play()

		office_player.stream_paused = false
	else:
		office_player.stream_paused = true


# ==========================================
# Aanomoly ambiance
# ==========================================

func set_event_ambience(
	sound: AudioStream,
	target_db: float = -28.0
) -> void:

	# Stop an existing fade
	if event_fade != null and event_fade.is_running():
		event_fade.kill()

	# Fade out anomaly ambience
	if sound == null:
		if event_player.playing:
			event_fade = create_tween()
			event_fade.tween_property(
				event_player,
				"volume_db",
				-60.0,
				1.0
			)
			event_fade.tween_callback(event_player.stop)
		return

	# Start a new anomaly ambience layer
	event_player.stop()

	_enable_loop(sound)
	event_player.stream = sound
	event_player.volume_db = -60.0
	event_player.play()

	event_fade = create_tween()
	event_fade.tween_property(
		event_player,
		"volume_db",
		target_db,
		1.0
	)


# ==========================================
# sfx player
# ==========================================

func play_sfx(
	sound_name: String,
	volume_offset_db: float = 0.0
) -> void:

	var sound: AudioStream = null

	match sound_name:
		# Basic UI
		"click":
			sound = click_sound

		"mail":
			sound = mail_sound

		"clock_in":
			sound = clock_in_sound

		"clock_out":
			sound = clock_out_sound

		"warning":
			sound = warning_sound

		# Special UI
		"tab":
			sound = tab_sound

		"login":
			sound = login_sound

		"schedule_ok":
			sound = schedule_ok_sound

		"schedule_fail":
			sound = schedule_fail_sound

		"typing":
			sound = typing_sound

		# Minesweeper
		"mine_reveal":
			sound = mine_reveal_sound

		"mine_flag":
			sound = mine_flag_sound

		"mine_explode":
			sound = mine_explode_sound

		"mine_win":
			sound = mine_win_sound

		_:
			push_warning(
				"Unknown sound name: " + sound_name
			)
			return

	# Skip unassigned sounds
	if sound == null:
		return

	# Prevent overlapping typing sounds
	if sound_name == "typing":
		if is_instance_valid(typing_voice):
			if typing_voice.playing:
				return

	# Create an independent sound player
	var voice := AudioStreamPlayer.new()

	voice.bus = &"SFX"
	voice.stream = sound
	voice.volume_db = volume_offset_db

	one_shots.add_child(voice)

	if sound_name == "typing":
		typing_voice = voice

	# Automatically remove after playback
	voice.finished.connect(voice.queue_free)
	voice.play()


# ==========================================
# audio bus volume
# ==========================================

func set_bus_level(
	bus_name: StringName,
	linear_level: float
) -> void:

	var index: int = AudioServer.get_bus_index(bus_name)

	if index < 0:
		push_warning(
			"Audio bus missing: " + str(bus_name)
		)
		return

	AudioServer.set_bus_volume_db(
		index,
		linear_to_db(maxf(linear_level, 0.001))
	)


# ==========================================
# abt ui
# ==========================================

func _on_ui_node_added(node: Node) -> void:
	# New buttons
	if node is BaseButton:
		_register_ui_button(node as BaseButton)

	# New tab containers
	if node is TabContainer:
		_register_ui_tab(node as TabContainer)


# ==========================================
# button sounds
# ==========================================

func _register_existing_buttons() -> void:
	var buttons := get_tree().root.find_children(
		"*",
		"BaseButton",
		true,
		false
	)

	for node in buttons:
		if node is BaseButton:
			_register_ui_button(node as BaseButton)


func _register_ui_button(button: BaseButton) -> void:
	var callback: Callable = _play_ui_click.bind(button)

	# Prevent duplicate signal connections
	if not button.pressed.is_connected(callback):
		button.pressed.connect(callback)


func _play_ui_click(button: BaseButton) -> void:
	# Every ordinary button uses "click".
	# ui_sfx = "none" disables the default sound.
	# Other names can select a different sound.

	var sound_name: String = str(
		button.get_meta("ui_sfx", "click")
	)

	if sound_name == "none":
		return

	play_sfx(sound_name)


# ==========================================
# tab sounds
# ==========================================

func _register_existing_tabs() -> void:
	# Find TabContainers already in the scene tree
	var tab_containers := get_tree().root.find_children(
		"*",
		"TabContainer",
		true,
		false
	)

	for node in tab_containers:
		if node is TabContainer:
			_register_ui_tab(node as TabContainer)


func _register_ui_tab(tab_container: TabContainer) -> void:
	# Each TabContainer has an internal TabBar
	var tab_bar: TabBar = tab_container.get_tab_bar()

	if tab_bar == null:
		return

	# Connect only once
	if not tab_bar.tab_clicked.is_connected(
		_on_tab_clicked
	):
		tab_bar.tab_clicked.connect(_on_tab_clicked)


func _on_tab_clicked(_tab_index: int) -> void:
	# Play sound when the player clicks a tab.
	# Clicking the currently selected tab also plays it.

	play_sfx("tab", -5.0)
