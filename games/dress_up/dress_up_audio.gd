class_name DressUpAudio
extends Node

## Starlight Dress-Up Cute Audio Engine
## Reuses Layer 2 PlatformSfxSynthesizer.make_pcm_wav to synthesize sparkling music-box BGM
## and cute pastel interaction chimes (dress swap, hair accessory bell, jump boing, star pickup).

const SR := 16000
const SONG_NAMES := ["星梦糖果屋", "草莓霓虹派对", "月光八音盒"]
const SONG_BPMS := [120.0, 128.0, 108.0]

var muted := false
var bgm_enabled := true
var dance_bgm := false
var dance_track_idx := 0
var _sfx: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _voice_i := 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_lullaby: AudioStreamWAV = null
var _bgm_tracks: Array[AudioStreamWAV] = [null, null, null]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20270102
	_build_sfx_bank()
	for _i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_voices.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -18.0
	add_child(_bgm_player)
	if DisplayServer.get_name() != "headless":
		call_deferred("_init_lullaby_bgm")
	else:
		_init_lullaby_bgm()


func _init_lullaby_bgm() -> void:
	if _bgm_lullaby == null:
		_bgm_lullaby = _build_music_box_bgm()
	if is_instance_valid(_bgm_player) and not dance_bgm:
		_bgm_player.stream = _bgm_lullaby
		if bgm_enabled and not muted and DisplayServer.get_name() != "headless":
			_bgm_player.play()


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
		if DisplayServer.get_name() != "headless":
			_bgm_player.play()
	return muted


func _current_dance_stream() -> AudioStreamWAV:
	var idx := clampi(dance_track_idx, 0, 2)
	if _bgm_tracks[idx] == null:
		if idx == 0: _bgm_tracks[0] = _build_idol_dance_bgm()
		elif idx == 1: _bgm_tracks[1] = _build_eurodance_bgm()
		else: _bgm_tracks[2] = _build_waltz_pop_bgm()
	return _bgm_tracks[idx]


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
	_bgm_player.volume_db = -12.5 if dance_mode else -18.0
	if _bgm_player.stream != target_s:
		_bgm_player.stream = target_s
	if bgm_enabled and not muted and DisplayServer.get_name() != "headless":
		_bgm_player.play(0.0 if dance_mode else 0.0)


func play(clip_id: String, gain_db := -6.0, pitch := 1.0) -> void:
	if muted or not _sfx.has(clip_id) or _voices.is_empty() or DisplayServer.get_name() == "headless":
		return
	var p := _voices[_voice_i]
	_voice_i = (_voice_i + 1) % _voices.size()
	p.stream = _sfx[clip_id]
	p.volume_db = gain_db
	p.pitch_scale = pitch * _rng.randf_range(0.97, 1.03)
	p.play()


func has_clip(clip_id: String) -> bool:
	return _sfx.has(clip_id)


func _synth(dur: float, fn: Callable) -> AudioStreamWAV:
	var n := maxi(64, roundi(dur * float(SR)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		buf[i] = clampf(float(fn.call(t, float(i) / float(n))), -0.92, 0.92)
	return PlatformSfxSynthesizer.make_pcm_wav(buf, SR)


func _note_bell(t: float, freq: float, dec := 9.0) -> float:
	if t < 0.0:
		return 0.0
	var env := smoothstep(0.0, 0.008, t) * exp(-t * dec)
	return (sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 2.0 * t) * 0.25 + sin(TAU * freq * 3.0 * t) * 0.08) * env


func _build_sfx_bank() -> void:
	# Cute ascending major sparkle arpeggio for outfit changes
	_sfx["du_sparkle"] = _synth(0.55, func(t: float, _u: float) -> float:
		var s := _note_bell(t, 523.25, 8.5)
		s += _note_bell(t - 0.055, 659.25, 8.5)
		s += _note_bell(t - 0.11, 783.99, 8.0)
		s += _note_bell(t - 0.165, 1046.50, 6.5)
		return s * 0.55)

	# Sweet twin fairy chime for hair accessory swap
	_sfx["du_chime"] = _synth(0.42, func(t: float, _u: float) -> float:
		return (_note_bell(t, 880.0, 9.0) + _note_bell(t - 0.06, 1318.5, 7.5)) * 0.55)

	# Cute soft click for palette / UI taps
	_sfx["du_tap"] = _synth(0.09, func(t: float, _u: float) -> float:
		var f := lerpf(740.0, 1180.0, minf(1.0, t * 24.0))
		return sin(TAU * f * t) * exp(-t * 42.0) * 0.45)

	# Bouncy cute jump sound
	_sfx["du_jump"] = _synth(0.24, func(t: float, _u: float) -> float:
		var f := lerpf(280.0, 690.0, 1.0 - exp(-t * 14.0))
		return (sin(TAU * f * t) * 0.55 + sin(TAU * f * 2.0 * t) * 0.18) * exp(-t * 11.0) * 0.65)

	# Fairy double jump sparkle pop
	_sfx["du_double_jump"] = _synth(0.36, func(t: float, _u: float) -> float:
		var f := lerpf(520.0, 1140.0, 1.0 - exp(-t * 16.0))
		return (sin(TAU * f * t) * 0.45 + _note_bell(t - 0.04, 1567.98, 9.0) * 0.55) * 0.62)

	# Giant flower trampoline boing
	_sfx["du_boing"] = _synth(0.48, func(t: float, _u: float) -> float:
		var f := 210.0 + 360.0 * (1.0 - exp(-t * 10.0)) + sin(TAU * 16.0 * t) * 42.0
		return (sin(TAU * f * t) * 0.60 + _note_bell(t - 0.05, 880.0, 7.0) * 0.35) * exp(-t * 5.2) * 0.70)

	# Soft petal landing pat
	_sfx["du_land"] = _synth(0.11, func(t: float, _u: float) -> float:
		return sin(TAU * lerpf(190.0, 95.0, minf(1.0, t * 18.0)) * t) * exp(-t * 32.0) * 0.45)

	# Soft grass footstep tap
	_sfx["du_step"] = _synth(0.065, func(t: float, _u: float) -> float:
		return (sin(TAU * 220.0 * t) * 0.35 + _rng.randf_range(-0.25, 0.25)) * exp(-t * 48.0) * 0.36)

	# Twirl petal whoosh + bell
	_sfx["du_twirl"] = _synth(0.45, func(t: float, _u: float) -> float:
		var sw := sin(TAU * lerpf(420.0, 980.0, sin(minf(1.0, t * 2.5) * PI * 0.5)) * t) * exp(-t * 7.5) * 0.32
		return sw + (_note_bell(t, 783.99, 8.0) + _note_bell(t - 0.08, 1174.66, 7.0)) * 0.42)

	# Star pickup chime
	_sfx["du_star"] = _synth(0.50, func(t: float, _u: float) -> float:
		return (_note_bell(t, 783.99, 8.0) + _note_bell(t - 0.065, 987.77, 8.0) + _note_bell(t - 0.13, 1318.51, 6.0)) * 0.56)

	# Mode transition confetti fanfare
	_sfx["du_fanfare"] = _synth(0.75, func(t: float, _u: float) -> float:
		var s := _note_bell(t, 523.25, 7.0)
		s += _note_bell(t - 0.09, 659.25, 7.0)
		s += _note_bell(t - 0.18, 783.99, 6.5)
		s += _note_bell(t - 0.27, 1046.50, 4.5)
		return s * 0.52)

	# 7 Rainbow stepping piano tiles + O2Jam harmonic bell key-sounds (C5-B5)
	var scale_f := [523.25, 587.33, 659.25, 698.46, 783.99, 880.00, 987.77]
	for ni in scale_f.size():
		var freq: float = float(scale_f[ni])
		_sfx["du_note_%d" % ni] = _synth(0.42, func(t: float, _u: float) -> float:
			return (_note_bell(t, freq, 7.6) * 0.62 + _note_bell(t, freq * 2.0, 12.5) * 0.24) * 0.85)

	# Audition rhythm tambourine hand-clap & SHOWTIME celebration sparkle!
	_sfx["du_clap"] = _synth(0.14, func(t: float, _u: float) -> float:
		var env := exp(-t * 28.0) * smoothstep(0.0, 0.004, t)
		var tap := _rng.randf_range(-0.35, 0.35) + sin(TAU * 1450.0 * t) * 0.25
		return (tap * env + _note_bell(t, 1567.98, 16.0) * 0.25) * 0.55)

	_sfx["du_showtime"] = _synth(0.95, func(t: float, _u: float) -> float:
		var arp := _note_bell(t, 523.25, 7.0) + _note_bell(t - 0.06, 659.25, 7.0) + _note_bell(t - 0.12, 783.99, 6.5)
		arp += _note_bell(t - 0.18, 1046.50, 5.5) + _note_bell(t - 0.25, 1318.51, 4.5) + _note_bell(t - 0.32, 1567.98, 3.8)
		var shimmer := _note_bell(t - 0.38, 2093.0, 6.0) * 0.45
		return (arp * 0.48 + shimmer) * 0.72)

	# Watery soap bubble pop
	_sfx["du_bubble"] = _synth(0.18, func(t: float, _u: float) -> float:
		var f := lerpf(360.0, 1280.0, clampf(t * 10.0, 0.0, 1.0))
		return sin(TAU * f * t) * exp(-t * 22.0) * 0.62)

	# Joyful mystery gift unbox chime
	_sfx["du_gift"] = _synth(0.68, func(t: float, _u: float) -> float:
		var s := _note_bell(t, 659.25, 8.0) + _note_bell(t - 0.07, 783.99, 8.0)
		s += _note_bell(t - 0.14, 987.77, 7.5) + _note_bell(t - 0.21, 1318.51, 5.2)
		return s * 0.55)

	# Shimmering sky rainbow hoop glissando
	_sfx["du_rainbow"] = _synth(0.72, func(t: float, _u: float) -> float:
		var s := _note_bell(t, 523.25, 9.0) + _note_bell(t - 0.05, 659.25, 9.0) + _note_bell(t - 0.10, 783.99, 8.5)
		s += _note_bell(t - 0.15, 1046.50, 7.5) + _note_bell(t - 0.21, 1567.98, 5.5)
		return s * 0.55)

	# Cute playful doll giggle chime when petting / tapping character
	_sfx["du_giggle"] = _synth(0.32, func(t: float, _u: float) -> float:
		return (_note_bell(t, 1046.50, 11.0) + _note_bell(t - 0.09, 1174.66, 10.0)) * 0.52)

	# Magical transformation sparkle sweep
	_sfx["du_transform"] = _synth(0.85, func(t: float, _u: float) -> float:
		var s := _note_bell(t, 523.25, 7.5) + _note_bell(t - 0.08, 659.25, 7.5) + _note_bell(t - 0.16, 783.99, 7.5)
		s += _note_bell(t - 0.24, 987.77, 7.0) + _note_bell(t - 0.32, 1318.51, 5.0)
		return s * 0.58)


func _build_music_box_bgm() -> AudioStreamWAV:
	# 4-second gentle pastel C-major music-box lullaby loop (fast startup!)
	var dur := 4.0
	var n := roundi(dur * float(SR))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var melody := [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.00, 523.25]
	var bass := [261.63, 196.00, 220.00, 196.00]
	for i in n:
		var t := float(i) / float(SR)
		var step_i := int(floorf(t / 0.5)) % melody.size()
		var lt := fmod(t, 0.5)
		var val := _note_bell(lt, float(melody[step_i]), 5.8) * 0.28
		var b_i := int(floorf(t / 1.0)) % bass.size()
		var bt := fmod(t, 1.0)
		val += sin(TAU * float(bass[b_i]) * bt) * smoothstep(0.0, 0.03, bt) * exp(-bt * 2.8) * 0.14
		buf[i] = clampf(val, -0.75, 0.75)
	var wav := PlatformSfxSynthesizer.make_pcm_wav(buf, SR)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n - 1
	return wav


func _build_idol_dance_bgm() -> AudioStreamWAV:
	# 8-second upbeat 120 BPM Kawaii Idol Pop dance track with rhythm beat + sparkling synth melody!
	var dur := 8.0
	var n := roundi(dur * float(SR))
	var buf := PackedFloat32Array()
	buf.resize(n)
	# 32 quarter-second sixteenth/eighth idol melody notes (2 notes per 0.5s beat)
	var melody := [
		523.25, 659.25, 783.99, 1046.50, 880.00, 783.99, 659.25, 783.99,
		698.46, 880.00, 1046.50, 880.00, 783.99, 659.25, 587.33, 659.25,
		523.25, 783.99, 1046.50, 1174.66, 1046.50, 880.00, 783.99, 659.25,
		587.33, 698.46, 880.00, 987.77, 1046.50, 783.99, 659.25, 523.25,
	]
	var bass := [130.81, 130.81, 174.61, 196.00, 130.81, 164.81, 174.61, 196.00]
	for i in n:
		var t := float(i) / float(SR)
		var beat_t := fmod(t, 0.5)
		var step_i := int(floorf(t / 0.25)) % melody.size()
		var nt := fmod(t, 0.25)
		# Crisp marimba/bell idol pop lead
		var val := _note_bell(nt, float(melody[step_i]), 7.4) * 0.28
		# Soft bouncy kick on every beat (0.5s) + light tambourine shimmer on offbeats
		var kick := sin(TAU * lerpf(155.0, 52.0, minf(1.0, beat_t * 14.0)) * beat_t) * exp(-beat_t * 18.0) * 0.26
		var off_t := fmod(t + 0.25, 0.5)
		var hat := _rng.randf_range(-0.1, 0.1) * exp(-off_t * 44.0) * 0.55
		var b_i := int(floorf(t / 1.0)) % bass.size()
		var b_sub := sin(TAU * float(bass[b_i]) * t) * smoothstep(0.0, 0.02, beat_t) * exp(-beat_t * 3.5) * 0.16
		buf[i] = clampf(val + kick + hat + b_sub, -0.80, 0.80)
	var wav := PlatformSfxSynthesizer.make_pcm_wav(buf, SR)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n - 1
	return wav


func _build_eurodance_bgm() -> AudioStreamWAV:
	# Track 1: 128 BPM Audition x O2Jam high-energy Eurodance pop (16 beats = 7.5s)
	var beat_s := 60.0 / 128.0
	var dur := beat_s * 16.0
	var n := roundi(dur * float(SR))
	var buf := PackedFloat32Array()
	buf.resize(n)
	# 32 catchy Eurodance eighth-beat hook notes (Am - F - C - G uplifting progression)
	var melody := [
		880.00, 1046.50, 1174.66, 1318.51, 1174.66, 1046.50, 880.00, 783.99,
		698.46, 880.00, 1046.50, 1174.66, 1046.50, 880.00, 698.46, 880.00,
		1046.50, 1318.51, 1567.98, 1318.51, 1174.66, 1046.50, 987.77, 1046.50,
		783.99, 987.77, 1174.66, 1318.51, 1567.98, 1318.51, 1174.66, 987.77,
	]
	var bass := [110.00, 87.31, 130.81, 98.00]
	var step_s := beat_s * 0.5
	for i in n:
		var t := float(i) / float(SR)
		var bt := fmod(t, beat_s)
		var st := fmod(t, step_s)
		var step_i := int(floorf(t / step_s)) % melody.size()
		var mf := float(melody[step_i])
		var lead := (_note_bell(st, mf, 6.2) * 0.65 + _note_bell(st, mf * 0.5, 5.2) * 0.25) * 0.30
		# Pumping offbeat Eurodance octave bass + four-on-the-floor kick & beat-2/4 sparkle clap
		var bar_i := int(floorf(t / (beat_s * 4.0))) % bass.size()
		var bf := float(bass[bar_i])
		var off_t := fmod(t + step_s, beat_s)
		var b_pump := sin(TAU * (bf if st < step_s * 0.5 else bf * 2.0) * t) * smoothstep(0.0, 0.015, st) * exp(-st * 6.5) * 0.22
		var kick := sin(TAU * lerpf(165.0, 50.0, minf(1.0, bt * 15.0)) * bt) * exp(-bt * 18.0) * 0.28
		var beat_n := int(floorf(t / beat_s)) % 4
		var clap := (_rng.randf_range(-0.18, 0.18) * exp(-bt * 24.0) * 0.70) if (beat_n == 1 or beat_n == 3) else 0.0
		var hihat := _rng.randf_range(-0.07, 0.07) * exp(-off_t * 42.0) * 0.50
		buf[i] = clampf(lead + b_pump + kick + clap + hihat, -0.82, 0.82)
	var wav := PlatformSfxSynthesizer.make_pcm_wav(buf, SR)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n - 1
	return wav


func _build_waltz_pop_bgm() -> AudioStreamWAV:
	# Track 2: 108 BPM Dreamy Music-Box Pop & Harp Arpeggio (16 beats = 8.8889s)
	var beat_s := 60.0 / 108.0
	var dur := beat_s * 16.0
	var n := roundi(dur * float(SR))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var melody := [
		783.99, 987.77, 1174.66, 1567.98, 1318.51, 1174.66, 987.77, 880.00,
		659.25, 783.99, 987.77, 1318.51, 1174.66, 987.77, 783.99, 659.25,
		698.46, 880.00, 1046.50, 1396.91, 1318.51, 1046.50, 880.00, 783.99,
		587.33, 783.99, 987.77, 1174.66, 1318.51, 1174.66, 987.77, 783.99,
	]
	var bass := [196.00, 164.81, 174.61, 146.83]
	var step_s := beat_s * 0.5
	for i in n:
		var t := float(i) / float(SR)
		var bt := fmod(t, beat_s)
		var st := fmod(t, step_s)
		var step_i := int(floorf(t / step_s)) % melody.size()
		var mf := float(melody[step_i])
		var bell := (_note_bell(st, mf, 4.8) * 0.72 + _note_bell(st, mf * 2.0, 9.0) * 0.20) * 0.28
		var bar_i := int(floorf(t / (beat_s * 4.0))) % bass.size()
		var bf := float(bass[bar_i])
		var pad := sin(TAU * bf * t) * 0.12 + sin(TAU * (bf * 1.5) * t) * 0.06
		var kick := sin(TAU * lerpf(130.0, 52.0, minf(1.0, bt * 12.0)) * bt) * exp(-bt * 16.0) * 0.20
		var beat_n := int(floorf(t / beat_s)) % 4
		var snap := (_note_bell(bt, 1760.0, 26.0) * 0.22 + _rng.randf_range(-0.08, 0.08) * exp(-bt * 35.0)) if (beat_n == 1 or beat_n == 3) else 0.0
		buf[i] = clampf(bell + pad * exp(-bt * 1.4) + kick + snap, -0.80, 0.80)
	var wav := PlatformSfxSynthesizer.make_pcm_wav(buf, SR)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n - 1
	return wav
