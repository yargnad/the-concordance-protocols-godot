extends Node

var _rain_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _rain_gen: AudioStreamGenerator
var _rain_pb: AudioStreamGeneratorPlayback
var _sfx_gen: AudioStreamGenerator
var _sfx_pb: AudioStreamGeneratorPlayback

var _lp_state: float = 0.0
var _muffle: float = 0.18 # lower = more muffled indoors
var _target_muffle: float = 0.18
var _phase: float = 0.0

func _ready() -> void:
	_rain_player = AudioStreamPlayer.new()
	_rain_gen = AudioStreamGenerator.new()
	_rain_gen.mix_rate = 22050.0
	_rain_gen.buffer_length = 0.25
	_rain_player.stream = _rain_gen
	_rain_player.volume_db = -14.0
	add_child(_rain_player)
	_rain_player.play()
	_rain_pb = _rain_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_sfx_player = AudioStreamPlayer.new()
	_sfx_gen = AudioStreamGenerator.new()
	_sfx_gen.mix_rate = 22050.0
	_sfx_gen.buffer_length = 0.35
	_sfx_player.stream = _sfx_gen
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)
	_sfx_player.play()
	_sfx_pb = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback

func set_environment(zone_id: String) -> void:
	match zone_id:
		"street": _target_muffle = 0.72
		"bookshop": _target_muffle = 0.22
		"hallway", "unit2b": _target_muffle = 0.14
		_: _target_muffle = 0.20

func _process(delta: float) -> void:
	_muffle = lerpf(_muffle, _target_muffle, clampf(delta * 3.0, 0.0, 1.0))
	var vol: float = GameState.config.get("master_vol", 0.8)
	_rain_player.volume_db = linear_to_db(maxf(0.001, vol * 0.22))
	_sfx_player.volume_db = linear_to_db(maxf(0.001, vol * 0.45))

	if _rain_pb:
		var frames := _rain_pb.get_frames_available()
		for i in range(frames):
			var white := randf_range(-1.0, 1.0)
			_lp_state += (_muffle * 0.45) * (white - _lp_state)
			# Deep 58Hz urban electrical hum blended softly under rain
			_phase += 58.0 / 22050.0
			var hum := sin(_phase * TAU) * 0.055
			var sample := (_lp_state * 0.55 + hum)
			_rain_pb.push_frame(Vector2(sample, sample * 0.96))

func play_chime(is_warning: bool = false) -> void:
	if not _sfx_pb:
		return
	var f1 := 240.0 if is_warning else 520.0
	var f2 := 180.0 if is_warning else 780.0
	var n := mini(_sfx_pb.get_frames_available(), 3400)
	for i in range(n):
		var t := float(i) / 22050.0
		var env := exp(-t * 9.5)
		var s := (sin(TAU * f1 * t) * 0.5 + sin(TAU * f2 * t) * 0.35) * env * 0.45
		_sfx_pb.push_frame(Vector2(s, s))

func play_triptych_slash() -> void:
	if not _sfx_pb:
		return
	var n := mini(_sfx_pb.get_frames_available(), 5500)
	for i in range(n):
		var t := float(i) / 22050.0
		var env := exp(-t * 5.2)
		var sweep := lerpf(160.0, 52.0, minf(1.0, t * 4.5))
		var noise := randf_range(-0.3, 0.3) * exp(-t * 14.0)
		var s := (sin(TAU * sweep * t) * 0.65 + noise) * env * 0.65
		_sfx_pb.push_frame(Vector2(s, s))
