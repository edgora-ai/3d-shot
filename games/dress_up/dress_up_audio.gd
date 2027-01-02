class_name DressUpAudio
extends Node

## Starlight Dress-Up Studio Audio Engine
## Plays 44.1 kHz stereo synthesized .mp3 pop songs & warm celesta/Rhodes chimes
## plus crisp lightweight tactile SFX with instant zero-stall mobile boot.

const SR := 16000
const LOBBY_BGM_PATH := "res://assets/dress_up/audio/dressup_lobby.mp3"
const SONG_PATHS := [
	"res://assets/dress_up/audio/song_starlight.mp3",
	"res://assets/dress_up/audio/song_candy_party.mp3",
	"res://assets/dress_up/audio/song_moonlight_waltz.mp3",
]
const SONG_NAMES := ["闪耀星梦曲", "彩虹草莓派对", "月光仙子舞曲"]
const SONG_BPMS := [118.0, 124.0, 108.0]

var muted := false
var bgm_enabled := true
var dance_bgm := false
var dance_track_idx := 0
var _sfx: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _voice_i := 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_lullaby: AudioStream = null
var _bgm_tracks: Array[AudioStream] = [null, null, null]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20270102
	_build_sfx_bank()
	for _i in 12:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_voices.append(p)
	_bgm_lullaby = _load_loop_mp3(LOBBY_BGM_PATH)
	_bgm_tracks[0] = _load_loop_mp3(SONG_PATHS[0])
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -12.0
	add_child(_bgm_player)
	if _bgm_lullaby != null:
		_bgm_player.stream = _bgm_lullaby
		if bgm_enabled and not muted and DisplayServer.get_name() != "headless":
			_bgm_player.play()


func _load_loop_mp3(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = true
	return st


func _exit_tree() -> void:
	stop_all()
	_bgm_lullaby = null
	_bgm_tracks = [null, null, null]
	_sfx.clear()
	_voices.clear()


func stop_all() -> void:
	for v in _voices:
		if is_instance_valid(v):
			v.stop()
			v.stream = null
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null


func toggle_mute() -> bool:
	muted = not muted
	if muted:
		stop_all()
	elif bgm_enabled and is_instance_valid(_bgm_player):
		_bgm_player.stream = _current_dance_stream() if dance_bgm else _bgm_lullaby
		if DisplayServer.get_name() != "headless" and _bgm_player.stream != null:
			_bgm_player.play()
	return muted


func _current_dance_stream() -> AudioStream:
	var idx := clampi(dance_track_idx, 0, SONG_PATHS.size() - 1)
	if _bgm_tracks[idx] == null:
		_bgm_tracks[idx] = _load_loop_mp3(SONG_PATHS[idx])
	return _bgm_tracks[idx] if _bgm_tracks[idx] != null else _bgm_lullaby


func current_song_name() -> String:
	return String(SONG_NAMES[clampi(dance_track_idx, 0, SONG_NAMES.size() - 1)])


func current_song_bpm() -> float:
	return float(SONG_BPMS[clampi(dance_track_idx, 0, SONG_BPMS.size() - 1)])


func cycle_dance_track() -> int:
	dance_track_idx = (dance_track_idx + 1) % SONG_NAMES.size()
	if dance_bgm:
		set_bgm_mode(true)
	return dance_track_idx


func set_bgm_mode(dance_mode: bool) -> void:
	dance_bgm = dance_mode
	if dance_mode and muted:
		muted = false
	if not is_instance_valid(_bgm_player):
		return
	var target_s := _current_dance_stream() if dance_mode else _bgm_lullaby
	_bgm_player.volume_db = -8.5 if dance_mode else -12.0
	if _bgm_player.stream != target_s:
		_bgm_player.stream = target_s
	if bgm_enabled and not muted and DisplayServer.get_name() != "headless" and _bgm_player.stream != null:
		_bgm_player.play(0.0)


func play(clip_id: String, gain_db := -6.0, pitch := 1.0) -> void:
	if muted or not _sfx.has(clip_id) or _voices.is_empty() or DisplayServer.get_name() == "headless":
		return
	var p := _voices[_voice_i]
	_voice_i = (_voice_i + 1) % _voices.size()
	p.stream = _sfx[clip_id]
	p.volume_db = gain_db
	p.pitch_scale = pitch * _rng.randf_range(0.985, 1.015)
	p.play()


func has_clip(clip_id: String) -> bool:
	return _sfx.has(clip_id)


func _synth(dur: float, fn: Callable) -> AudioStreamWAV:
	var n := maxi(64, roundi(dur * float(SR)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		buf[i] = clampf(float(fn.call(t, float(i) / float(n))), -0.90, 0.90)
	return PlatformSfxSynthesizer.make_pcm_wav(buf, SR)


func _note_bell(t: float, freq: float, dec := 9.0) -> float:
	if t < 0.0:
		return 0.0
	var env := smoothstep(0.0, 0.010, t) * exp(-t * dec)
	return (sin(TAU * freq * t) * 0.72 + sin(TAU * freq * 2.0 * t) * 0.20) * env


func _load_wav(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null


func _build_sfx_bank() -> void:
	# Load studio-warm stereo reverb chimes & celebration effects
	for ni in 7:
		var w := _load_wav("res://assets/dress_up/audio/note_%d.wav" % ni)
		if w != null:
			_sfx["du_note_%d" % ni] = w
	var cw := _load_wav("res://assets/dress_up/audio/clap.wav")
	if cw != null:
		_sfx["du_clap"] = cw
	var sw := _load_wav("res://assets/dress_up/audio/showtime.wav")
	if sw != null:
		_sfx["du_showtime"] = sw

	# Warm fallback / UI micro-chimes
	_sfx["du_sparkle"] = _synth(0.45, func(t: float, _u: float) -> float:
		var s := _note_bell(t, 523.25, 8.5) + _note_bell(t - 0.055, 659.25, 8.5) + _note_bell(t - 0.11, 783.99, 8.0) + _note_bell(t - 0.165, 1046.50, 6.5)
		return s * 0.52)
	_sfx["du_chime"] = _synth(0.36, func(t: float, _u: float) -> float:
		return (_note_bell(t, 880.0, 9.0) + _note_bell(t - 0.06, 1318.5, 7.5)) * 0.50)
	_sfx["du_tap"] = _synth(0.08, func(t: float, _u: float) -> float:
		return sin(TAU * lerpf(680.0, 980.0, minf(1.0, t * 22.0)) * t) * exp(-t * 42.0) * 0.42)
	_sfx["du_jump"] = _synth(0.22, func(t: float, _u: float) -> float:
		return sin(TAU * lerpf(280.0, 660.0, 1.0 - exp(-t * 14.0)) * t) * exp(-t * 11.0) * 0.58)
	_sfx["du_double_jump"] = _synth(0.32, func(t: float, _u: float) -> float:
		return (_note_bell(t, 1046.5, 10.0) + _note_bell(t - 0.05, 1567.98, 9.0)) * 0.52)
	_sfx["du_boing"] = _synth(0.42, func(t: float, _u: float) -> float:
		var f := 210.0 + 340.0 * (1.0 - exp(-t * 10.0)) + sin(TAU * 14.0 * t) * 32.0
		return (sin(TAU * f * t) * 0.55 + _note_bell(t - 0.05, 880.0, 7.0) * 0.35) * exp(-t * 5.2) * 0.65)
	_sfx["du_land"] = _synth(0.09, func(t: float, _u: float) -> float:
		return sin(TAU * lerpf(180.0, 95.0, minf(1.0, t * 18.0)) * t) * exp(-t * 32.0) * 0.40)
	_sfx["du_step"] = _synth(0.055, func(t: float, _u: float) -> float:
		return sin(TAU * 200.0 * t) * exp(-t * 48.0) * 0.28)
	_sfx["du_twirl"] = _synth(0.40, func(t: float, _u: float) -> float:
		return (_note_bell(t, 783.99, 8.0) + _note_bell(t - 0.07, 1174.66, 7.0)) * 0.48)
	_sfx["du_star"] = _synth(0.44, func(t: float, _u: float) -> float:
		return (_note_bell(t, 783.99, 8.0) + _note_bell(t - 0.06, 987.77, 8.0) + _note_bell(t - 0.12, 1318.51, 6.0)) * 0.52)
	_sfx["du_fanfare"] = _synth(0.65, func(t: float, _u: float) -> float:
		return (_note_bell(t, 523.25, 7.0) + _note_bell(t - 0.08, 659.25, 7.0) + _note_bell(t - 0.16, 783.99, 6.5) + _note_bell(t - 0.24, 1046.50, 4.5)) * 0.50)
	_sfx["du_bubble"] = _synth(0.16, func(t: float, _u: float) -> float:
		return sin(TAU * lerpf(360.0, 1180.0, clampf(t * 10.0, 0.0, 1.0)) * t) * exp(-t * 22.0) * 0.55)
	_sfx["du_gift"] = _synth(0.60, func(t: float, _u: float) -> float:
		return (_note_bell(t, 659.25, 8.0) + _note_bell(t - 0.07, 783.99, 8.0) + _note_bell(t - 0.14, 987.77, 7.5) + _note_bell(t - 0.21, 1318.51, 5.2)) * 0.52)
	_sfx["du_rainbow"] = _synth(0.65, func(t: float, _u: float) -> float:
		return (_note_bell(t, 523.25, 9.0) + _note_bell(t - 0.05, 659.25, 9.0) + _note_bell(t - 0.10, 783.99, 8.5) + _note_bell(t - 0.16, 1318.51, 6.0)) * 0.52)
	_sfx["du_giggle"] = _synth(0.28, func(t: float, _u: float) -> float:
		return (_note_bell(t, 1046.50, 11.0) + _note_bell(t - 0.08, 1174.66, 10.0)) * 0.48)
	_sfx["du_transform"] = _sfx.get("du_showtime", _sfx["du_fanfare"])
