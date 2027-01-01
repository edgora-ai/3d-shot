extends Node

const RATE = 44100
const TRACK_BGM = {
	"explore": preload("res://audio/bgm_explore.mp3"),
	"combat": preload("res://audio/bgm_combat.mp3"),
	"underwater": preload("res://audio/bgm_underwater.mp3"),
}
const TRACK_AMB = {
	"coast": preload("res://audio/amb_coast.mp3"),
	"storm": preload("res://audio/amb_storm.mp3"),
	"underwater": preload("res://audio/amb_underwater.mp3"),
}
const TRACK_RADIO = {
	0: preload("res://audio/radio_lofi.mp3"),
	1: preload("res://audio/radio_synth.mp3"),
	2: preload("res://audio/radio_coast.mp3"),
}
const SFX_CLIPS = {
	"blade": preload("res://audio/sfx/blade.wav"),
	"bow": preload("res://audio/sfx/bow.wav"),
	"fist": preload("res://audio/sfx/fist.wav"),
	"rapid": preload("res://audio/sfx/rapid.wav"),
	"flare": preload("res://audio/sfx/flare.wav"),
	"lance": preload("res://audio/sfx/lance.wav"),
	"orbit": preload("res://audio/sfx/orbit.wav"),
	"bell": preload("res://audio/sfx/bell.wav"),
	"hit": preload("res://audio/sfx/hit.wav"),
	"break": preload("res://audio/sfx/break.wav"),
	"dash": preload("res://audio/sfx/dash.wav"),
	"leap": preload("res://audio/sfx/leap.wav"),
	"step": preload("res://audio/sfx/step.wav"),
	"orb": preload("res://audio/sfx/orb.wav"),
	"gong": preload("res://audio/sfx/gong.wav"),
	"buzz": preload("res://audio/sfx/buzz.wav"),
	"click": preload("res://audio/sfx/click.wav"),
	"harp": preload("res://audio/sfx/harp.wav"),
	"wind": preload("res://audio/sfx/wind.wav"),
	"motor": preload("res://audio/sfx/motor.wav"),
	"thunder": preload("res://audio/sfx/thunder.wav"),
	"evade": preload("res://audio/sfx/evade.wav"),
	"poise": preload("res://audio/sfx/poise.wav"),
	"nearmiss": preload("res://audio/sfx/nearmiss.wav"),
	"drift": preload("res://audio/sfx/drift.wav"),
	"backfire": preload("res://audio/sfx/backfire.wav"),
	"upgrade": preload("res://audio/sfx/upgrade.wav"),
	"casing": preload("res://audio/sfx/casing.wav"),
	"bird_scatter": preload("res://audio/sfx/bird_scatter.wav"),
	"splash": preload("res://audio/sfx/splash.wav"),
	"horn": preload("res://audio/sfx/horn.wav"),
	"chatter": preload("res://audio/sfx/chatter.wav"),
	"blast": preload("res://audio/sfx/thunder.wav"),
	# Synthesized procedural tactical audio clips (populated in _build_tactical_sfx)
	"cs_ak": null,
	"cs_m4": null,
	"cs_usp_sup": null,
	"cs_deagle": null,
	"cs_mp9": null,
	"cs_awp": null,
	"cs_awp_bolt": null,
	"cs_dink_helmet": null,
	"cs_hs_flesh": null,
	"cs_kevlar_hit": null,
	"cs_mag_out": null,
	"cs_mag_in": null,
	"cs_bolt_rack": null,
	"cs_c4_beep": null,
	"cs_flash_ring": null,
	"cs_molotov_burst": null,
	"cs_defuse_snip": null,
	"cs_smoke_hiss": null,
	"cs_molo_burn": null,
	"cs_c4_10s": null,
	"cs_round_win": null,
	"cs_round_loss": null,
	"cs_halftime": null,
	"cs_victory": null,
	"cs_defeat": null,
	"cs_burst_toggle": null,
	"cs_inspect_foley": null,
	"br_shield_crack": null,
	"br_kill_confirm": null,
}
const SFX_BUS_NAME = "SkywakeSFX"
const GUNFIRE_HUMANIZE_IDS = ["cs_ak", "cs_m4", "cs_usp_sup", "cs_deagle", "cs_mp9", "cs_awp", "rapid", "flare", "lance"]
const PRIORITY_SFX = ["gong", "poise", "evade", "break", "blast", "upgrade", "thunder", "cs_dink_helmet", "cs_hs_flesh", "cs_awp", "cs_molotov_burst", "cs_defuse_snip", "cs_c4_10s", "cs_round_win", "cs_round_loss", "cs_halftime", "cs_victory", "cs_defeat", "br_shield_crack", "br_kill_confirm", "cs_c4_beep"]
var sounds := {}
var motor := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var drift_loop := AudioStreamPlayer.new()
var bgm_players := {}
var amb_players := {}
var radio_players := {}
var voices: Array[AudioStreamPlayer] = []
var voices_3d: Array[AudioStreamPlayer3D] = []
var current := 0
var current_3d := 0
var muted := false
var bgm_volume := 1.0
var sfx_volume := 1.0
var last_gear := 1
var hb_timer := 0.0
var coast_gull_cd := 12.0
var rng := RandomNumberGenerator.new()
var _sfx_bus_idx := -1
var _reverb: AudioEffectReverb
var _lowpass: AudioEffectLowPassFilter
var _cs_acoustic := false
var _ac_room := 0.22
var _ac_wet := 0.04
var _ac_damp := 0.68
var _ac_lp_hz := 18000.0
var _lp_enabled := false

func _setup_sfx_bus() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var idx := AudioServer.get_bus_index(SFX_BUS_NAME)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, SFX_BUS_NAME)
		AudioServer.set_bus_send(idx, "Master")
	_sfx_bus_idx = idx
	if AudioServer.get_bus_effect_count(idx) < 2:
		while AudioServer.get_bus_effect_count(idx) > 0:
			AudioServer.remove_bus_effect(idx, 0)
		var rev := AudioEffectReverb.new()
		rev.predelay_msec = 24.0; rev.room_size = _ac_room; rev.damping = _ac_damp; rev.wet = _ac_wet; rev.dry = 1.0; rev.hipass = 0.18
		AudioServer.add_bus_effect(idx, rev, 0)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = _ac_lp_hz; lp.resonance = 0.55
		AudioServer.add_bus_effect(idx, lp, 1)
		AudioServer.set_bus_effect_enabled(idx, 1, false)
	_reverb = AudioServer.get_bus_effect(idx, 0) as AudioEffectReverb
	_lowpass = AudioServer.get_bus_effect(idx, 1) as AudioEffectLowPassFilter

func set_cs_acoustics(enabled: bool) -> void:
	_cs_acoustic = enabled
	_ac_room = 0.44 if enabled else 0.22
	_ac_wet = 0.13 if enabled else 0.04
	_ac_damp = 0.52 if enabled else 0.68
	_ac_lp_hz = 18000.0
	if _reverb != null:
		_reverb.room_size = _ac_room; _reverb.wet = _ac_wet; _reverb.damping = _ac_damp
	if _sfx_bus_idx >= 0 and _lowpass != null:
		_lowpass.cutoff_hz = _ac_lp_hz
		if _lp_enabled:
			_lp_enabled = false
			AudioServer.set_bus_effect_enabled(_sfx_bus_idx, 1, false)

func _update_acoustics(dt: float, in_interior: bool, underwater: bool, in_city: bool) -> void:
	if _reverb == null or _lowpass == null or _sfx_bus_idx < 0:
		return
	var t_room := 0.20; var t_wet := 0.03; var t_damp := 0.72; var t_lp := 18000.0
	if underwater:
		t_room = 0.58; t_wet = 0.26; t_damp = 0.84; t_lp = 720.0
	elif in_interior:
		t_room = 0.36; t_wet = 0.17; t_damp = 0.58; t_lp = 12800.0
	elif _cs_acoustic:
		t_room = 0.44; t_wet = 0.13; t_damp = 0.52; t_lp = 18000.0
	elif in_city:
		t_room = 0.48; t_wet = 0.11; t_damp = 0.48; t_lp = 18000.0
	var k := 1.0 - exp(-dt * 5.2)
	_ac_room = lerpf(_ac_room, t_room, k)
	_ac_wet = lerpf(_ac_wet, t_wet, k)
	_ac_damp = lerpf(_ac_damp, t_damp, k)
	_ac_lp_hz = lerpf(_ac_lp_hz, t_lp, k)
	_reverb.room_size = _ac_room
	_reverb.wet = _ac_wet
	_reverb.damping = _ac_damp
	var want_lp := _ac_lp_hz < 15500.0
	if want_lp:
		_lowpass.cutoff_hz = clampf(_ac_lp_hz, 420.0, 18000.0)
	if want_lp != _lp_enabled:
		_lp_enabled = want_lp
		AudioServer.set_bus_effect_enabled(_sfx_bus_idx, 1, want_lp)

func _ready():
	rng.randomize()
	_setup_sfx_bus()
	for key in SFX_CLIPS:
		if SFX_CLIPS[key] == null:
			continue
		var clip: AudioStreamWAV = SFX_CLIPS[key].duplicate()
		if key in ["wind", "motor", "drift"]:
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_begin = 0
			var frame_bytes := 4 if clip.stereo else 2
			clip.loop_end = maxi(1, clip.data.size() / frame_bytes - 4)
		sounds[key] = clip
	_build_tactical_sfx()
	for i in 26:
		var voice := AudioStreamPlayer.new()
		if _sfx_bus_idx >= 0: voice.bus = SFX_BUS_NAME
		add_child(voice)
		voices.append(voice)
	for i in 24:
		var v3 := AudioStreamPlayer3D.new()
		if _sfx_bus_idx >= 0: v3.bus = SFX_BUS_NAME
		v3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		v3.unit_size = 7.5
		v3.max_distance = 145.0
		v3.max_db = -1.5
		add_child(v3)
		voices_3d.append(v3)
	for loop_item in [[wind, "wind"], [motor, "motor"], [drift_loop, "drift"]]:
		var player: AudioStreamPlayer = loop_item[0]
		add_child(player)
		player.stream = sounds[loop_item[1]]
		player.volume_db = -75.
	for key in TRACK_BGM:
		var stream: AudioStreamMP3 = TRACK_BGM[key].duplicate()
		stream.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = -60.
		add_child(p)
		bgm_players[key] = p
	for key in TRACK_AMB:
		var stream: AudioStreamMP3 = TRACK_AMB[key].duplicate()
		stream.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = -60.
		add_child(p)
		amb_players[key] = p
	for key in TRACK_RADIO:
		var stream: AudioStreamMP3 = TRACK_RADIO[key].duplicate()
		stream.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = -60.
		add_child(p)
		radio_players[key] = p
	muted = DisplayServer.get_name()=="headless"

func _exit_tree():
	silence()

func _vol_db(linear: float) -> float:
	return -60.0 if linear <= 0.01 else linear_to_db(clampf(linear, 0.02, 1.25))

func _pick_voice(priority: bool) -> AudioStreamPlayer:
	for k in voices.size():
		var idx := (current + k) % voices.size()
		if not voices[idx].playing:
			current = (idx + 1) % voices.size()
			return voices[idx]
	if not priority:
		for k in voices.size():
			var idx := (current + k) % voices.size()
			if not voices[idx].get_meta("prio", false):
				current = (idx + 1) % voices.size()
				return voices[idx]
	var fallback := voices[current]
	current = (current + 1) % voices.size()
	return fallback

func play(id: String, gain := -12., pitch := 1.):
	if muted or sfx_volume <= 0.01 or not sounds.has(id): return
	var is_prio := id in PRIORITY_SFX
	var voice := _pick_voice(is_prio)
	voice.set_meta("prio", is_prio)
	voice.stream = sounds[id]
	var p_use := pitch * rng.randf_range(0.972, 1.028) if (absf(pitch - 1.0) < 0.001 and id in GUNFIRE_HUMANIZE_IDS) else pitch
	voice.pitch_scale = p_use
	voice.volume_db = gain + _vol_db(sfx_volume)
	voice.play()

func play_3d(id: String, at: Vector3, gain := -6., pitch := 1., max_dist := 145.):
	if muted or sfx_volume <= 0.01 or not sounds.has(id) or voices_3d.is_empty(): return
	var is_prio := id in PRIORITY_SFX
	var v3: AudioStreamPlayer3D = null
	for k in voices_3d.size():
		var idx := (current_3d + k) % voices_3d.size()
		if not voices_3d[idx].playing:
			v3 = voices_3d[idx]
			current_3d = (idx + 1) % voices_3d.size()
			break
	if v3 == null:
		for k in voices_3d.size():
			var idx := (current_3d + k) % voices_3d.size()
			if not voices_3d[idx].get_meta("prio", false):
				v3 = voices_3d[idx]
				current_3d = (idx + 1) % voices_3d.size()
				break
	if v3 == null:
		if not is_prio:
			return
		v3 = voices_3d[current_3d]
		current_3d = (current_3d + 1) % voices_3d.size()
	v3.set_meta("prio", is_prio)
	v3.global_position = at
	v3.max_distance = max_dist
	v3.stream = sounds[id]
	var p3_use := pitch * rng.randf_range(0.972, 1.028) if (absf(pitch - 1.0) < 0.001 and id in GUNFIRE_HUMANIZE_IDS) else pitch
	v3.pitch_scale = p3_use
	v3.volume_db = gain + _vol_db(sfx_volume)
	v3.play()

func silence():
	for voice in voices: voice.stop()
	for v3 in voices_3d: v3.stop()
	wind.stop()
	motor.stop()
	drift_loop.stop()
	for p: AudioStreamPlayer in bgm_players.values(): p.stop()
	for p: AudioStreamPlayer in amb_players.values(): p.stop()
	for p: AudioStreamPlayer in radio_players.values(): p.stop()

func _crossfade(players: Dictionary, active_key: Variant, target_db: float, dt: float):
	for key in players:
		var p: AudioStreamPlayer = players[key]
		var want := target_db if key==active_key else -56.
		if key==active_key and not p.playing:
			p.volume_db = -56.
			p.play()
		if p.playing:
			p.volume_db = move_toward(p.volume_db,want,dt*28.)
			if key!=active_key and p.volume_db<=-55.: p.stop()

func play_surface_step(at: Vector3, surf: int, running: bool, in_interior := false, wet := false):
	var gain := -18.5 if running else -22.0
	var pitch := 1.0
	if in_interior:
		pitch = randf_range(1.16, 1.30)
		gain += 1.5
	elif surf == 0:
		pitch = randf_range(1.06, 1.24)
	elif surf == 1:
		pitch = randf_range(0.78, 0.96)
		gain -= 1.5
	elif surf == 2:
		pitch = randf_range(0.68, 0.84)
		gain -= 1.0
	elif surf == 3:
		pitch = randf_range(0.60, 0.76)
		gain -= 0.5
	play("step", gain, pitch)
	if wet:
		play_3d("splash", at, -17.0 if running else -21.0, randf_range(1.05, 1.32), 45.0)

func _make_pcm_wav(samples: PackedFloat32Array, rate := 22050) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(roundi(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	return wav

func _build_tactical_sfx() -> void:
	## 44.1kHz physical multi-stage tactical SFX: sub-bass chest thump + chamber resonance + band-shaped crack + bolt snap + outdoor canyon slapback!
	var r := RandomNumberGenerator.new()
	r.seed = 20260711
	var sr := 44100
	var synth := func(dur: float, fn: Callable) -> AudioStreamWAV:
		var n := maxi(64, roundi(dur * float(sr)))
		var buf := PackedFloat32Array()
		buf.resize(n)
		for i in n:
			var t := float(i) / float(sr)
			buf[i] = clampf(float(fn.call(t, float(i) / float(n), r)), -0.96, 0.96)
		return _make_pcm_wav(buf, sr)
	# Physical 4-stage gunshot synthesizer with true phase-integrated FM sweep (zero negative-freq clicks & clean -4dB headroom!)
	var make_gun := func(dur: float, f_sub0: float, f_sub1: float, sub_dec: float, crack_dec: float, lp_a: float, bolt_t: float, bolt_f: float, tail_lvl: float, drive: float) -> AudioStreamWAV:
		var n := maxi(128, roundi(dur * float(sr)))
		var buf := PackedFloat32Array()
		buf.resize(n)
		var lp1 := 0.0
		var lp2 := 0.0
		var ph_sub := 0.0
		var ph_bark := 0.0
		var inv_sr := 1.0 / float(sr)
		for i in n:
			var t := float(i) * inv_sr
			var raw_n := r.randf_range(-1.0, 1.0)
			lp1 = lerpf(lp1, raw_n, lp_a)
			lp2 = lerpf(lp2, lp1, lp_a * 0.45)
			var hp_crack := raw_n - lp1
			var f_now := lerpf(f_sub0, f_sub1, 1.0 - exp(-t * 28.0))
			ph_sub += TAU * f_now * inv_sr
			ph_bark += TAU * (f_now * 2.45) * inv_sr
			var chest := sin(ph_sub) * exp(-t * sub_dec) * 0.62
			var bark := sin(ph_bark + lp1 * 1.4) * exp(-t * (sub_dec * 1.45)) * 0.28
			var crack := (hp_crack * 0.68 + lp1 * 0.48) * exp(-t * crack_dec) * 0.72
			var dry_slap := raw_n * exp(-t * 145.0) * 0.48
			var bolt := (sin(TAU * bolt_f * t) * 0.50 + hp_crack * 0.40) * exp(-absf(t - bolt_t) * 190.0) * 0.24
			var tail := lp2 * exp(-maxf(0.0, t - 0.035) * 6.8) * tail_lvl * (1.0 if t > 0.025 else t / 0.025)
			var echo1 := lp2 * exp(-absf(t - 0.095) * 28.0) * (tail_lvl * 0.55)
			var echo2 := lp2 * exp(-absf(t - 0.175) * 18.0) * (tail_lvl * 0.30)
			buf[i] = clampf(tanh((chest + bark + crack + dry_slap + bolt + tail + echo1 + echo2) * drive * 0.68) * 0.78, -0.82, 0.82)
		return _make_pcm_wav(buf, sr)

	sounds["cs_ak"] = make_gun.call(0.42, 112.0, 46.0, 19.0, 28.0, 0.28, 0.034, 1480.0, 0.46, 1.50)
	sounds["cs_m4"] = make_gun.call(0.32, 165.0, 72.0, 26.0, 40.0, 0.36, 0.024, 1960.0, 0.28, 1.35)
	sounds["cs_usp_sup"] = make_gun.call(0.18, 220.0, 115.0, 48.0, 72.0, 0.48, 0.018, 2620.0, 0.12, 1.18)
	sounds["cs_deagle"] = make_gun.call(0.52, 82.0, 34.0, 13.0, 19.0, 0.24, 0.044, 1180.0, 0.58, 1.68)
	sounds["cs_mp9"] = make_gun.call(0.22, 230.0, 102.0, 36.0, 54.0, 0.40, 0.019, 2150.0, 0.20, 1.28)
	sounds["cs_awp"] = make_gun.call(0.68, 62.0, 26.0, 9.5, 13.5, 0.22, 0.055, 880.0, 0.72, 1.85)
	sounds["cs_awp_bolt"] = synth.call(0.30, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var e1 := exp(-absf(t - 0.045) * 140.0)
		var e2 := exp(-absf(t - 0.135) * 115.0)
		var e3 := exp(-absf(t - 0.215) * 155.0)
		var cl1 := (sin(TAU * 1720.0 * t) * 0.45 + g.randf_range(-0.35, 0.35)) * e1
		var cl2 := (sin(TAU * 980.0 * t) * 0.38 + g.randf_range(-0.30, 0.30)) * e2
		var cl3 := (sin(TAU * 1440.0 * t) * 0.50 + sin(TAU * 420.0 * t) * 0.32) * e3
		return tanh((cl1 + cl2 + cl3) * 1.45))
	# Razor-crisp CS2 Helmet Dink + Visceral Flesh Headshot + Kevlar Thud + Escalating Kill Chime!
	sounds["cs_dink_helmet"] = synth.call(0.22, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var ping := (sin(TAU * 2840.0 * t) * 0.58 + sin(TAU * 4320.0 * t) * 0.42 + sin(TAU * 6120.0 * t) * 0.24) * exp(-t * 22.0)
		var crunch := g.randf_range(-0.85, 0.85) * exp(-t * 78.0) * 0.65
		var sub := sin(TAU * 160.0 * t) * exp(-t * 42.0) * 0.44
		return tanh((ping + crunch + sub) * 1.45))
	sounds["cs_hs_flesh"] = synth.call(0.18, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var crunch := g.randf_range(-1.0, 1.0) * exp(-t * 44.0) * (0.65 + 0.35 * sin(TAU * 1140.0 * t))
		var snap := sin(TAU * 1950.0 * t) * exp(-t * 68.0) * 0.42
		var thud := sin(TAU * 145.0 * t) * exp(-t * 32.0) * 0.62
		return tanh((crunch + snap + thud) * 1.50))
	sounds["cs_kevlar_hit"] = synth.call(0.11, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 128.0 * t) * exp(-t * 40.0) * 0.65 + g.randf_range(-0.45, 0.45) * exp(-t * 68.0)) * 1.35))
	# Reload foley (mag out / mag in / crisp steel bolt rack)
	sounds["cs_mag_out"] = synth.call(0.14, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 2120.0 * t) * 0.20 + g.randf_range(-0.32, 0.32)) * exp(-t * 38.0) * 1.3))
	sounds["cs_mag_in"] = synth.call(0.16, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var clunk := sin(TAU * 240.0 * t) * exp(-t * 32.0) * 0.65
		var latch := sin(TAU * 1840.0 * t) * exp(-absf(t - 0.036) * 165.0) * 0.45
		return tanh((clunk + latch + g.randf_range(-0.22, 0.22) * exp(-t * 52.0)) * 1.35))
	sounds["cs_bolt_rack"] = synth.call(0.22, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var s1 := (sin(TAU * 2120.0 * t) * 0.38 + g.randf_range(-0.32, 0.32)) * exp(-absf(t - 0.032) * 135.0)
		var s2 := (sin(TAU * 1480.0 * t) * 0.48 + sin(TAU * 460.0 * t) * 0.30 + g.randf_range(-0.28, 0.28)) * exp(-absf(t - 0.115) * 145.0)
		return tanh((s1 + s2) * 1.4))
	# C4 beep, Flashbang tinnitus, BR Apex-style Shield Crack & Crisp Kill Confirm Chime!
	sounds["cs_c4_beep"] = synth.call(0.085, func(t: float, u: float, _g: RandomNumberGenerator) -> float:
		var env := sin(minf(1.0, u * 8.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.45) * 6.5)
		return (sin(TAU * 2880.0 * t) * 0.55 + sin(TAU * 5760.0 * t) * 0.18) * env)
	sounds["cs_flash_ring"] = synth.call(1.35, func(t: float, u: float, _g: RandomNumberGenerator) -> float:
		var env := smoothstep(0.0, 0.04, u) * pow(1.0 - u, 1.55)
		return (sin(TAU * 3620.0 * t) * 0.22 + sin(TAU * 3634.0 * t) * 0.08) * env)
	sounds["cs_molotov_burst"] = synth.call(0.55, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var glass := (sin(TAU * 3400.0 * t) * 0.26 + sin(TAU * 5180.0 * t) * 0.22 + g.randf_range(-0.65, 0.65)) * exp(-t * 28.0)
		var whoosh := g.randf_range(-0.75, 0.75) * smoothstep(0.0, 0.05, t) * exp(-t * 4.2) * (0.65 + 0.35 * sin(TAU * 190.0 * t))
		return tanh((glass + whoosh) * 1.05) * 0.76)
	sounds["cs_defuse_snip"] = synth.call(0.24, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var snip1 := (sin(TAU * 3150.0 * t) * 0.45 + g.randf_range(-0.4, 0.4)) * exp(-absf(t - 0.025) * 165.0)
		var snip2 := (sin(TAU * 2420.0 * t) * 0.50 + sin(TAU * 4840.0 * t) * 0.25) * exp(-absf(t - 0.11) * 145.0)
		var beep := sin(TAU * 1760.0 * t) * exp(-absf(t - 0.175) * 85.0) * 0.32
		return tanh((snip1 + snip2 + beep) * 1.35))
	sounds["cs_smoke_hiss"] = synth.call(0.75, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var pop := sin(TAU * 190.0 * t) * exp(-t * 42.0) * 0.55
		var hiss := g.randf_range(-0.75, 0.75) * smoothstep(0.0, 0.04, t) * exp(-t * 2.8) * 0.52
		return tanh((pop + hiss) * 1.1) * 0.74)
	sounds["cs_molo_burn"] = synth.call(0.45, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var env := sin(minf(1.0, t / 0.45) * PI)
		var crackle := g.randf_range(-0.6, 0.6) * (0.45 + 0.55 * absf(sin(TAU * 14.0 * t)))
		var low := sin(TAU * 92.0 * t + sin(TAU * 19.0 * t)) * 0.28
		return clampf((crackle * 0.42 + low) * env, -0.7, 0.7))
	sounds["cs_c4_10s"] = synth.call(0.42, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var p1 := (sin(TAU * 880.0 * t) * 0.42 + sin(TAU * 1320.0 * t) * 0.25) * exp(-absf(t - 0.07) * 28.0)
		var p2 := (sin(TAU * 1174.6 * t) * 0.48 + sin(TAU * 1760.0 * t) * 0.24) * exp(-absf(t - 0.24) * 24.0)
		return tanh((p1 + p2) * 1.25))
	sounds["cs_round_win"] = synth.call(0.82, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var sub := sin(TAU * 130.8 * t) * exp(-t * 4.5) * 0.35
		var n1 := (sin(TAU * 392.0 * t) + 0.35 * sin(TAU * 784.0 * t)) * exp(-maxf(0.0, t) * 4.8) * 0.32
		var n2 := (sin(TAU * 493.88 * t) + 0.35 * sin(TAU * 987.76 * t)) * (1.0 if t >= 0.14 else 0.0) * exp(-maxf(0.0, t - 0.14) * 4.2) * 0.34
		var n3 := (sin(TAU * 587.33 * t) + 0.40 * sin(TAU * 1174.66 * t)) * (1.0 if t >= 0.28 else 0.0) * exp(-maxf(0.0, t - 0.28) * 3.0) * 0.40
		return tanh((sub + n1 + n2 + n3) * 0.95) * 0.78)
	sounds["cs_round_loss"] = synth.call(0.75, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var n1 := (sin(TAU * 293.66 * t) + 0.3 * sin(TAU * 146.83 * t)) * exp(-t * 4.2) * 0.38
		var n2 := (sin(TAU * 261.63 * t) + 0.35 * sin(TAU * 130.81 * t)) * (1.0 if t >= 0.20 else 0.0) * exp(-maxf(0.0, t - 0.20) * 3.4) * 0.42
		var n3 := sin(TAU * 110.0 * t) * (1.0 if t >= 0.36 else 0.0) * exp(-maxf(0.0, t - 0.36) * 3.6) * 0.36
		return tanh((n1 + n2 + n3) * 0.95) * 0.74)
	sounds["cs_halftime"] = synth.call(0.95, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var c1 := (sin(TAU * 329.63 * t) + 0.4 * sin(TAU * 659.25 * t)) * exp(-t * 3.2) * 0.30
		var c2 := (sin(TAU * 440.0 * t) + 0.35 * sin(TAU * 880.0 * t)) * (1.0 if t >= 0.18 else 0.0) * exp(-maxf(0.0, t - 0.18) * 2.8) * 0.34
		var c3 := (sin(TAU * 523.25 * t) + 0.4 * sin(TAU * 1046.5 * t)) * (1.0 if t >= 0.38 else 0.0) * exp(-maxf(0.0, t - 0.38) * 2.4) * 0.38
		return tanh((c1 + c2 + c3) * 0.92) * 0.78)
	sounds["cs_victory"] = synth.call(1.25, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var b := sin(TAU * 130.81 * t) * exp(-t * 2.0) * 0.34
		var a1 := sin(TAU * 392.0 * t) * exp(-t * 3.6) * 0.30
		var a2 := sin(TAU * 523.25 * t) * (1.0 if t >= 0.15 else 0.0) * exp(-maxf(0.0, t - 0.15) * 3.0) * 0.34
		var a3 := sin(TAU * 659.25 * t) * (1.0 if t >= 0.30 else 0.0) * exp(-maxf(0.0, t - 0.30) * 2.4) * 0.36
		var a4 := (sin(TAU * 783.99 * t) + 0.35 * sin(TAU * 1567.98 * t)) * (1.0 if t >= 0.46 else 0.0) * exp(-maxf(0.0, t - 0.46) * 1.9) * 0.42
		return tanh((b + a1 + a2 + a3 + a4) * 0.92) * 0.80)
	sounds["cs_defeat"] = synth.call(1.10, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var d1 := sin(TAU * 261.63 * t) * exp(-t * 3.0) * 0.34
		var d2 := sin(TAU * 233.08 * t) * (1.0 if t >= 0.22 else 0.0) * exp(-maxf(0.0, t - 0.22) * 2.6) * 0.36
		var d3 := (sin(TAU * 196.0 * t) + 0.4 * sin(TAU * 98.0 * t)) * (1.0 if t >= 0.46 else 0.0) * exp(-maxf(0.0, t - 0.46) * 2.1) * 0.42
		return tanh((d1 + d2 + d3) * 0.92) * 0.78)
	sounds["cs_burst_toggle"] = synth.call(0.08, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 2640.0 * t) * 0.50 + g.randf_range(-0.35, 0.35)) * exp(-t * 72.0) * 1.35))
	sounds["cs_inspect_foley"] = synth.call(0.36, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var rub := g.randf_range(-0.28, 0.28) * sin(minf(1.0, t / 0.36) * PI) * 0.55
		var c1 := (sin(TAU * 1560.0 * t) * 0.42 + sin(TAU * 620.0 * t) * 0.28 + g.randf_range(-0.24, 0.24)) * exp(-absf(t - 0.055) * 145.0)
		var c2 := (sin(TAU * 2380.0 * t) * 0.45 + g.randf_range(-0.22, 0.22)) * exp(-absf(t - 0.225) * 165.0)
		return tanh((rub + c1 + c2) * 1.25) * 0.72)
	var ph_crack := [0.0]
	sounds["br_shield_crack"] = synth.call(0.34, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var glass := (sin(TAU * 3120.0 * t) * 0.30 + sin(TAU * 4680.0 * t) * 0.26 + sin(TAU * 6350.0 * t) * 0.18) * exp(-t * 14.0)
		var shatter := g.randf_range(-0.65, 0.65) * exp(-t * 19.0) * (0.55 + 0.45 * sin(TAU * 1850.0 * t))
		var f_drop := lerpf(520.0, 140.0, 1.0 - exp(-t * 9.0))
		ph_crack[0] = float(ph_crack[0]) + TAU * f_drop / float(sr)
		var drop := sin(float(ph_crack[0])) * exp(-t * 12.0) * 0.36
		return tanh((glass + shatter + drop) * 1.12) * 0.76)
	sounds["br_kill_confirm"] = synth.call(0.30, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var punch := sin(TAU * 115.0 * t) * exp(-t * 24.0) * 0.62
		var c1 := sin(TAU * 660.0 * t) * exp(-t * 18.0) * 0.34
		var c2 := sin(TAU * 990.0 * t) * exp(-maxf(0.0, t - 0.042) * 16.0) * (0.38 if t >= 0.042 else 0.0)
		var c3 := sin(TAU * 1320.0 * t) * exp(-maxf(0.0, t - 0.084) * 14.0) * (0.32 if t >= 0.084 else 0.0)
		return tanh((punch + c1 + c2 + c3) * 1.35))

func tick(dt: float, velocity: float, driving: bool, danger: bool, underwater := false, storm := false, drifting := false, boosting := false, radio_idx := 3, altitude := 20.0, map_id := 0, in_city := false, gliding := false, boating := false, br_tension := false, br_alive := 30, in_interior := false, throttle_load := 1.0, diving := false):
	if muted: return
	_update_acoustics(dt, in_interior, underwater, in_city)
	var bgm_off := _vol_db(bgm_volume)
	var sfx_off := _vol_db(sfx_volume)
	var sfx_muted := sfx_volume <= 0.01
	if sfx_muted:
		if wind.playing: wind.stop()
		if motor.playing: motor.stop()
		if drift_loop.playing: drift_loop.stop()
	else:
		if not wind.playing: wind.play()
		var eng_on := driving or boating
		if eng_on and not motor.playing: motor.play()
		elif not eng_on and motor.playing: motor.stop()
		var want_drift := driving and drifting and velocity > 11.
		if want_drift and not drift_loop.playing:
			drift_loop.volume_db = -42.
			drift_loop.play()
		if drift_loop.playing:
			var target_drift := (-18. + minf(6., (velocity - 11.) * 0.25) + sfx_off) if want_drift else -60.
			drift_loop.volume_db = move_toward(drift_loop.volume_db, target_drift, dt * 48.)
			drift_loop.pitch_scale = clampf(0.86 + velocity * 0.011, 0.85, 1.38)
			if not want_drift and drift_loop.volume_db <= -58.: drift_loop.stop()
		# Dynamic Spatial Wind Soundscape: high-altitude skydive rush, Frost arctic gusts, Desert sandstorm howl, muffled warmly indoors!
		var biome_wind_boost := (6.5 if map_id == 2 else (4.5 if map_id == 1 else 0.0)) + (11.5 if diving else (7.5 if gliding else 0.0)) + clampf((altitude - 110.0) * 0.06, 0.0, 6.0)
		var interior_cut := -12.5 if in_interior else 0.0
		wind.volume_db = (-48. if underwater else clampf(-32. + minf(15., velocity * .40) + biome_wind_boost + interior_cut, -48., -6.)) + sfx_off
		wind.pitch_scale = 0.72 if in_interior else (1.62 if diving else (1.36 if gliding else (1.18 if map_id == 2 else (0.92 if map_id == 1 else (0.84 if in_city else 1.0)))))
		if boating:
			last_gear = 1
			motor.volume_db = -22. + minf(9.0, velocity * 0.22) + (2.5 if boosting else 0.) + sfx_off
			motor.pitch_scale = clampf(0.62 + velocity * 0.014, 0.60, 1.24) * (1.10 if boosting else 1.0)
		elif driving:
			# Authentic 5-speed supercar gear pitch curve with subtle turbo whine + upshift backfire!
			var gear := 1
			var gear_lo := 0.
			var gear_hi := 15.
			if velocity >= 52.:
				gear = 5; gear_lo = 50.; gear_hi = 86.
			elif velocity >= 38.:
				gear = 4; gear_lo = 36.; gear_hi = 56.
			elif velocity >= 26.:
				gear = 3; gear_lo = 24.; gear_hi = 40.
			elif velocity >= 14.:
				gear = 2; gear_lo = 12.; gear_hi = 28.
			last_gear = gear
			var rpm_t := clampf((velocity - gear_lo) / maxf(1., gear_hi - gear_lo), 0., 1.)
			var load_k := clampf(throttle_load, 0.0, 1.0)
			motor.volume_db = -21. + minf(8.5, velocity * 0.14) + lerpf(-2.4, 1.8, load_k) + (2.8 if boosting else 0.) + sfx_off
			motor.pitch_scale = lerpf(0.74 + gear * 0.10, 1.48 + gear * 0.12, rpm_t) * lerpf(0.97, 1.04, load_k) * (1.08 if boosting else 1.0)
		else:
			last_gear = 1
			motor.volume_db = -75.
	# Battle Royale Final-Circle / Storm Escalating Heartbeat Sub-Pulse!
	if br_tension and not sfx_muted:
		hb_timer -= dt
		if hb_timer <= 0.0:
			hb_timer = 0.45 if br_alive <= 2 else (0.62 if br_alive <= 3 else 0.84)
			play("hit", -17. if br_alive <= 3 else -19., 0.34 if br_alive <= 2 else 0.38)
	else:
		hb_timer = 0.0
	var radio_active := driving and radio_idx >= 0 and radio_idx < 3 and not underwater
	var intense_bgm := danger or (br_tension and br_alive <= 5)
	var bgm_key := "" if (radio_active or bgm_volume <= 0.01) else ("underwater" if underwater else ("combat" if intense_bgm else "explore"))
	var amb_key := "" if sfx_muted else ("underwater" if underwater else ("storm" if storm else ("" if map_id in [1, 2] else "coast")))
	_crossfade(bgm_players, bgm_key, (-13.5 if intense_bgm else -16.) + bgm_off, dt)
	var alt_cut := clampf((altitude - 28.0) * 0.18, 0.0, 14.0) if amb_key == "coast" else 0.0
	var amb_base := (-13. if (storm or underwater) else (-20. if in_city else -17.)) - alt_cut + (-12.0 if in_interior else 0.0)
	_crossfade(amb_players, amb_key, amb_base + sfx_off, dt)
	_crossfade(radio_players, radio_idx if (radio_active and bgm_volume > 0.01) else -1, -11.5 + bgm_off, dt)
