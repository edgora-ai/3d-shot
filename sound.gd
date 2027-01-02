extends Node

const PlatSfx = preload("res://platform/audio/sfx_synthesizer.gd")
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
	# Declarative manifest for procedural per-game SFX banks synthesized lazily by PlatformSfxSynthesizer
	"cs_ak": null, "cs_m4": null, "cs_usp_sup": null, "cs_deagle": null, "cs_mp9": null, "cs_awp": null,
	"cs_glock": null, "cs_famas": null, "cs_galil": null,
	"cs_awp_bolt": null, "cs_dink_helmet": null, "cs_hs_flesh": null, "cs_kevlar_hit": null,
	"cs_mag_out": null, "cs_mag_in": null, "cs_bolt_rack": null, "cs_c4_beep": null, "cs_flash_ring": null,
	"cs_molotov_burst": null, "cs_defuse_snip": null, "cs_smoke_hiss": null, "cs_molo_burn": null,
	"cs_c4_10s": null, "cs_round_win": null, "cs_round_loss": null, "cs_halftime": null, "cs_victory": null,
	"cs_defeat": null, "cs_burst_toggle": null, "cs_inspect_foley": null,
	"cs_kill_1": null, "cs_kill_2": null, "cs_kill_3": null, "cs_kill_4": null, "cs_kill_5": null,
	"step_stone": null, "step_sand": null, "step_wood": null, "step_metal": null,
	"br_shield_crack": null, "br_kill_confirm": null,
	"parry_clang": null, "blade_crit": null, "shift_pop": null, "ftue_step": null,
}
const VOICE_CLIPS = {
	"vo_cs_start": preload("res://audio/voice/vo_cs_start.wav"),
	"vo_cs_hs": preload("res://audio/voice/vo_cs_hs.wav"),
	"vo_cs_double": preload("res://audio/voice/vo_cs_double.wav"),
	"vo_cs_triple": preload("res://audio/voice/vo_cs_triple.wav"),
	"vo_cs_quad": preload("res://audio/voice/vo_cs_quad.wav"),
	"vo_cs_ace": preload("res://audio/voice/vo_cs_ace.wav"),
	"vo_cs_planted": preload("res://audio/voice/vo_cs_planted.wav"),
	"vo_cs_defused": preload("res://audio/voice/vo_cs_defused.wav"),
	"vo_cs_ct_win": preload("res://audio/voice/vo_cs_ct_win.wav"),
	"vo_cs_t_win": preload("res://audio/voice/vo_cs_t_win.wav"),
	"vo_cs_spot_a": preload("res://audio/voice/vo_cs_spot_a.wav"),
	"vo_cs_spot_b": preload("res://audio/voice/vo_cs_spot_b.wav"),
	"vo_cs_flash": preload("res://audio/voice/vo_cs_flash.wav"),
	"vo_br_drop": preload("res://audio/voice/vo_br_drop.wav"),
	"vo_br_zone": preload("res://audio/voice/vo_br_zone.wav"),
	"vo_br_airdrop": preload("res://audio/voice/vo_br_airdrop.wav"),
	"vo_br_kill": preload("res://audio/voice/vo_br_kill.wav"),
	"vo_br_win": preload("res://audio/voice/vo_br_win.wav"),
	"vo_ow_tower": preload("res://audio/voice/vo_ow_tower.wav"),
	"vo_ow_parry": preload("res://audio/voice/vo_ow_parry.wav"),
	"vo_ow_ult": preload("res://audio/voice/vo_ow_ult.wav"),
	"vo_ow_wanted": preload("res://audio/voice/vo_ow_wanted.wav"),
	"vo_ftue_done": preload("res://audio/voice/vo_ftue_done.wav"),
}
const SFX_BUS_NAME = "SkywakeSFX"
const GUNFIRE_HUMANIZE_IDS = ["cs_ak", "cs_m4", "cs_usp_sup", "cs_deagle", "cs_mp9", "cs_awp", "cs_glock", "cs_famas", "cs_galil", "rapid", "flare", "lance"]
const PRIORITY_SFX = ["gong", "poise", "evade", "break", "blast", "upgrade", "thunder", "cs_dink_helmet", "cs_hs_flesh", "cs_awp", "cs_molotov_burst", "cs_defuse_snip", "cs_c4_10s", "cs_round_win", "cs_round_loss", "cs_halftime", "cs_victory", "cs_defeat", "cs_kill_3", "cs_kill_4", "cs_kill_5", "br_shield_crack", "br_kill_confirm", "cs_c4_beep", "parry_clang", "blade_crit", "ftue_step"]
var sounds := {}
var _loaded_banks := {}
var motor := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var drift_loop := AudioStreamPlayer.new()
var voice_player := AudioStreamPlayer.new()
var _voice_cd := 0.0
var _voice_last_key := ""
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
	var m_idx := AudioServer.get_bus_index("Master")
	if m_idx >= 0:
		var has_lim := false
		for ei in AudioServer.get_bus_effect_count(m_idx):
			if AudioServer.get_bus_effect(m_idx, ei) is AudioEffectHardLimiter:
				has_lim = true
				break
		if not has_lim:
			var lim := AudioEffectHardLimiter.new()
			lim.ceiling_db = -0.8
			lim.release = 0.08
			AudioServer.add_bus_effect(m_idx, lim)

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
	_reverb.dry = 1.0 - _ac_wet * 0.45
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
		sounds[key] = SFX_CLIPS[key]
	# Lazy-load per-game procedural SFX banks on mobile to avoid cold-boot synthesis stalls;
	# keep eager on desktop/headless for instant tactical mode transitions and test parity.
	if not OS.has_feature("mobile"):
		ensure_bank("cs")
		ensure_bank("br")
	ensure_bank("feel")
	# Dedicated clean Mandarin voiceover channel routed straight to Master (crystal clear over SFX reverb)
	add_child(voice_player)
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
		var l_src: AudioStreamWAV = sounds[loop_item[1]] as AudioStreamWAV
		if l_src != null:
			var l_clip: AudioStreamWAV = l_src.duplicate()
			l_clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			l_clip.loop_begin = 0
			var frame_bytes := 4 if l_clip.stereo else 2
			l_clip.loop_end = maxi(1, l_clip.data.size() / frame_bytes - 4)
			player.stream = l_clip
			if String(loop_item[1]) == "motor":
				sounds["motor"] = l_clip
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

func ensure_bank(bank_id: String) -> int:
	if bank_id.is_empty() or _loaded_banks.has(bank_id):
		return 0
	_loaded_banks[bank_id] = true
	return PlatSfx.populate_bank(sounds, bank_id)

func has_bank(bank_id: String) -> bool:
	return _loaded_banks.has(bank_id)

func has_clip(id: String) -> bool:
	if sounds.has(id) and sounds[id] != null:
		return true
	return not PlatSfx.bank_for_clip(id).is_empty()

func play(id: String, gain := -12., pitch := 1.):
	if muted or sfx_volume <= 0.01: return
	if not sounds.has(id):
		if id in PlatSfx.SHARED_HIT_CLIPS:
			ensure_bank("hit")
		else:
			var bank := PlatSfx.bank_for_clip(id)
			if not bank.is_empty():
				ensure_bank(bank)
	if not sounds.has(id): return
	var is_prio := id in PRIORITY_SFX
	var voice := _pick_voice(is_prio)
	voice.set_meta("prio", is_prio)
	voice.stream = sounds[id]
	var p_use := pitch * rng.randf_range(0.972, 1.028) if (absf(pitch - 1.0) < 0.001 and id in GUNFIRE_HUMANIZE_IDS) else pitch
	voice.pitch_scale = p_use
	voice.volume_db = gain + _vol_db(sfx_volume)
	voice.play()

func play_3d(id: String, at: Vector3, gain := -6., pitch := 1., max_dist := 145.):
	if muted or sfx_volume <= 0.01 or voices_3d.is_empty(): return
	if not sounds.has(id):
		if id in PlatSfx.SHARED_HIT_CLIPS:
			ensure_bank("hit")
		else:
			var bank := PlatSfx.bank_for_clip(id)
			if not bank.is_empty():
				ensure_bank(bank)
	if not sounds.has(id): return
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
	var occ_db := 0.0
	var occ_pitch := 1.0
	# Lightweight single-ray acoustic occlusion check so sounds behind walls sound warmly muffled & lower-gain!
	var vp3 := get_viewport()
	var cam3 := vp3.get_camera_3d() if vp3 != null else null
	if cam3 != null and is_inside_tree():
		var w3: World3D = cam3.get_world_3d()
		if w3 != null and w3.direct_space_state != null:
			var ear := cam3.global_position
			var d_ear := ear.distance_to(at)
			if d_ear > 2.2 and d_ear < max_dist:
				var q := PhysicsRayQueryParameters3D.create(ear, at)
				q.collide_with_areas = false
				var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					var hd := ear.distance_to(Vector3(hit.position))
					if hd < d_ear - 0.85:
						occ_db = -5.5
						occ_pitch = 0.90
	v3.pitch_scale = p3_use * occ_pitch
	v3.volume_db = gain + occ_db + _vol_db(sfx_volume)
	v3.play()

func play_voice(key: String, gain := -4.5, min_gap := 1.25, interrupt := false) -> bool:
	if not VOICE_CLIPS.has(key):
		return false
	if muted or sfx_volume <= 0.01:
		return false
	if not interrupt:
		if voice_player.playing:
			return false
		if _voice_cd > 0.0 and key == _voice_last_key:
			return false
	voice_player.stream = VOICE_CLIPS[key]
	voice_player.pitch_scale = 1.0
	voice_player.volume_db = gain + _vol_db(sfx_volume)
	voice_player.play()
	_voice_cd = maxf(0.4, min_gap)
	_voice_last_key = key
	return true

func silence():
	for voice in voices: voice.stop()
	for v3 in voices_3d: v3.stop()
	voice_player.stop()
	_voice_cd = 0.0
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
	var gain := -17.0 if running else -21.0
	var pitch := 1.0
	var clip := "step"
	if in_interior:
		clip = "step_wood"
		pitch = randf_range(0.96, 1.08)
		gain += 1.0
	elif surf == 0:
		clip = "step_stone"
		pitch = randf_range(0.95, 1.08)
	elif surf == 1:
		clip = "step_sand"
		pitch = randf_range(0.94, 1.06)
		gain -= 1.0
	elif surf == 2:
		clip = "step_sand"
		pitch = randf_range(0.84, 0.96)
		gain -= 0.5
	elif surf == 3:
		clip = "step_metal"
		pitch = randf_range(0.94, 1.08)
	if not has_clip(clip):
		clip = "step"
	play(clip, gain, pitch)
	if wet:
		play_3d("splash", at, -17.0 if running else -21.0, randf_range(1.05, 1.32), 45.0)

func play_surface_step_3d(at: Vector3, surf: int, running: bool, max_dist := 30.0):
	var clips := ["step_stone", "step_sand", "step_wood", "step_metal"]
	var clip: String = clips[clampi(surf, 0, 3)]
	if not has_clip(clip):
		clip = "step"
	play_3d(clip, at, -11.5 if running else -16.5, randf_range(0.92, 1.08), max_dist)

func tick(dt: float, velocity: float, driving: bool, danger: bool, underwater := false, storm := false, drifting := false, boosting := false, radio_idx := 3, altitude := 20.0, map_id := 0, in_city := false, gliding := false, boating := false, br_tension := false, br_alive := 30, in_interior := false, throttle_load := 1.0, diving := false):
	_voice_cd = maxf(0.0, _voice_cd - dt)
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
			if gear > last_gear and gear >= 2 and throttle_load > 0.45:
				play("shift_pop", -16.5, 0.94 + float(gear) * 0.04)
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
	var amb_key := "" if sfx_muted else ("underwater" if underwater else ("storm" if (storm or map_id in [1, 2]) else "coast"))
	_crossfade(bgm_players, bgm_key, (-13.5 if intense_bgm else -16.) + bgm_off, dt)
	var alt_cut := clampf((altitude - 28.0) * 0.18, 0.0, 14.0) if amb_key == "coast" else 0.0
	var desert_ice_bed := -12.0 if ((not storm) and map_id in [1, 2]) else 0.0
	var amb_base := (-13. if (storm or underwater) else (-20. if in_city else -17.)) - alt_cut + desert_ice_bed + (-12.0 if in_interior else 0.0)
	_crossfade(amb_players, amb_key, amb_base + sfx_off, dt)
	_crossfade(radio_players, radio_idx if (radio_active and bgm_volume > 0.01) else -1, -11.5 + bgm_off, dt)
	# Living Pacific Coast distant seabird ambience when exploring outdoors peacefully
	if amb_key == "coast" and not in_interior and not underwater and not danger and not in_city and not sfx_muted and altitude < 95.0:
		coast_gull_cd -= dt
		if coast_gull_cd <= 0.0:
			coast_gull_cd = rng.randf_range(18.0, 34.0)
			play("bird_scatter", -25.5, rng.randf_range(0.84, 1.18))
