extends Node
## Audio: pooled one-shot SFX, named loops, and a two-layer music track whose top
## layer fades in with height. Files: assets/audio/sfx/<name>.wav, assets/audio/music/*.ogg

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_BASE := "res://assets/audio/music/jungle_base.ogg"
const MUSIC_LAYER := "res://assets/audio/music/jungle_layer.ogg"
const POOL := 12

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _loops := {}
var _music_base: AudioStreamPlayer
var _music_layer: AudioStreamPlayer
var _intensity := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), -6.0)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music_base = _make_music(MUSIC_BASE)
	_music_layer = _make_music(MUSIC_LAYER)
	apply_settings()


func _make_music(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamOggVorbis:
			s.loop = true
		p.stream = s
	add_child(p)
	return p


func apply_settings() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), not GameState.settings.get("music", true))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), not GameState.settings.get("sfx", true))


func _stream(sfx_name: String) -> AudioStream:
	if not _streams.has(sfx_name):
		var path := SFX_DIR + sfx_name + ".wav"
		_streams[sfx_name] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sfx_name]


func sfx(sfx_name: String, volume_db := 0.0, pitch_jitter := 0.06) -> void:
	var s := _stream(sfx_name)
	if s == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


## Starts or stops a named looping sound (heartbeat, strain, buzz).
func loop(sfx_name: String, on: bool, volume_db := 0.0) -> void:
	if on:
		if _loops.has(sfx_name):
			(_loops[sfx_name] as AudioStreamPlayer).volume_db = volume_db
			return
		var s := _stream(sfx_name)
		if s == null:
			return
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.stream = s
		p.volume_db = volume_db
		add_child(p)
		p.finished.connect(p.play)
		p.play()
		_loops[sfx_name] = p
	elif _loops.has(sfx_name):
		(_loops[sfx_name] as AudioStreamPlayer).queue_free()
		_loops.erase(sfx_name)


func stop_loops() -> void:
	for k in _loops.keys():
		loop(k, false)


func play_music() -> void:
	if _music_base.stream and not _music_base.playing:
		_music_base.play()
		if _music_layer.stream:
			_music_layer.volume_db = -60.0
			_music_layer.play()


func stop_music() -> void:
	_music_base.stop()
	_music_layer.stop()


## 0..1. Fades in the intensity layer (spec §10: layers added with height).
func set_intensity(v: float) -> void:
	_intensity = clampf(v, 0.0, 1.0)


func _process(delta: float) -> void:
	if _music_layer.playing:
		var target := linear_to_db(maxf(_intensity, 0.001))
		_music_layer.volume_db = move_toward(_music_layer.volume_db, target, 20.0 * delta)
		# keep layers in sync
		if absf(_music_layer.get_playback_position() - _music_base.get_playback_position()) > 0.08:
			_music_layer.seek(_music_base.get_playback_position())
