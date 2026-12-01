extends Control
## apps/music_player.tscn.
@onready var track_name: Label = $Padding/Root/Head/LCD/LCDPadding/Info/TrackName
@onready var status_label: Label = $Padding/Root/Head/LCD/LCDPadding/Info/Status
@onready var picker: OptionButton = $Padding/Root/TrackPicker
@onready var progress: HSlider = $Padding/Root/PositionRow/Seek
@onready var time_label: Label = $Padding/Root/PositionRow/Time
@onready var play_button: Button = $Padding/Root/Controls/PlayPause
@onready var volume_slider: HSlider = $Padding/Root/Controls/Volume
@onready var previous: Button = $Padding/Root/Controls/Prev
@onready var next_button: Button = $Padding/Root/Controls/Next
@onready var stop_button: Button = $Padding/Root/Controls/Stop
@onready var track_subtitle: Label = $Padding/Root/Head/LCD/LCDPadding/Info/Brand
var update_timer: Timer
var user_scrubbing := false

func _ready() -> void:
	for i in range(MusicManager.TRACKS.size()):
		picker.add_item("%02d   %s" % [i+1, MusicManager.TRACKS[i]["title"]], i)
	picker.item_selected.connect(_select_track)
	play_button.pressed.connect(MusicManager.toggle_pause)
	previous.pressed.connect(_previous_track)
	next_button.pressed.connect(_next_track)
	stop_button.pressed.connect(MusicManager.stop_track)
	volume_slider.set_value_no_signal(MusicManager.music_volume * 100.0)
	volume_slider.value_changed.connect(_set_volume)
	progress.drag_started.connect(func(): user_scrubbing = true)
	progress.drag_ended.connect(_finish_scrub)
	MusicManager.playback_changed.connect(_refresh)
	update_timer = Timer.new()
	update_timer.wait_time = 0.25
	update_timer.timeout.connect(_refresh_progress)
	add_child(update_timer)
	update_timer.start()
	_refresh()

func _select_track(index: int) -> void:
	MusicManager.play_track(index)

func _set_volume(value: float) -> void:
	MusicManager.set_music_volume(value / 100.0)

func _previous_track() -> void:
	MusicManager.play_track(posmod(MusicManager.current_index - 1, MusicManager.TRACKS.size()))

func _next_track() -> void:
	MusicManager.play_track(posmod(MusicManager.current_index + 1, MusicManager.TRACKS.size()))

func _finish_scrub(_changed: bool) -> void:
	user_scrubbing = false
	if MusicManager.player != null and MusicManager.player.stream != null:
		MusicManager.player.seek(progress.value)

func _refresh() -> void:
	var idx: int = MusicManager.current_index
	track_name.text = "NO DISC" if idx < 0 else str(MusicManager.TRACKS[idx]["title"])
	track_subtitle.text = "HOLLOWAY CD" if idx < 0 else str(MusicManager.TRACKS[idx]["subtitle"])
	status_label.text = MusicManager.state_text()
	play_button.text = "Ⅱ" if MusicManager.is_audible() else "▶"
	if idx >= 0:
		picker.select(idx)
	_refresh_progress()

func _refresh_progress() -> void:
	var audio: AudioStreamPlayer = MusicManager.player
	if audio == null:
		return
	var secs: float = audio.get_playback_position() if audio.playing else 0.0
	var duration: float = audio.stream.get_length() if audio.stream != null else 16.0
	progress.max_value = maxf(duration, 1.0)
	if not user_scrubbing:
		progress.set_value_no_signal(secs)
	time_label.text = "%02d:%02d / %02d:%02d" % [int(secs / 60.0), int(secs) % 60, int(duration / 60.0), int(duration) % 60]
