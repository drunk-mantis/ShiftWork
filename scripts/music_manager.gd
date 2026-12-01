extends Node
#	playback continues when the player window is minimized.

signal playback_changed

const TRACKS = [
	{"title": "DESK LAMP", "subtitle": "A pleasantly ordinary workday", "file": "res://assets/music/monume-retro-arcade-game-music-577980.mp3", "length": "01:57"},
	{"title": "NIGHT SHIFT", "subtitle": "Sleep tight my darling", "file": "res://assets/music/catch22music-exploring-vaporwave-381587.mp3", "length": "03:13"},
	{"title": "SIGNAL DRIFT", "subtitle": "Signal from downstairs", "file": "res://assets/music/lux_aeterna_2026-dark-liminal-void-ambient-558010.mp3", "length": "02:10"},
	{"title": "AFTER HOURS", "subtitle": "Home sweet home", "file": "res://assets/music/toiletplungerstudios-lavender-clouds-391211.mp3", "length": "03:34"},
	{"title": "CUPIDS ARROW", "subtitle": "Define love", "file": "res://assets/music/lux-aeterna-liminal-rest-603502.mp3", "length": "02:14"},
	{"title": "MONOLITH", "subtitle": "Where are you from?", "file": "res://assets/music/lux_aeterna_2026-liminal-hallucination-602727.mp3", "length": "01:42"},
	{"title": "STAY ALIVE", "subtitle": "Going up", "file": "res://assets/music/andriih-elevator-elevator-music-599228.mp3", "length": "02:12"}
]

var sequential_playback: bool = false
var current_index: int = -1
var music_volume: float = 0.75
# Per-track compensation in dB, ordered as TRACKS.
const TRACK_GAIN_DB := [2.0, -3.0, 2.0, 2.0, 2.0, 2.0, 2.0]
var player: AudioStreamPlayer
var day_ducked: bool = false
var volume_transition: Tween

func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)
	player.bus = "Music"
	player.volume_db = linear_to_db(music_volume)
	player.finished.connect(_on_finished)

func play_track(index: int) -> void:
	if index < 0 or index >= TRACKS.size():
		return
	current_index = index
	var stream: AudioStream = load(str(TRACKS[index]["file"]))
	if stream == null:
		push_error("Missing music file: " + str(TRACKS[index]["file"]))
		playback_changed.emit()
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	player.stop()
	player.stream = stream
	player.volume_db = _target_volume_db(day_ducked)
	player.play()
	player.stream_paused = false
	playback_changed.emit()

func toggle_pause() -> void:
	if current_index < 0:
		play_track(0)
		return
	if not player.playing:
		player.play()
	else:
		player.stream_paused = not player.stream_paused
	playback_changed.emit()

func stop_track() -> void:
	player.stop()
	playback_changed.emit()

func is_audible() -> bool:
	return player.playing and not player.stream_paused

func state_text() -> String:
	if current_index < 0:
		return "SELECT A TRACK"
	if not player.playing:
		return "STOPPED"
	if player.stream_paused:
		return "PAUSED"
	return "PLAYING"

func set_music_volume(volume: float) -> void:
	music_volume = clampf(volume, 0.0, 1.0)
	if volume_transition != null and volume_transition.is_running():
		volume_transition.kill()
	player.volume_db = _target_volume_db(day_ducked)
	playback_changed.emit()



func fade_for_clockout(duck: bool) -> void:
	day_ducked = duck
	if player == null:
		return
	if volume_transition != null and volume_transition.is_running():
		volume_transition.kill()
	volume_transition = create_tween()
	volume_transition.tween_property(player, "volume_db", _target_volume_db(duck), 0.55 if duck else 0.8)

func _on_finished() -> void:
	if sequential_playback and current_index >= 0 and not TRACKS.is_empty():
		play_track((current_index + 1) % TRACKS.size())
	else:
		playback_changed.emit()

func _target_volume_db(duck: bool) -> float:
	if music_volume <= 0.0:
		return -80.0
	var gain: float = float(TRACK_GAIN_DB[current_index]) if current_index >= 0 and current_index < TRACK_GAIN_DB.size() else 0.0
	return minf(0.0, linear_to_db(music_volume) + gain) + (linear_to_db(0.18) if duck else 0.0)
