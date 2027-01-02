class_name DressUpAudio
extends Node

## Starlight Dress-Up Studio Audio Engine
## Zero-stall 22.05 kHz stereo sample-exact looping WAVs, dedicated Music/SFX buses
## with Master soft limiter, Showtime ducking, pitch-accurate tonal SFX, & pause lifecycle.

const LOBBY_BGM_PATH := "res://assets/dress_up/audio/bgm_lobby.wav"
const SONG_PATHS := [
	"res://assets/dress_up/audio/song_starlight.wav",
	"res://assets/dress_up/audio/song_candy_party.wav",
	"res://assets/dress_up/audio/song_moonlight_waltz.wav",
]
const SONG_NAMES := ["闪耀星梦曲", "彩虹草莓派对", "月光仙子舞曲"]
const SONG_BPMS := [118.0, 124.0, 108.0]
const SONG_BEATS_PER_BAR := [4, 4, 3]
const SONG_LOOP_BEATS := [64, 64, 48]
const SONG_GAIN_DBS := [-7.5, -7.8, -7.2]
const SFX_DIR := "res://assets/dress_up/audio/"

const TONAL_CLIPS := {
	"du_note_0": true, "du_note_1": true, "du_note_2": true, "du_note_3": true,
	"du_note_4": true, "du_note_5": true, "du_note_6": true, "du_star": true,
	"du_fanfare": true, "du_transform": true, "du_showtime": true, "du_rainbow": true,
}

var muted := false
var app_paused := false
var bgm_enabled := true
var dance_bgm := false
var dance_track_idx := 0
var _duck_t := 0.0
var _sfx: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _voice_i := 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_lullaby: AudioStream = null
var _bgm_tracks: Array[AudioStream] = [null, null, null]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20270102
	_ensure_buses()
	_build_sfx_bank()
	for _i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		p.volume_db = -6.0
		add_child(p)
		_voices.append(p)
	_bgm_lullaby = _load_loop_wav(LOBBY_BGM_PATH)
	_bgm_tracks[0] = _load_loop_wav(SONG_PATHS[0])
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	_bgm_player.volume_db = -10.5
	add_child(_bgm_player)
	if _bgm_lullaby != null:
		_bgm_player.stream = _bgm_lullaby
		if bgm_enabled and not muted and DisplayServer.get_name() != "headless":
			_bgm_player.play()


func _process(dt: float) -> void:
	if _duck_t > 0.0:
		_duck_t = maxf(0.0, _duck_t - dt)
		_update_bgm_volume()


func _ensure_buses() -> void:
	for bname in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bname) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")
	var m_idx := AudioServer.get_bus_index("Master")
	if m_idx >= 0 and AudioServer.get_bus_effect_count(m_idx) == 0:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.threshold_db = -3.0
		AudioServer.add_bus_effect(m_idx, lim)


func _load_loop_wav(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
	return st


func _load_wav(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func _exit_tree() -> void:
	stop_all()
	_bgm_lullaby = null
	_bgm_tracks = [null, null, null]
	_sfx.clear()
	_voices.clear()


func set_app_paused(paused: bool) -> void:
	app_paused = paused
	var m_idx := AudioServer.get_bus_index("Master")
	if m_idx >= 0:
		AudioServer.set_bus_mute(m_idx, paused or muted)
	if is_instance_valid(_bgm_player) and (_bgm_player.playing or not paused):
		_bgm_player.stream_paused = paused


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
	var m_idx := AudioServer.get_bus_index("Master")
	if m_idx >= 0:
		AudioServer.set_bus_mute(m_idx, muted)
	if muted:
		stop_all()
	elif bgm_enabled and is_instance_valid(_bgm_player):
		_bgm_player.stream = _current_dance_stream() if dance_bgm else _bgm_lullaby
		_update_bgm_volume()
		if DisplayServer.get_name() != "headless" and _bgm_player.stream != null:
			_bgm_player.play()
	return muted


func _current_dance_stream() -> AudioStream:
	var idx := clampi(dance_track_idx, 0, SONG_PATHS.size() - 1)
	if _bgm_tracks[idx] == null:
		_bgm_tracks[idx] = _load_loop_wav(SONG_PATHS[idx])
	return _bgm_tracks[idx] if _bgm_tracks[idx] != null else _bgm_lullaby


func current_song_name() -> String:
	return String(SONG_NAMES[clampi(dance_track_idx, 0, SONG_NAMES.size() - 1)])


func current_song_bpm() -> float:
	return float(SONG_BPMS[clampi(dance_track_idx, 0, SONG_BPMS.size() - 1)])


func current_beats_per_bar() -> int:
	return int(SONG_BEATS_PER_BAR[clampi(dance_track_idx, 0, SONG_BEATS_PER_BAR.size() - 1)])


func current_loop_duration_sec() -> float:
	var beats := float(SONG_LOOP_BEATS[clampi(dance_track_idx, 0, SONG_LOOP_BEATS.size() - 1)])
	return beats * (60.0 / maxf(80.0, current_song_bpm()))


func get_bgm_playback_sec() -> float:
	if not is_instance_valid(_bgm_player) or not _bgm_player.playing:
		return -1.0
	return maxf(0.0, _bgm_player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())


func cycle_dance_track() -> int:
	dance_track_idx = (dance_track_idx + 1) % SONG_PATHS.size()
	if dance_bgm:
		set_bgm_mode(true)
	return dance_track_idx


func _update_bgm_volume() -> void:
	if not is_instance_valid(_bgm_player):
		return
	var base_db := float(SONG_GAIN_DBS[clampi(dance_track_idx, 0, SONG_GAIN_DBS.size() - 1)]) if dance_bgm else -10.5
	var duck_db := -3.0 * clampf(_duck_t / 0.85, 0.0, 1.0)
	_bgm_player.volume_db = base_db + duck_db


func set_bgm_mode(dance_mode: bool) -> void:
	dance_bgm = dance_mode
	if not is_instance_valid(_bgm_player) or not bgm_enabled:
		return
	if muted:
		muted = false
		var m_idx := AudioServer.get_bus_index("Master")
		if m_idx >= 0:
			AudioServer.set_bus_mute(m_idx, false)
	var target: AudioStream = _current_dance_stream() if dance_bgm else _bgm_lullaby
	_update_bgm_volume()
	if _bgm_player.stream != target or not _bgm_player.playing:
		_bgm_player.stream = target
		if DisplayServer.get_name() != "headless" and target != null:
			_bgm_player.play()


func play(clip_id: String, gain_db := -6.0, pitch := 1.0) -> void:
	if muted or not _sfx.has(clip_id) or _voices.is_empty():
		return
	if clip_id in ["du_showtime", "du_fanfare", "du_transform"]:
		_duck_t = 0.85
		_update_bgm_volume()
	var p := _voices[_voice_i]
	_voice_i = (_voice_i + 1) % _voices.size()
	p.stream = _sfx[clip_id]
	p.volume_db = gain_db
	var allow_jit := not TONAL_CLIPS.has(clip_id) and is_equal_approx(pitch, 1.0)
	p.pitch_scale = pitch * (_rng.randf_range(0.985, 1.015) if allow_jit else 1.0)
	if DisplayServer.get_name() != "headless":
		p.play()


func has_clip(clip_id: String) -> bool:
	return _sfx.has(clip_id)


func _build_sfx_bank() -> void:
	for ni in 7:
		var nw := _load_wav(SFX_DIR + "note_%d.wav" % ni)
		if nw != null:
			_sfx["du_note_%d" % ni] = nw
	for pair in [
		["du_clap", "clap.wav"],
		["du_showtime", "showtime.wav"],
		["du_tap", "tap.wav"],
		["du_chime", "chime.wav"],
		["du_sparkle", "sparkle.wav"],
		["du_transform", "transform.wav"],
		["du_fanfare", "fanfare.wav"],
		["du_jump", "jump.wav"],
		["du_boing", "boing.wav"],
		["du_bubble", "bubble.wav"],
		["du_star", "star.wav"],
		["du_gift", "gift.wav"],
		["du_rainbow", "rainbow.wav"],
		["du_step", "step.wav"],
		["du_giggle", "giggle.wav"],
		["du_pet_bunny", "pet_bunny.wav"],
		["du_pet_kitty", "pet_kitty.wav"],
	]:
		var st := _load_wav(SFX_DIR + String(pair[1]))
		if st != null:
			_sfx[String(pair[0])] = st
