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
}
var sounds := {}
var motor := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var drift_loop := AudioStreamPlayer.new()
var bgm_players := {}
var amb_players := {}
var radio_players := {}
var voices: Array[AudioStreamPlayer] = []
var voices_3d: Array[AudioStreamPlayer3D] = []
var speech_player := AudioStreamPlayer.new()
var _voice_cache := {}
var current := 0
var current_3d := 0
var muted := false
var bgm_volume := 1.0
var sfx_volume := 1.0
var last_gear := 1
var hb_timer := 0.0
var coast_gull_cd := 12.0
var rng := RandomNumberGenerator.new()

func _ready():
	for key in SFX_CLIPS:
		var clip: AudioStreamWAV = SFX_CLIPS[key].duplicate()
		if key in ["wind", "motor", "drift"]:
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_begin = 0
			clip.loop_end = maxi(1, clip.data.size() / (4 if clip.stereo else 2))
		sounds[key] = clip
	for i in 26:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for i in 12:
		var v3 := AudioStreamPlayer3D.new()
		v3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		v3.unit_size = 18.0
		v3.max_distance = 195.0
		v3.max_db = 2.0
		add_child(v3)
		voices_3d.append(v3)
	add_child(speech_player)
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

func play(id: String, gain := -12., pitch := 1.):
	if muted or sfx_volume <= 0.01 or not sounds.has(id): return
	var voice := voices[current]
	voice.stream = sounds[id]
	voice.pitch_scale = pitch
	voice.volume_db = gain + _vol_db(sfx_volume)
	voice.play()
	current = (current+1)%voices.size()

func play_3d(id: String, at: Vector3, gain := -6., pitch := 1., max_dist := 185.):
	if muted or sfx_volume <= 0.01 or not sounds.has(id) or voices_3d.is_empty(): return
	var v3 := voices_3d[current_3d]
	v3.global_position = at
	v3.max_distance = max_dist
	v3.stream = sounds[id]
	v3.pitch_scale = pitch
	v3.volume_db = gain + _vol_db(sfx_volume)
	v3.play()
	current_3d = (current_3d + 1) % voices_3d.size()

func speak_text(text_str: String, gain := -2.5) -> bool:
	if muted or sfx_volume <= 0.01 or text_str.is_empty(): return false
	var vid := text_str.strip_edges().md5_text().substr(0, 10)
	if not _voice_cache.has(vid):
		var path := "res://audio/voice/%s.mp3" % vid
		if not FileAccess.file_exists(path):
			_voice_cache[vid] = null
			return false
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			_voice_cache[vid] = null
			return false
		var stream := AudioStreamMP3.new()
		stream.data = bytes
		_voice_cache[vid] = stream
	var clip: AudioStreamMP3 = _voice_cache[vid]
	if clip == null: return false
	speech_player.stop()
	speech_player.stream = clip
	speech_player.volume_db = gain + _vol_db(sfx_volume)
	speech_player.play()
	return true

func silence():
	speech_player.stop()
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

func tick(dt: float, velocity: float, driving: bool, danger: bool, underwater := false, storm := false, drifting := false, boosting := false, radio_idx := 3, altitude := 20.0, map_id := 0, in_city := false, gliding := false, boating := false, br_tension := false, br_alive := 30):
	if muted: return
	if not wind.playing: wind.play()
	var eng_on := driving or boating
	if eng_on and not motor.playing: motor.play()
	elif not eng_on and motor.playing: motor.stop()
	var want_drift := driving and drifting and velocity > 11.
	if want_drift and not drift_loop.playing:
		drift_loop.volume_db = -42.
		drift_loop.play()
	if drift_loop.playing:
		var target_drift := -18. + minf(6., (velocity - 11.) * 0.25) if want_drift else -60.
		drift_loop.volume_db = move_toward(drift_loop.volume_db, target_drift, dt * 48.)
		drift_loop.pitch_scale = clampf(0.86 + velocity * 0.011, 0.85, 1.38)
		if not want_drift and drift_loop.volume_db <= -58.: drift_loop.stop()
	# Dynamic Spatial Wind Soundscape: high-altitude skydive rush, Frost arctic gusts, Desert sandstorm howl!
	var biome_wind_boost := (6.5 if map_id == 2 else (4.5 if map_id == 1 else 0.0)) + (7.5 if gliding else 0.0) + clampf((altitude - 110.0) * 0.06, 0.0, 6.0)
	wind.volume_db = (-48. if underwater else clampf(-32. + minf(15., velocity * .40) + biome_wind_boost, -36., -9.))
	wind.pitch_scale = 1.36 if gliding else (1.18 if map_id == 2 else (0.92 if map_id == 1 else (0.84 if in_city else 1.0)))
	if boating:
		last_gear = 1
		motor.volume_db = -22. + minf(9.0, velocity * 0.22) + (2.5 if boosting else 0.)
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
		if gear > last_gear and velocity > 22.:
			play("backfire", -14. if not boosting else -10., randf_range(0.92, 1.12))
		last_gear = gear
		var rpm_t := clampf((velocity - gear_lo) / maxf(1., gear_hi - gear_lo), 0., 1.)
		motor.volume_db = -21. + minf(8.5, velocity * 0.14) + (2.5 if boosting else 0.)
		motor.pitch_scale = lerpf(0.74 + gear * 0.10, 1.48 + gear * 0.12, rpm_t) * (1.08 if boosting else 1.0)
	else:
		last_gear = 1
		motor.volume_db = -75.
	# Battle Royale Final-Circle / Storm Escalating Heartbeat Sub-Pulse!
	if br_tension:
		hb_timer -= dt
		if hb_timer <= 0.0:
			hb_timer = 0.45 if br_alive <= 2 else (0.62 if br_alive <= 3 else 0.84)
			play("hit", -17. if br_alive <= 3 else -19., 0.34 if br_alive <= 2 else 0.38)
	else:
		hb_timer = 0.0
	# Subtle Pacific Coastal Ambient Gull Calls when cruising peacefully near ocean!
	if not underwater and not danger and not storm and map_id == 0 and not in_city:
		coast_gull_cd -= dt
		if coast_gull_cd <= 0.0:
			coast_gull_cd = rng.randf_range(16.0, 28.0)
			play("bird_scatter", -25., rng.randf_range(0.86, 1.12))
	var bgm_off := _vol_db(bgm_volume)
	var sfx_off := _vol_db(sfx_volume)
	var radio_active := driving and radio_idx >= 0 and radio_idx < 3 and not underwater
	var intense_bgm := danger or (br_tension and br_alive <= 5)
	var bgm_key := "" if (radio_active or bgm_volume <= 0.01) else ("underwater" if underwater else ("combat" if intense_bgm else "explore"))
	var amb_key := "" if sfx_volume <= 0.01 else ("underwater" if underwater else ("storm" if (storm or map_id == 2) else "coast"))
	var duck_db := -5.0 if speech_player.playing else 0.0
	_crossfade(bgm_players, bgm_key, (-13.5 if intense_bgm else -16.) + bgm_off + duck_db, dt)
	_crossfade(amb_players, amb_key, (-13. if (storm or underwater) else (-16. if map_id == 2 else (-20. if in_city else -17.))) + sfx_off + duck_db * 0.5, dt)
	_crossfade(radio_players, radio_idx if (radio_active and bgm_volume > 0.01) else -1, -11.5 + bgm_off + duck_db, dt)
