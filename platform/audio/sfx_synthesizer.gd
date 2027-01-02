class_name PlatformSfxSynthesizer
extends RefCounted
## Layer 2 Platform Procedural SFX Bank Registry & 44.1kHz PCM Synthesizer.
## Decouples CS 5v5 and Battle Royale procedural audio synthesis from the core SoundEngine
## so mobile devices skip synthesizing ~593k samples at cold boot until a mode actually starts.

const SR := 44100
const MOBILE_SR := 32000

const SHARED_HIT_CLIPS := [
	"cs_dink_helmet", "cs_hs_flesh", "cs_kevlar_hit", "br_kill_confirm",
]

const CS_CLIPS := [
	"cs_ak", "cs_m4", "cs_usp_sup", "cs_deagle", "cs_mp9", "cs_awp", "cs_awp_bolt",
	"cs_dink_helmet", "cs_hs_flesh", "cs_kevlar_hit", "cs_mag_out", "cs_mag_in",
	"cs_bolt_rack", "cs_c4_beep", "cs_flash_ring", "cs_molotov_burst", "cs_defuse_snip",
	"cs_smoke_hiss", "cs_molo_burn", "cs_c4_10s", "cs_round_win", "cs_round_loss",
	"cs_halftime", "cs_victory", "cs_defeat", "cs_burst_toggle", "cs_inspect_foley",
]

const BR_CLIPS := [
	"br_shield_crack", "br_kill_confirm",
]

const FEEL_CLIPS := [
	"parry_clang", "blade_crit", "shift_pop", "ftue_step",
]

const EXT_CLIPS := [
	"cs_glock", "cs_famas", "cs_galil",
	"cs_kill_1", "cs_kill_2", "cs_kill_3", "cs_kill_4", "cs_kill_5",
	"step_stone", "step_sand", "step_wood", "step_metal",
]


static func bank_for_clip(clip_id: String) -> String:
	if clip_id in CS_CLIPS:
		return "cs"
	if clip_id in BR_CLIPS:
		return "br"
	if clip_id in FEEL_CLIPS:
		return "feel"
	if clip_id in EXT_CLIPS:
		return "ext"
	return ""


static func synth_rate() -> int:
	return MOBILE_SR if OS.has_feature("mobile") else SR


static func clip_ids_for_bank(bank_id: String) -> PackedStringArray:
	if bank_id == "cs":
		return PackedStringArray(CS_CLIPS)
	if bank_id == "br":
		return PackedStringArray(BR_CLIPS)
	if bank_id == "hit":
		return PackedStringArray(SHARED_HIT_CLIPS)
	if bank_id == "feel":
		return PackedStringArray(FEEL_CLIPS)
	if bank_id == "ext":
		return PackedStringArray(EXT_CLIPS)
	return PackedStringArray()


static func make_pcm_wav(samples: PackedFloat32Array, rate := 22050) -> AudioStreamWAV:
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


static func populate_all(target: Dictionary) -> int:
	return populate_bank(target, "cs") + populate_bank(target, "br")


static func populate_bank(target: Dictionary, bank_id: String) -> int:
	var built := build_bank(bank_id)
	var added := 0
	for k in built.keys():
		if not target.has(k) or target[k] == null:
			target[k] = built[k]
			added += 1
	return added


static func build_bank(bank_id: String) -> Dictionary:
	if bank_id == "cs":
		return _build_cs_bank()
	if bank_id == "br":
		return _build_br_bank()
	if bank_id == "hit":
		return _build_hit_bank()
	if bank_id == "feel":
		return _build_feel_bank()
	if bank_id == "ext":
		return _build_ext_bank()
	return {}


static func _synth(dur: float, r: RandomNumberGenerator, fn: Callable) -> AudioStreamWAV:
	var rate := synth_rate()
	var n := maxi(64, roundi(dur * float(rate)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		buf[i] = clampf(float(fn.call(t, float(i) / float(n), r)), -0.96, 0.96)
	return make_pcm_wav(buf, rate)


static func _make_gun(r: RandomNumberGenerator, dur: float, f_sub0: float, f_sub1: float, sub_dec: float, crack_dec: float, lp_a: float, bolt_t: float, bolt_f: float, tail_lvl: float, drive: float) -> AudioStreamWAV:
	var rate := synth_rate()
	var n := maxi(128, roundi(dur * float(rate)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	var ph_sub := 0.0
	var ph_bark := 0.0
	var inv_sr := 1.0 / float(rate)
	for i in n:
		var t := float(i) * inv_sr
		var raw_n := r.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, raw_n, lp_a)
		lp2 = lerpf(lp2, lp1, lp_a * 0.45)
		lp3 = lerpf(lp3, lp2, lp_a * 0.28)
		var hp_crack := raw_n - lp1
		var f_now := lerpf(f_sub0, f_sub1, 1.0 - exp(-t * 32.0))
		ph_sub += TAU * f_now * inv_sr
		ph_bark += TAU * (f_now * 2.48) * inv_sr
		# 4-layer commercial firearm acoustics: punchy sub-chest + supersonic muzzle snap + steel bolt/chamber ring + 2-tap architectural slap
		var snap := (hp_crack * 0.85 + sin(TAU * 1850.0 * t) * 0.35) * exp(-t * 210.0) * 0.62
		var chest := sin(ph_sub) * exp(-t * sub_dec) * 0.66
		var bark := sin(ph_bark + lp1 * 1.55) * exp(-t * (sub_dec * 1.42)) * 0.32
		var crack := (hp_crack * 0.72 + lp1 * 0.46) * exp(-t * crack_dec) * 0.74
		var bolt := (sin(TAU * bolt_f * t) * 0.48 + sin(TAU * bolt_f * 1.52 * t) * 0.22 + hp_crack * 0.36) * exp(-absf(t - bolt_t) * 205.0) * 0.26
		var tail := (lp2 * 0.65 + lp3 * 0.45) * exp(-maxf(0.0, t - 0.032) * 6.4) * tail_lvl * (1.0 if t > 0.022 else t / 0.022)
		var echo1 := lp2 * exp(-absf(t - 0.088) * 30.0) * (tail_lvl * 0.58)
		var echo2 := lp3 * exp(-absf(t - 0.168) * 18.0) * (tail_lvl * 0.34)
		buf[i] = clampf(tanh((snap + chest + bark + crack + bolt + tail + echo1 + echo2) * drive * 0.66) * 0.82, -0.86, 0.86)
	return make_pcm_wav(buf, rate)


static func _build_cs_bank() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 20260711
	var out := {}
	out["cs_ak"] = _make_gun(r, 0.44, 108.0, 44.0, 17.5, 25.0, 0.28, 0.032, 1520.0, 0.50, 1.56)
	out["cs_m4"] = _make_gun(r, 0.28, 172.0, 82.0, 30.0, 44.0, 0.42, 0.020, 2140.0, 0.22, 1.32)
	out["cs_usp_sup"] = _make_gun(r, 0.16, 255.0, 138.0, 56.0, 84.0, 0.56, 0.014, 2920.0, 0.09, 1.14)
	out["cs_deagle"] = _make_gun(r, 0.54, 78.0, 32.0, 12.0, 17.5, 0.24, 0.044, 1180.0, 0.62, 1.74)
	out["cs_mp9"] = _make_gun(r, 0.20, 245.0, 112.0, 40.0, 58.0, 0.42, 0.016, 2480.0, 0.18, 1.28)
	out["cs_awp"] = _make_gun(r, 0.72, 58.0, 24.0, 8.8, 12.5, 0.21, 0.056, 860.0, 0.76, 1.92)
	out["cs_awp_bolt"] = _synth(0.30, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var cl1 := (sin(TAU * 1720.0 * t) * 0.45 + g.randf_range(-0.35, 0.35)) * exp(-absf(t - 0.045) * 140.0)
		var cl2 := (sin(TAU * 980.0 * t) * 0.38 + g.randf_range(-0.30, 0.30)) * exp(-absf(t - 0.135) * 115.0)
		var cl3 := (sin(TAU * 1440.0 * t) * 0.50 + sin(TAU * 420.0 * t) * 0.32) * exp(-absf(t - 0.215) * 155.0)
		return tanh((cl1 + cl2 + cl3) * 1.45))
	out["cs_dink_helmet"] = _synth(0.22, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var ping := (sin(TAU * 2840.0 * t) * 0.58 + sin(TAU * 4320.0 * t) * 0.42 + sin(TAU * 6120.0 * t) * 0.24) * exp(-t * 22.0)
		var crunch := g.randf_range(-0.85, 0.85) * exp(-t * 78.0) * 0.65
		var sub := sin(TAU * 160.0 * t) * exp(-t * 42.0) * 0.44
		return tanh((ping + crunch + sub) * 1.45))
	out["cs_hs_flesh"] = _synth(0.18, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var crunch := g.randf_range(-1.0, 1.0) * exp(-t * 44.0) * (0.65 + 0.35 * sin(TAU * 1140.0 * t))
		var snap := sin(TAU * 1950.0 * t) * exp(-t * 68.0) * 0.42
		var thud := sin(TAU * 145.0 * t) * exp(-t * 32.0) * 0.62
		return tanh((crunch + snap + thud) * 1.50))
	out["cs_kevlar_hit"] = _synth(0.11, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 128.0 * t) * exp(-t * 40.0) * 0.65 + g.randf_range(-0.45, 0.45) * exp(-t * 68.0)) * 1.35))
	out["cs_mag_out"] = _synth(0.14, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 2120.0 * t) * 0.20 + g.randf_range(-0.32, 0.32)) * exp(-t * 38.0) * 1.3))
	out["cs_mag_in"] = _synth(0.16, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var clunk := sin(TAU * 240.0 * t) * exp(-t * 32.0) * 0.65
		var latch := sin(TAU * 1840.0 * t) * exp(-absf(t - 0.036) * 165.0) * 0.45
		return tanh((clunk + latch + g.randf_range(-0.22, 0.22) * exp(-t * 52.0)) * 1.35))
	out["cs_bolt_rack"] = _synth(0.22, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var s1 := (sin(TAU * 2120.0 * t) * 0.38 + g.randf_range(-0.32, 0.32)) * exp(-absf(t - 0.032) * 135.0)
		var s2 := (sin(TAU * 1480.0 * t) * 0.48 + sin(TAU * 460.0 * t) * 0.30 + g.randf_range(-0.28, 0.28)) * exp(-absf(t - 0.115) * 145.0)
		return tanh((s1 + s2) * 1.4))
	out["cs_c4_beep"] = _synth(0.085, r, func(t: float, u: float, _g: RandomNumberGenerator) -> float:
		var env := sin(minf(1.0, u * 8.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.45) * 6.5)
		return (sin(TAU * 2880.0 * t) * 0.55 + sin(TAU * 5760.0 * t) * 0.18) * env)
	out["cs_flash_ring"] = _synth(1.35, r, func(t: float, u: float, _g: RandomNumberGenerator) -> float:
		var env := smoothstep(0.0, 0.04, u) * pow(1.0 - u, 1.55)
		return (sin(TAU * 3620.0 * t) * 0.22 + sin(TAU * 3634.0 * t) * 0.08) * env)
	out["cs_molotov_burst"] = _synth(0.55, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var glass := (sin(TAU * 3400.0 * t) * 0.26 + sin(TAU * 5180.0 * t) * 0.22 + g.randf_range(-0.65, 0.65)) * exp(-t * 28.0)
		var whoosh := g.randf_range(-0.75, 0.75) * smoothstep(0.0, 0.05, t) * exp(-t * 4.2) * (0.65 + 0.35 * sin(TAU * 190.0 * t))
		return tanh((glass + whoosh) * 1.05) * 0.76)
	out["cs_defuse_snip"] = _synth(0.24, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var snip1 := (sin(TAU * 3150.0 * t) * 0.45 + g.randf_range(-0.4, 0.4)) * exp(-absf(t - 0.025) * 165.0)
		var snip2 := (sin(TAU * 2420.0 * t) * 0.50 + sin(TAU * 4840.0 * t) * 0.25) * exp(-absf(t - 0.11) * 145.0)
		var beep := sin(TAU * 1760.0 * t) * exp(-absf(t - 0.175) * 85.0) * 0.32
		return tanh((snip1 + snip2 + beep) * 1.35))
	out["cs_smoke_hiss"] = _synth(0.75, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var pop := sin(TAU * 190.0 * t) * exp(-t * 42.0) * 0.55
		var hiss := g.randf_range(-0.75, 0.75) * smoothstep(0.0, 0.04, t) * exp(-t * 2.8) * 0.52
		return tanh((pop + hiss) * 1.1) * 0.74)
	out["cs_molo_burn"] = _synth(0.45, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var env := sin(minf(1.0, t / 0.45) * PI)
		var crackle := g.randf_range(-0.6, 0.6) * (0.45 + 0.55 * absf(sin(TAU * 14.0 * t)))
		var low := sin(TAU * 92.0 * t + sin(TAU * 19.0 * t)) * 0.28
		return clampf((crackle * 0.42 + low) * env, -0.7, 0.7))
	out["cs_c4_10s"] = _synth(0.42, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var p1 := (sin(TAU * 880.0 * t) * 0.42 + sin(TAU * 1320.0 * t) * 0.25) * exp(-absf(t - 0.07) * 28.0)
		var p2 := (sin(TAU * 1174.6 * t) * 0.48 + sin(TAU * 1760.0 * t) * 0.24) * exp(-absf(t - 0.24) * 24.0)
		return tanh((p1 + p2) * 1.25))
	out["cs_round_win"] = _synth(0.82, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var sub := sin(TAU * 130.8 * t) * exp(-t * 4.5) * 0.35
		var n1 := (sin(TAU * 392.0 * t) + 0.35 * sin(TAU * 784.0 * t)) * exp(-maxf(0.0, t) * 4.8) * 0.32
		var n2 := (sin(TAU * 493.88 * t) + 0.35 * sin(TAU * 987.76 * t)) * (1.0 if t >= 0.14 else 0.0) * exp(-maxf(0.0, t - 0.14) * 4.2) * 0.34
		var n3 := (sin(TAU * 587.33 * t) + 0.40 * sin(TAU * 1174.66 * t)) * (1.0 if t >= 0.28 else 0.0) * exp(-maxf(0.0, t - 0.28) * 3.0) * 0.40
		return tanh((sub + n1 + n2 + n3) * 0.95) * 0.78)
	out["cs_round_loss"] = _synth(0.75, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var n1 := (sin(TAU * 293.66 * t) + 0.3 * sin(TAU * 146.83 * t)) * exp(-t * 4.2) * 0.38
		var n2 := (sin(TAU * 261.63 * t) + 0.35 * sin(TAU * 130.81 * t)) * (1.0 if t >= 0.20 else 0.0) * exp(-maxf(0.0, t - 0.20) * 3.4) * 0.42
		var n3 := sin(TAU * 110.0 * t) * (1.0 if t >= 0.36 else 0.0) * exp(-maxf(0.0, t - 0.36) * 3.6) * 0.36
		return tanh((n1 + n2 + n3) * 0.95) * 0.74)
	out["cs_halftime"] = _synth(0.95, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var c1 := (sin(TAU * 329.63 * t) + 0.4 * sin(TAU * 659.25 * t)) * exp(-t * 3.2) * 0.30
		var c2 := (sin(TAU * 440.0 * t) + 0.35 * sin(TAU * 880.0 * t)) * (1.0 if t >= 0.18 else 0.0) * exp(-maxf(0.0, t - 0.18) * 2.8) * 0.34
		var c3 := (sin(TAU * 523.25 * t) + 0.4 * sin(TAU * 1046.5 * t)) * (1.0 if t >= 0.38 else 0.0) * exp(-maxf(0.0, t - 0.38) * 2.4) * 0.38
		return tanh((c1 + c2 + c3) * 0.92) * 0.78)
	out["cs_victory"] = _synth(1.25, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var b := sin(TAU * 130.81 * t) * exp(-t * 2.0) * 0.34
		var a1 := sin(TAU * 392.0 * t) * exp(-t * 3.6) * 0.30
		var a2 := sin(TAU * 523.25 * t) * (1.0 if t >= 0.15 else 0.0) * exp(-maxf(0.0, t - 0.15) * 3.0) * 0.34
		var a3 := sin(TAU * 659.25 * t) * (1.0 if t >= 0.30 else 0.0) * exp(-maxf(0.0, t - 0.30) * 2.4) * 0.36
		var a4 := (sin(TAU * 783.99 * t) + 0.35 * sin(TAU * 1567.98 * t)) * (1.0 if t >= 0.46 else 0.0) * exp(-maxf(0.0, t - 0.46) * 1.9) * 0.42
		return tanh((b + a1 + a2 + a3 + a4) * 0.92) * 0.80)
	out["cs_defeat"] = _synth(1.10, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var d1 := sin(TAU * 261.63 * t) * exp(-t * 3.0) * 0.34
		var d2 := sin(TAU * 233.08 * t) * (1.0 if t >= 0.22 else 0.0) * exp(-maxf(0.0, t - 0.22) * 2.6) * 0.36
		var d3 := (sin(TAU * 196.0 * t) + 0.4 * sin(TAU * 98.0 * t)) * (1.0 if t >= 0.46 else 0.0) * exp(-maxf(0.0, t - 0.46) * 2.1) * 0.42
		return tanh((d1 + d2 + d3) * 0.92) * 0.78)
	out["cs_burst_toggle"] = _synth(0.08, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 2640.0 * t) * 0.50 + g.randf_range(-0.35, 0.35)) * exp(-t * 72.0) * 1.35))
	out["cs_inspect_foley"] = _synth(0.36, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var rub := g.randf_range(-0.28, 0.28) * sin(minf(1.0, t / 0.36) * PI) * 0.55
		var c1 := (sin(TAU * 1560.0 * t) * 0.42 + sin(TAU * 620.0 * t) * 0.28 + g.randf_range(-0.24, 0.24)) * exp(-absf(t - 0.055) * 145.0)
		var c2 := (sin(TAU * 2380.0 * t) * 0.45 + g.randf_range(-0.22, 0.22)) * exp(-absf(t - 0.225) * 165.0)
		return tanh((rub + c1 + c2) * 1.25) * 0.72)
	return out


static func _append_surface_steps(out: Dictionary, r: RandomNumberGenerator) -> void:
	out["step_stone"] = _synth(0.11, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var heel := sin(TAU * 165.0 * t) * exp(-t * 48.0) * 0.55
		var grit := g.randf_range(-0.65, 0.65) * exp(-t * 58.0) * 0.50
		var tap := sin(TAU * 1420.0 * t) * exp(-t * 95.0) * 0.22
		return tanh((heel + grit + tap) * 1.25) * 0.75)
	out["step_sand"] = _synth(0.14, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var thump := sin(TAU * 96.0 * t) * exp(-t * 32.0) * 0.42
		var crunch := g.randf_range(-0.75, 0.75) * smoothstep(0.0, 0.018, t) * exp(-t * 26.0) * 0.62
		return tanh((thump + crunch) * 1.15) * 0.72)
	out["step_wood"] = _synth(0.12, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var hollow := (sin(TAU * 195.0 * t) * 0.58 + sin(TAU * 388.0 * t) * 0.28) * exp(-t * 36.0)
		var creak := g.randf_range(-0.35, 0.35) * exp(-t * 62.0) * 0.35
		return tanh((hollow + creak) * 1.30) * 0.78)
	out["step_metal"] = _synth(0.13, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var clang := (sin(TAU * 620.0 * t) * 0.44 + sin(TAU * 1190.0 * t) * 0.32 + sin(TAU * 2380.0 * t) * 0.20) * exp(-t * 34.0)
		var impact := g.randf_range(-0.5, 0.5) * exp(-t * 85.0) * 0.40
		return tanh((clang + impact) * 1.35) * 0.78)


static func _build_hit_bank() -> Dictionary:
	## Tiny 4-clip hit/kill feedback bank shared by BR & CS so cross-mode hitmarkers NEVER stall mobile synthesizing the full CS bank!
	var r := RandomNumberGenerator.new()
	r.seed = 20260715
	var out := {}
	out["cs_dink_helmet"] = _synth(0.22, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var ping := (sin(TAU * 2840.0 * t) * 0.58 + sin(TAU * 4320.0 * t) * 0.42 + sin(TAU * 6120.0 * t) * 0.24) * exp(-t * 22.0)
		var crunch := g.randf_range(-0.85, 0.85) * exp(-t * 78.0) * 0.65
		var sub := sin(TAU * 160.0 * t) * exp(-t * 42.0) * 0.44
		return tanh((ping + crunch + sub) * 1.45))
	out["cs_hs_flesh"] = _synth(0.18, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var crunch := g.randf_range(-1.0, 1.0) * exp(-t * 44.0) * (0.65 + 0.35 * sin(TAU * 1140.0 * t))
		var snap := sin(TAU * 1950.0 * t) * exp(-t * 68.0) * 0.42
		var thud := sin(TAU * 145.0 * t) * exp(-t * 32.0) * 0.62
		return tanh((crunch + snap + thud) * 1.50))
	out["cs_kevlar_hit"] = _synth(0.11, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		return tanh((sin(TAU * 128.0 * t) * exp(-t * 40.0) * 0.65 + g.randf_range(-0.45, 0.45) * exp(-t * 68.0)) * 1.35))
	out["br_kill_confirm"] = _synth(0.30, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var punch := sin(TAU * 115.0 * t) * exp(-t * 24.0) * 0.62
		var c1 := sin(TAU * 660.0 * t) * exp(-t * 18.0) * 0.34
		var c2 := sin(TAU * 990.0 * t) * exp(-maxf(0.0, t - 0.042) * 16.0) * (0.38 if t >= 0.042 else 0.0)
		var c3 := sin(TAU * 1320.0 * t) * exp(-maxf(0.0, t - 0.084) * 14.0) * (0.32 if t >= 0.084 else 0.0)
		return tanh((punch + c1 + c2 + c3) * 1.35))
	return out


static func _build_br_bank() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 20260719
	var out := {}
	var rate := float(synth_rate())
	var ph_crack := [0.0]
	out["br_shield_crack"] = _synth(0.34, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var glass := (sin(TAU * 3120.0 * t) * 0.30 + sin(TAU * 4680.0 * t) * 0.26 + sin(TAU * 6350.0 * t) * 0.18) * exp(-t * 14.0)
		var shatter := g.randf_range(-0.65, 0.65) * exp(-t * 19.0) * (0.55 + 0.45 * sin(TAU * 1850.0 * t))
		var f_drop := lerpf(520.0, 140.0, 1.0 - exp(-t * 9.0))
		ph_crack[0] = float(ph_crack[0]) + TAU * f_drop / rate
		var drop := sin(float(ph_crack[0])) * exp(-t * 12.0) * 0.36
		return tanh((glass + shatter + drop) * 1.12) * 0.76)
	out["br_kill_confirm"] = _synth(0.30, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var punch := sin(TAU * 115.0 * t) * exp(-t * 24.0) * 0.62
		var c1 := sin(TAU * 660.0 * t) * exp(-t * 18.0) * 0.34
		var c2 := sin(TAU * 990.0 * t) * exp(-maxf(0.0, t - 0.042) * 16.0) * (0.38 if t >= 0.042 else 0.0)
		var c3 := sin(TAU * 1320.0 * t) * exp(-maxf(0.0, t - 0.084) * 14.0) * (0.32 if t >= 0.084 else 0.0)
		return tanh((punch + c1 + c2 + c3) * 1.35))
	return out


static func _build_feel_bank() -> Dictionary:
	## Commercial action-feel & vehicle foley bank: Sekiro-crisp parry steel clang, heavy blade crit, GT upshift pop & FTUE arpeggio chime.
	var r := RandomNumberGenerator.new()
	r.seed = 20270102
	var out := {}
	out["parry_clang"] = _synth(0.46, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var impact := (g.randf_range(-0.9, 0.9) * 0.65 + sin(TAU * 185.0 * t) * 0.55) * exp(-t * 68.0)
		var steel1 := sin(TAU * 2640.0 * t + sin(TAU * 620.0 * t) * 0.45) * exp(-t * 8.2) * 0.54
		var steel2 := sin(TAU * 4180.0 * t) * exp(-t * 10.5) * 0.36
		var steel3 := sin(TAU * 5940.0 * t) * exp(-t * 14.0) * 0.22
		var body := sin(TAU * 920.0 * t) * exp(-t * 13.5) * 0.28
		return tanh((impact + steel1 + steel2 + steel3 + body) * 1.25) * 0.84)
	out["blade_crit"] = _synth(0.28, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var sub := sin(TAU * lerpf(165.0, 52.0, minf(1.0, t * 7.5)) * t) * exp(-t * 18.0) * 0.66
		var cleave := g.randf_range(-0.85, 0.85) * exp(-t * 28.0) * (0.55 + 0.45 * sin(TAU * 1620.0 * t))
		var edge := (sin(TAU * 3120.0 * t) * 0.42 + sin(TAU * 4860.0 * t) * 0.24) * exp(-t * 22.0)
		return tanh((sub + cleave + edge) * 1.42) * 0.82)
	out["shift_pop"] = _synth(0.16, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
		var pop1 := (sin(TAU * 94.0 * t) * 0.65 + g.randf_range(-0.75, 0.75) * 0.55) * exp(-t * 42.0)
		var pop2 := (sin(TAU * 118.0 * t) * 0.45 + g.randf_range(-0.55, 0.55) * 0.40) * exp(-absf(t - 0.055) * 65.0)
		return tanh((pop1 + pop2) * 1.25) * 0.72)
	out["ftue_step"] = _synth(0.54, r, func(t: float, _u: float, _g: RandomNumberGenerator) -> float:
		var n1 := (sin(TAU * 523.25 * t) + 0.25 * sin(TAU * 1046.5 * t)) * exp(-t * 6.5) * 0.34
		var n2 := (sin(TAU * 659.25 * t) + 0.25 * sin(TAU * 1318.5 * t)) * (1.0 if t >= 0.085 else 0.0) * exp(-maxf(0.0, t - 0.085) * 5.8) * 0.36
		var n3 := (sin(TAU * 783.99 * t) + 0.30 * sin(TAU * 1567.98 * t)) * (1.0 if t >= 0.17 else 0.0) * exp(-maxf(0.0, t - 0.17) * 4.5) * 0.40
		return tanh((n1 + n2 + n3) * 0.95) * 0.76)
	return out


static func _build_ext_bank() -> Dictionary:
	## Extended firearm signatures (Glock/FAMAS/Galil), Valorant-style 1-5 multi-kill chimes & 4-surface footsteps.
	var r := RandomNumberGenerator.new()
	r.seed = 20270109
	var out := {}
	out["cs_glock"] = _make_gun(r, 0.19, 198.0, 96.0, 42.0, 60.0, 0.44, 0.017, 2380.0, 0.16, 1.24)
	out["cs_famas"] = _make_gun(r, 0.29, 185.0, 84.0, 28.0, 42.0, 0.34, 0.022, 2260.0, 0.30, 1.38)
	out["cs_galil"] = _make_gun(r, 0.38, 132.0, 56.0, 22.0, 32.0, 0.31, 0.029, 1720.0, 0.40, 1.44)
	var kill_freqs := [523.25, 587.33, 659.25, 783.99, 987.77]
	for ki in 5:
		var kf: float = kill_freqs[ki]
		out["cs_kill_%d" % (ki + 1)] = _synth(0.26 + float(ki) * 0.04, r, func(t: float, _u: float, g: RandomNumberGenerator) -> float:
			var sub := sin(TAU * (110.0 + float(ki) * 18.0) * t) * exp(-t * 28.0) * 0.48
			var bell := (sin(TAU * kf * t) * 0.52 + sin(TAU * kf * 1.5 * t) * 0.30 + sin(TAU * kf * 2.0 * t) * 0.18) * exp(-t * (13.0 - float(ki) * 1.2))
			var spark := g.randf_range(-0.35, 0.35) * exp(-t * 75.0)
			return tanh((sub + bell + spark) * 1.28) * 0.80)
	_append_surface_steps(out, r)
	return out
