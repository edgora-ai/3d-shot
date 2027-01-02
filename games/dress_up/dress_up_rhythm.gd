class_name DressUpRhythm
extends RefCounted

## Starlight Concert Stage — Kid-Joyful Audition x O2Jam Rhythm Engine & Translucent Stage HUD.
## Designed for 6-10yo kids & families: crystal translucent pastel lanes over the 3D stage,
## large glowing star/heart notes, forgiving hit windows, ZERO scolding MISS popups,
## Audition-style glowing SHOWTIME beat button, and 3-Star stage rewards!

const LOOKAHEAD := 1.65
const HIT_PERFECT := 0.115
const HIT_GREAT := 0.210
const HIT_GOOD := 0.320
const HARD_PERFECT := 0.085
const HARD_GREAT := 0.165
const HARD_GOOD := 0.265

const LANE_DIRS := ["←", "↓", "↑", "→"]
const LANE_KEYS := ["D", "F", "J", "K"]
const LANE_COLS := [
	Color("ff5c99"), # ← Strawberry Pink Heart
	Color("4dc3ff"), # ↓ Sky Blue Star
	Color("ffbe2e"), # ↑ Sunny Gold Note
	Color("b685ff"), # → Lavender Flower
]

var active := false
var difficulty := 0 # 0 = 开心甜心, 1 = 劲乐挑战
var track_idx := 0
var beats_per_bar := 4
var bpm := 118.0
var beat_sec := 60.0 / 118.0
var bar_len := (60.0 / 118.0) * 16.0
var song_name := "闪耀星梦曲"

var song_t := 0.0
var score := 0
var combo := 0
var max_combo := 0
var perfect_cnt := 0
var great_cnt := 0
var good_cnt := 0
var miss_cnt := 0
var fever := 0.0
var showtime_t := 0.0
var stage_stars := 0

var judge_text := ""
var judge_col := Color("ffbe2e")
var judge_timer := 0.0
var judge_pop := 0.0

var notes: Array[Dictionary] = []
var hit_ripples: Array[Dictionary] = []
var free_notes: Array[int] = [0, 2, 4, 6]
var lane_flash := [0.0, 0.0, 0.0, 0.0]
var key_press := [0.0, 0.0, 0.0, 0.0]
var _lane_held := [false, false, false, false]
var _scheduled_until := 0.0
var _chart_idx := 0
var _stars_awarded := 0
var _last_floor_beat := -1
var _free_mel_i := 0
var _loop_len := 32.0
var _loop_cnt := 0
var _prev_hw_t := -1.0
var song_duration := 64.0
var song_finished := false
var last_summary: Dictionary = {}
var show_summary_modal := false


func _win_perfect() -> float:
	return HARD_PERFECT if difficulty == 1 else HIT_PERFECT


func _win_great() -> float:
	return HARD_GREAT if difficulty == 1 else HIT_GREAT


func _win_good() -> float:
	return HARD_GOOD if difficulty == 1 else HIT_GOOD


func sync_audio(audio) -> void:
	if audio == null:
		return
	track_idx = int(audio.dance_track_idx)
	bpm = float(audio.current_song_bpm())
	song_name = String(audio.current_song_name())
	beats_per_bar = int(audio.current_beats_per_bar()) if audio.has_method("current_beats_per_bar") else (3 if track_idx == 2 else 4)
	beat_sec = 60.0 / maxf(80.0, bpm)
	bar_len = beat_sec * float(beats_per_bar * 4)
	_loop_len = float(audio.current_loop_duration_sec()) if audio.has_method("current_loop_duration_sec") else (beat_sec * float(beats_per_bar * 16))
	song_duration = maxf(48.0, _loop_len * 2.0)


func start(reset_stats := true, audio = null) -> void:
	if audio != null:
		sync_audio(audio)
	active = true
	song_t = 0.0
	_loop_cnt = 0
	_prev_hw_t = -1.0
	song_finished = false
	show_summary_modal = false
	_scheduled_until = 0.0
	_chart_idx = 0
	_last_floor_beat = -1
	notes.clear()
	hit_ripples.clear()
	for i in 4:
		lane_flash[i] = 0.0
		key_press[i] = 0.0
		_lane_held[i] = false
	if reset_stats:
		score = 0
		combo = 0
		max_combo = 0
		perfect_cnt = 0
		great_cnt = 0
		good_cnt = 0
		miss_cnt = 0
		fever = 0.0
		showtime_t = 0.0
		stage_stars = 0
		_stars_awarded = 0
	judge_text = "♪ %s" % song_name
	judge_col = Color("ff5c99")
	judge_timer = 1.6
	judge_pop = 1.0
	_schedule_ahead()


func stop(world = null) -> void:
	active = false
	notes.clear()
	hit_ripples.clear()
	showtime_t = 0.0
	for i in 4:
		_lane_held[i] = false
	if world != null and world.has_method("set_concert_fx"):
		world.set_concert_fx(false)


func build_summary() -> Dictionary:
	var hit_n := perfect_cnt + great_cnt + good_cnt
	var total := hit_n + miss_cnt
	if hit_n <= 0:
		return {}
	var acc := clampi(roundi(float(hit_n) / float(maxi(1, total)) * 100.0), 0, 100)
	var rk := "FC ★" if miss_cnt == 0 else ("S" if acc >= 92 else ("A" if acc >= 80 else "B"))
	var bonus := maxi(stage_stars, 1 if hit_n >= 3 else 0)
	last_summary = {
		"song": song_name,
		"score": score,
		"stars": stage_stars,
		"combo": max_combo,
		"perfect": perfect_cnt,
		"great": great_cnt,
		"good": good_cnt,
		"acc": acc,
		"rank": rk,
		"bonus": bonus,
		"msg": "🎉 演唱会圆满落幕！得分 %d · %d★奖杯 · 最高连击 %d！%s" % [score, stage_stars, max_combo, ("⭐+%d" % bonus) if bonus > 0 else ""],
	}
	return last_summary


func toggle_difficulty() -> int:
	difficulty = 1 - difficulty
	var kept: Array[Dictionary] = []
	for n in notes:
		if float(n["time"]) <= song_t + 0.45:
			kept.append(n)
	notes = kept
	_scheduled_until = maxf(song_t + 0.45, floorf((song_t + 0.45) / bar_len) * bar_len)
	_schedule_ahead()
	return difficulty


func _schedule_ahead() -> void:
	var horizon := song_t + LOOKAHEAD + 2.5
	while _scheduled_until < horizon:
		_emit_bar(_scheduled_until)
		_scheduled_until += bar_len


func _emit_bar(bar_t: float) -> void:
	# Alternating Verse (chunk even) & Chorus (chunk odd) + Hold-Star Ribbons + True 3/4 Waltz!
	# Tuple: [beat_off, lane, scale_idx, accent, hold_beats]
	var is_chorus := (_chart_idx % 2) == 1
	var p_easy_0_v := [
		[0.0, 0, 2, true, 0.0],  [1.5, 2, 4, false, 0.0], [2.5, 3, 5, false, 0.0], [4.0, 1, 4, true, 1.5],
		[6.5, 0, 2, false, 0.0], [8.0, 1, 1, true, 0.0],  [9.5, 2, 4, false, 0.0], [10.5, 3, 6, false, 0.0],
		[12.0, 2, 5, true, 1.5], [14.5, 3, 5, true, 0.0],
	]
	var p_easy_0_c := [
		[0.0, 0, 2, true, 1.5],  [2.0, 2, 4, false, 0.0], [3.0, 3, 5, false, 0.0], [4.0, 1, 4, true, 0.0],
		[5.5, 0, 5, false, 0.0], [7.0, 2, 6, false, 0.0], [8.0, 1, 1, true, 1.5],  [10.0, 3, 5, false, 0.0],
		[11.0, 2, 4, false, 0.0],[12.0, 0, 2, true, 0.0], [14.0, 0, 2, true, 0.0], [14.0, 3, 5, true, 0.0],
	]
	var p_easy_1_v := [
		[0.0, 0, 4, true, 0.0],  [1.0, 1, 5, false, 0.0], [2.0, 2, 6, true, 1.2],  [4.0, 3, 4, true, 0.0],
		[5.5, 2, 5, false, 0.0], [7.0, 1, 6, false, 0.0], [8.0, 3, 3, true, 1.5],  [10.5, 0, 2, true, 0.0],
		[12.0, 1, 4, true, 0.0], [13.5, 2, 5, false, 0.0],[14.5, 3, 6, true, 0.0],
	]
	var p_easy_1_c := [
		[0.0, 0, 4, true, 0.0],  [1.0, 2, 5, false, 0.0], [2.0, 3, 6, true, 0.0],  [3.0, 1, 4, false, 0.0],
		[4.0, 3, 5, true, 1.5],  [6.0, 2, 6, false, 0.0], [8.0, 0, 3, true, 0.0],  [9.5, 2, 4, false, 0.0],
		[10.5, 1, 5, true, 0.0], [12.0, 0, 4, true, 0.0], [12.0, 3, 6, true, 0.0], [14.5, 1, 5, true, 1.0],
	]
	# Track 2 (Moonlight Fairy Waltz): strictly 12 beats (four 3/4 measures: 0..2, 3..5, 6..8, 9..11)
	var p_easy_2_v := [
		[0.0, 0, 4, true, 1.6],  [2.0, 1, 5, false, 0.0], [3.0, 2, 6, true, 0.0],  [4.0, 3, 4, false, 0.0], [5.0, 2, 5, false, 0.0],
		[6.0, 1, 2, true, 1.6],  [8.0, 0, 4, false, 0.0], [9.0, 2, 6, true, 0.0],  [10.5, 3, 5, false, 0.0],
	]
	var p_easy_2_c := [
		[0.0, 0, 4, true, 0.0],  [1.0, 1, 5, false, 0.0], [2.0, 2, 6, false, 0.0], [3.0, 3, 4, true, 1.5], [5.0, 1, 2, false, 0.0],
		[6.0, 0, 5, true, 0.0],  [7.0, 2, 6, false, 0.0], [8.0, 3, 5, false, 0.0], [9.0, 0, 2, true, 0.0], [9.0, 3, 6, true, 0.0], [11.0, 2, 4, false, 0.0],
	]
	var p_hard_0 := [
		[0.0, 0, 2, true, 0.0],  [0.75, 1, 4, false, 0.0], [1.5, 2, 5, false, 0.0], [2.5, 3, 6, false, 0.0],
		[4.0, 2, 5, true, 1.2],  [5.5, 0, 2, false, 0.0],  [6.5, 2, 4, false, 0.0],
		[8.0, 1, 1, true, 0.0],  [8.75, 2, 2, false, 0.0], [9.5, 3, 4, false, 0.0], [10.5, 2, 6, false, 0.0],
		[12.0, 0, 5, true, 0.0], [13.5, 1, 4, false, 0.0], [14.0, 0, 2, true, 0.0], [14.0, 3, 5, true, 0.0], [15.0, 2, 4, false, 0.0],
	]
	var p_hard_1 := [
		[0.0, 0, 4, true, 0.0],  [0.5, 3, 6, false, 0.0],  [1.0, 1, 5, false, 0.0], [2.0, 2, 6, true, 0.0], [3.0, 0, 4, false, 0.0],
		[4.0, 3, 4, true, 1.2],  [5.5, 1, 6, false, 0.0],  [6.5, 0, 5, true, 0.0],  [7.25, 3, 4, false, 0.0],
		[8.0, 1, 3, true, 0.0],  [8.75, 2, 4, false, 0.0], [9.5, 0, 2, false, 0.0], [10.5, 3, 6, true, 0.0],
		[12.0, 0, 4, true, 0.0], [12.0, 2, 6, true, 0.0],  [13.5, 1, 5, false, 0.0],[14.5, 1, 4, true, 0.0], [14.5, 3, 6, true, 0.0],
	]
	var p_hard_2 := [
		[0.0, 0, 4, true, 0.0],  [1.0, 1, 5, false, 0.0],  [2.0, 2, 6, false, 0.0], [3.0, 3, 4, true, 1.2], [4.5, 2, 5, false, 0.0], [5.25, 1, 2, false, 0.0],
		[6.0, 0, 4, true, 0.0],  [6.0, 3, 6, true, 0.0],   [7.5, 2, 5, false, 0.0], [8.5, 1, 4, false, 0.0],
		[9.0, 0, 2, true, 0.0],  [10.0, 2, 6, false, 0.0], [11.0, 3, 5, true, 0.0],
	]
	var easy_v := [p_easy_0_v, p_easy_1_v, p_easy_2_v]
	var easy_c := [p_easy_0_c, p_easy_1_c, p_easy_2_c]
	var hard_sets := [p_hard_0, p_hard_1, p_hard_2]
	var src: Array = hard_sets[clampi(track_idx, 0, 2)] if difficulty == 1 else (easy_c[clampi(track_idx, 0, 2)] if is_chorus else easy_v[clampi(track_idx, 0, 2)])
	var rot := (_chart_idx % 2) * (1 if track_idx == 1 else 2)
	for raw in src:
		var lane := (int(raw[1]) + rot) % 4
		var h_beats := float(raw[4]) if raw.size() >= 5 else 0.0
		notes.append({
			"time": bar_t + float(raw[0]) * beat_sec,
			"lane": lane,
			"scale": int(raw[2]),
			"accent": bool(raw[3]),
			"hold_dur": h_beats * beat_sec,
			"held": false,
			"hold_tick_acc": 0.0,
			"hit": false,
			"missed": false,
		})
	_chart_idx += 1


func tick(dt: float, avatar, _toys, world, audio, catalog, ui, game) -> void:
	if not active:
		return
	# Hardware audio clock sync (zero A/V drift on mobile frame drops; falls back to dt in headless!)
	var hw_t := float(audio.get_bgm_playback_sec()) if (audio != null and audio.has_method("get_bgm_playback_sec")) else -1.0
	if hw_t >= 0.0:
		if _prev_hw_t >= 0.0 and hw_t + 1.0 < _prev_hw_t:
			_loop_cnt += 1
		_prev_hw_t = hw_t
		song_t = maxf(song_t, float(_loop_cnt) * _loop_len + hw_t)
	else:
		song_t += dt
	if not song_finished and song_t >= song_duration and (perfect_cnt + great_cnt + good_cnt) > 0:
		song_finished = true
		build_summary()
		show_summary_modal = true
		var acc := int(last_summary.get("acc", 0))
		var rk := String(last_summary.get("rank", "A"))
		judge_text = "🎉 演出完成 [%s] · %d★!" % [rk, stage_stars]
		judge_col = Color("ffbe2e")
		judge_timer = 3.2
		judge_pop = 1.0
		if game != null and game.get("session") != null:
			game.session.record_song_best(track_idx, score, stage_stars, rk)
			if game.has_method("persist_progress"):
				game.persist_progress()
		if world != null and avatar != null:
			world.spawn_magic_transform(avatar.position)
		if audio != null:
			audio.play("du_fanfare", -4.0)
	if showtime_t > 0.0:
		showtime_t = maxf(0.0, showtime_t - dt)
	if world != null and world.has_method("set_concert_fx") and avatar != null:
		world.set_concert_fx(true, showtime_t > 0.0, avatar.position)
	if judge_timer > 0.0:
		judge_timer = maxf(0.0, judge_timer - dt)
	if judge_pop > 0.0:
		judge_pop = maxf(0.0, judge_pop - dt * 5.0)
	for i in 4:
		lane_flash[i] = maxf(0.0, float(lane_flash[i]) - dt * 4.5)
		key_press[i] = maxf(0.0, float(key_press[i]) - dt * 7.5)
	var rw := 0
	for i in hit_ripples.size():
		var rp: Dictionary = hit_ripples[i]
		rp["t"] = float(rp["t"]) + dt * 3.0
		if float(rp["t"]) < 1.0:
			hit_ripples[rw] = rp
			rw += 1
	hit_ripples.resize(rw)

	_schedule_ahead()

	var w_good := _win_good()
	var write_i := 0
	for i in notes.size():
		var n: Dictionary = notes[i]
		var h_dur := float(n.get("hold_dur", 0.0))
		if bool(n.get("held", false)) and h_dur > 0.05:
			var end_t := float(n["time"]) + h_dur
			if bool(_lane_held[int(n["lane"])]) and song_t <= end_t:
				lane_flash[int(n["lane"])] = 0.65
				var acc_h := float(n.get("hold_tick_acc", 0.0)) + dt
				if acc_h >= 0.16:
					acc_h -= 0.16
					score += 24
					fever = clampf(fever + 0.025, 0.0, 1.0)
					if world != null and avatar != null:
						world.spawn_sparkles(avatar.position + Vector3.UP * 1.0, "ffd85e", 4, 0.55)
				n["hold_tick_acc"] = acc_h
			else:
				n["held"] = false
				n["hit"] = true
				score += 45
				hit_ripples.append({"lane": int(n["lane"]), "t": 0.0, "col": Color("ffd85e"), "pts": 45})
		elif not bool(n["hit"]) and not bool(n["missed"]) and song_t - float(n["time"]) > w_good:
			n["missed"] = true
			miss_cnt += 1
			combo = maxi(0, combo / 2)
		var keep_end := float(n["time"]) + h_dur
		if keep_end >= song_t - 0.55 and (not bool(n["hit"]) or bool(n.get("held", false))):
			notes[write_i] = n
			write_i += 1
	notes.resize(write_i)

	# Check star trophy milestones (1★=500, 2★=1500, 3★=2600)
	var new_stars := 3 if score >= 2600 else (2 if score >= 1500 else (1 if score >= 500 else 0))
	if new_stars > stage_stars:
		stage_stars = new_stars
		if catalog != null:
			catalog.star_bank += 1
		if world != null and avatar != null:
			world.spawn_magic_transform(avatar.position)
		judge_text = "★ 点亮第 %d 颗舞台星!" % stage_stars
		judge_col = Color("ffbe2e")
		judge_timer = 1.2
		judge_pop = 1.0

	var cur_beat := int(floorf(song_t / beat_sec))
	if cur_beat != _last_floor_beat:
		_last_floor_beat = cur_beat
		if audio != null and beats_per_bar > 0 and (cur_beat % beats_per_bar == 1 or cur_beat % beats_per_bar == 2) and (showtime_t > 0.0 or combo >= 6):
			audio.play("du_clap", -9.5 if showtime_t <= 0.0 else -6.5)
		if world != null and avatar != null and cur_beat % 2 == 0:
			var ang := float(cur_beat) * 0.9
			var sp_p: Vector3 = avatar.position + Vector3(cos(ang) * 1.05, 0.14, sin(ang) * 1.05)
			world.spawn_sparkles(sp_p, "ffe26a" if (cur_beat % 4 == 0 or showtime_t > 0.0) else "ff9ec8", 6, 0.55)
	if ui != null:
		ui.queue_redraw()


func beat_ball_phase() -> float:
	var cyc := beat_sec * float(maxi(2, beats_per_bar))
	return fmod(song_t, cyc) / maxf(0.01, cyc)


func is_beat_ball_sweet() -> bool:
	var ph := beat_ball_phase()
	return ph >= 0.76 or ph <= 0.14


func trigger_showtime_action(avatar, toys, world, audio, catalog, ui, game) -> void:
	if not active:
		return
	var beat_sweet := is_beat_ball_sweet()
	fever = 0.0
	showtime_t = 3.2 if beat_sweet else 2.8
	var s_pts := 370 if beat_sweet else 220
	score += s_pts
	if toys != null: toys.trigger_pet_celebrate()
	if avatar != null and avatar.has_method("trigger_rhythm_move"):
		avatar.trigger_rhythm_move(3, true, combo)
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_showtime", -3.0)
		audio.play("du_clap", -5.0)
	if catalog != null and _stars_awarded < 6:
		_stars_awarded += 1
		catalog.star_bank += 1
	judge_text = ("⚡ 踩点 SHOWTIME +%d!" if beat_sweet else "✨ SHOWTIME 大招 +%d!") % s_pts
	judge_col = Color("ffbe2e")
	judge_timer = 1.25
	judge_pop = 1.0
	if game != null and game.has_method("show_speech_bubble"):
		game.show_speech_bubble("✨ 闪耀炫舞转圈圈! ⭐+1", 2.0)
	if ui != null:
		ui.queue_redraw()


func release_lane(lane: int) -> void:
	if lane >= 0 and lane <= 3:
		_lane_held[lane] = false


func hit_lane(lane: int, avatar, toys, world, audio, catalog, ui, game) -> String:
	if not active or lane < 0 or lane > 3:
		return ""
	_lane_held[lane] = true
	lane_flash[lane] = 1.0
	key_press[lane] = 1.0

	var best_i := -1
	var best_abs := 999.0
	var w_perf := _win_perfect()
	var w_great := _win_great()
	var w_good := _win_good()
	for i in notes.size():
		var n: Dictionary = notes[i]
		if int(n["lane"]) != lane or bool(n["hit"]) or bool(n["missed"]) or bool(n.get("held", false)):
			continue
		var diff := absf(float(n["time"]) - song_t)
		if diff <= w_good and diff < best_abs:
			best_abs = diff
			best_i = i

	# Even freestyle tapping plays harmonious pentatonic chimes & cute dance moves!
	if best_i < 0:
		_free_mel_i = (_free_mel_i + 1) % 4
		if audio != null:
			audio.play("du_note_%d" % free_notes[(lane + _free_mel_i) % 4], -11.0, 1.0)
		if avatar != null and avatar.has_method("trigger_rhythm_move"):
			avatar.trigger_rhythm_move(lane, false, combo)
		if world != null and avatar != null:
			world.spawn_sparkles(avatar.position + Vector3.UP * 0.9, "ffb8dc", 4, 0.45)
		if ui != null:
			ui.queue_redraw()
		return ""

	var hit_n: Dictionary = notes[best_i]
	if float(hit_n.get("hold_dur", 0.0)) > 0.05:
		hit_n["held"] = true
	else:
		hit_n["hit"] = true
	var grade := "GOOD"
	var pts := 75
	var gain := 0.12
	var col := Color("4dc3ff")
	var label := "GOOD ♪"
	if best_abs <= w_perf:
		grade = "PERFECT"
		pts = 160
		gain = 0.18
		col = Color("ffbe2e")
		label = "PERFECT ★"
		perfect_cnt += 1
	elif best_abs <= w_great:
		grade = "GREAT"
		pts = 115
		gain = 0.15
		col = Color("ff5c99")
		label = "GREAT ♥"
		great_cnt += 1
	else:
		good_cnt += 1

	combo += 1
	max_combo = maxi(max_combo, combo)
	var gained_pts := pts + mini(combo, 30) * 6
	score += gained_pts
	fever = clampf(fever + gain, 0.0, 1.0)
	judge_text = "%s ×%d" % [label, combo] if combo >= 2 else label
	judge_col = col
	judge_timer = 0.95
	judge_pop = 1.0
	hit_ripples.append({"lane": lane, "t": 0.0, "col": col, "pts": gained_pts})

	if audio != null:
		var note_k := "du_note_%d" % clampi(int(hit_n.get("scale", lane)), 0, 6)
		audio.play(note_k, -4.5 if grade == "PERFECT" else -7.5, 1.0)

	var trigger_show := fever >= 0.99 or (combo > 0 and combo % 10 == 0)
	if avatar != null and avatar.has_method("trigger_rhythm_move"):
		avatar.trigger_rhythm_move(lane, bool(hit_n.get("accent", false)) or trigger_show, combo)
	if toys != null:
		toys.trigger_pet_hop()

	if world != null and avatar != null:
		var hex_c := "ffe26a" if grade == "PERFECT" else ("ff9ec8" if grade == "GREAT" else "8be2ff")
		world.spawn_sparkles(avatar.position + Vector3.UP * 0.95, hex_c, 12 if grade == "PERFECT" else 7, 0.72)

	if trigger_show:
		trigger_showtime_action(avatar, toys, world, audio, catalog, ui, game)
	elif ui != null:
		ui.queue_redraw()
	return grade


static func key_to_lane(key: int) -> int:
	match key:
		KEY_D, KEY_LEFT: return 0
		KEY_F, KEY_DOWN: return 1
		KEY_J, KEY_UP: return 2
		KEY_K, KEY_RIGHT: return 3
	return -1


func draw_hud(ui: Control, sr: Rect2, vsz: Vector2, box: StyleBoxFlat, ui_font: Font, title_font: Font, is_port: bool) -> void:
	if not active:
		return
	var col_ink := Color("4b2442")
	var col_cream := Color(0.996, 0.985, 0.995, 0.95)
	var col_pink := Color("ff5c99")
	var col_gold := Color("ffb703")

	# 1. Top Concert Strip: Score + 3-Star Trophy Goal + Song Switch + Fever + Difficulty + Exit
	var bar_w := minf(sr.size.x - 12.0, 426.0 if is_port else 560.0)
	var bar_x := vsz.x * 0.5 - bar_w * 0.5
	var bar_y := sr.position.y + (44.0 if is_port else 48.0)
	var bar_r := Rect2(bar_x, bar_y, bar_w, 58.0)
	ui.call("_draw_pill", bar_r, Color(col_cream, 0.94), col_gold if showtime_t > 0.0 else col_pink, 2, 20)

	ui.call("_txt", "♫ %d" % score, bar_r.position + Vector2(12.0, 23.0), 15, Color("d82b71"), 0, title_font)
	var star_str := "%s%s%s" % ["★" if stage_stars >= 1 else "☆", "★" if stage_stars >= 2 else "☆", "★" if stage_stars >= 3 else "☆"]
	var cmb_s := ("%s ×%d" % [star_str, combo]) if combo >= 2 else ("%s 开心点按" % star_str)
	ui.call("_txt", cmb_s, bar_r.position + Vector2(12.0, 45.0), 11, Color("a84300") if stage_stars > 0 else col_ink, 0, title_font)

	var mid_x := bar_x + (112.0 if is_port else 138.0)
	var mid_w := bar_w - (112.0 if is_port else 138.0) - 144.0
	var song_r := Rect2(mid_x, bar_y + 7.0, mid_w, 25.0)
	ui.call("_draw_pill", song_r, Color("ffd8eb"), Color("d82b71"), 1, 13)
	ui.call("_txt", "♪ %s ↻" % song_name, Vector2(song_r.get_center().x, song_r.position.y + 17.0), 11, Color("5a0e32"), 1, title_font)
	ui.call("_add_hit", song_r, "rhythm_song")

	var fv_r := Rect2(mid_x + 4.0, bar_y + 37.0, mid_w - 8.0, 13.0)
	box.bg_color = Color("f4dfec")
	box.border_color = col_gold if fever > 0.72 else col_pink
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.shadow_size = 0
	ui.draw_style_box(box, fv_r)
	var fill_w := (fv_r.size.x - 4.0) * (1.0 if showtime_t > 0.0 else fever)
	if fill_w > 2.0:
		box.bg_color = col_gold if (showtime_t > 0.0 or fever > 0.72) else col_pink
		box.set_border_width_all(0)
		box.set_corner_radius_all(5)
		ui.draw_style_box(box, Rect2(fv_r.position + Vector2(2.0, 2.0), Vector2(fill_w, fv_r.size.y - 4.0)))

	var diff_r := Rect2(bar_r.end.x - 138.0, bar_y + 14.0, 62.0, 30.0)
	ui.call("_draw_pill", diff_r, Color("fff3c4") if difficulty == 1 else Color("ffe8f4"), col_gold if difficulty == 1 else Color("b27bff"), 1, 15)
	ui.call("_txt", "挑战" if difficulty == 1 else "甜心", Vector2(diff_r.get_center().x, diff_r.position.y + 20.0), 12, col_ink, 1, title_font)
	ui.call("_add_hit", diff_r, "rhythm_diff")

	var exit_r := Rect2(bar_r.end.x - 70.0, bar_y + 14.0, 62.0, 30.0)
	ui.call("_draw_pill", exit_r, col_pink, Color.WHITE, 2, 15)
	ui.call("_txt", "✕ 停舞", Vector2(exit_r.get_center().x, exit_r.position.y + 20.0), 12, Color.WHITE, 1, title_font)
	ui.call("_add_hit", exit_r, "rhythm_exit")

	# 2. Sleek Translucent Pastel Stage Highway (compact on desktop so hero's shoes sit ABOVE!)
	var deck_w := minf(sr.size.x - 12.0, 412.0 if is_port else 396.0)
	var track_h := 156.0 if is_port else 132.0
	var key_h := 72.0 if is_port else 54.0
	var pad := 8.0
	var deck_h := track_h + key_h + pad * 2.0 + 16.0
	var deck_x := vsz.x * 0.5 - deck_w * 0.5
	var deck_y := sr.end.y - deck_h - (4.0 if is_port else 6.0)

	# Labeled Audition Beat Ball Guide (label left, sliding rail cleanly on right — zero text overlap!)
	var beat_bar_r := Rect2(deck_x + 4.0, deck_y - 28.0, deck_w - 118.0, 24.0)
	var phase := beat_ball_phase()
	var sweet := is_beat_ball_sweet()
	ui.call("_draw_pill", beat_bar_r, Color("fff6df") if sweet else Color(col_cream, 0.94), col_gold if sweet else Color("d82b71"), 2, 12)
	var beat_lbl := "⚡ 踩点按!" if (fever >= 0.50 and sweet) else ("♪ 跟红球:" if not sweet else "✨ 拍点到!")
	ui.call("_txt", beat_lbl, Vector2(beat_bar_r.position.x + 12.0, beat_bar_r.position.y + 16.5), 10, Color("3b1234"), 0, title_font)
	var track_l := beat_bar_r.position.x + 92.0
	var tgt_x := beat_bar_r.end.x - 16.0
	ui.draw_line(Vector2(track_l, beat_bar_r.get_center().y), Vector2(tgt_x, beat_bar_r.get_center().y), Color("ecd0e2"), 3.0, true)
	ui.draw_circle(Vector2(tgt_x, beat_bar_r.get_center().y), 8.0, Color(col_gold, 0.65 if sweet else 0.30))
	ui.draw_arc(Vector2(tgt_x, beat_bar_r.get_center().y), 8.0, 0.0, TAU, 16, Color("b85d00"), 2.0, true)
	var ball_x := lerpf(track_l, tgt_x, phase)
	ui.draw_circle(Vector2(ball_x, beat_bar_r.get_center().y), 5.8, col_gold if sweet else Color("d82b71"))
	ui.draw_circle(Vector2(ball_x - 1.5, beat_bar_r.get_center().y - 1.5), 1.8, Color.WHITE)

	var ready_st := fever >= 0.50
	var st_r := Rect2(beat_bar_r.end.x + 6.0, deck_y - (40.0 if is_port else 36.0), 108.0, 36.0 if is_port else 32.0)
	var pulse_st := 0.5 + 0.5 * sin(song_t * 10.0)
	var st_bg := Color("c81e6e").lerp(Color("7a2cff"), pulse_st * 0.45) if ready_st else Color("ffe3f2")
	ui.call("_draw_pill", st_r, st_bg, col_gold if ready_st else Color("d82b71"), 2, 16)
	var st_txt := "⚡ 炫舞大招!" if (ready_st and sweet) else ("✨ 点我放炫舞" if ready_st else ("✨ 充能 %d%%" % clampi(roundi(fever * 100.0), 0, 99)))
	ui.call("_txt", st_txt, Vector2(st_r.get_center().x, st_r.position.y + (23.0 if is_port else 21.0)), 11, Color.WHITE if ready_st else Color("6b1038"), 1, title_font)
	if ready_st:
		ui.call("_add_hit", st_r, "rhythm_showtime")

	if judge_timer > 0.0 and not judge_text.is_empty():
		var j_sc := 1.0 + judge_pop * 0.22
		var jy_off := 78.0 if is_port else 68.0
		var j_r := Rect2(vsz.x * 0.5 - 104.0 * j_sc, deck_y - jy_off, 208.0 * j_sc, 29.0)
		ui.call("_draw_pill", j_r, Color("fff8fc"), judge_col.darkened(0.22), 2, 14)
		ui.call("_txt", judge_text, Vector2(j_r.get_center().x, j_r.position.y + 20.0), 14, judge_col.darkened(0.56), 1, title_font)

	var inner_x := deck_x + pad
	var inner_w := deck_w - pad * 2.0
	var lane_gap := 8.0
	var lane_w := (inner_w - lane_gap * 3.0) / 4.0
	var track_top := deck_y + 12.0
	var judge_y := track_top + track_h
	var px_per_sec := track_h / LOOKAHEAD

	# Soft translucent frosted pastel lanes (light & airy, NEVER heavy opaque black!)
	for li in 4:
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var l_col: Color = LANE_COLS[li]
		var fl := float(lane_flash[li])
		var lane_r := Rect2(lx, track_top, lane_w, track_h)
		ui.draw_rect(lane_r, Color(l_col, 0.14 + fl * 0.30))
		ui.draw_rect(lane_r, Color(Color.WHITE, 0.34), false, 1.5)
		var rc := Vector2(lx + lane_w * 0.5, judge_y - 14.0)
		ui.draw_circle(rc, 20.0 + fl * 5.0, Color(Color.WHITE, 0.94))
		ui.draw_arc(rc, 20.0 + fl * 4.0, 0.0, TAU, 24, l_col.darkened(0.28), 3.2, true)
		ui.call("_txt", LANE_DIRS[li], rc + Vector2(0.0, 6.5), 18, l_col.darkened(0.65), 1, title_font)

	ui.draw_line(Vector2(inner_x, judge_y - 14.0), Vector2(inner_x + inner_w, judge_y - 14.0), Color(1.0, 1.0, 1.0, 0.85), 3.0, true)

	# Large Juicy Candy Star/Gem Falling Notes + Glowing Hold-Star Ribbons!
	for n in notes:
		if bool(n["hit"]) or bool(n["missed"]):
			continue
		var dt_hit := float(n["time"]) - song_t
		var h_dur := float(n.get("hold_dur", 0.0))
		if dt_hit < -0.22 - h_dur or dt_hit > LOOKAHEAD:
			continue
		var li := clampi(int(n["lane"]), 0, 3)
		var l_col: Color = LANE_COLS[li]
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var ny := (judge_y - 14.0) - dt_hit * px_per_sec
		var nw := lane_w - 8.0
		var nh := 32.0
		if h_dur > 0.05:
			var tail_top := maxf(track_top, (judge_y - 14.0) - (dt_hit + h_dur) * px_per_sec)
			var head_y := minf(judge_y - 14.0, ny) if bool(n.get("held", false)) else ny
			if head_y > tail_top + 4.0 and tail_top < judge_y:
				var tail_r := Rect2(lx + lane_w * 0.5 - 11.0, tail_top, 22.0, head_y - tail_top)
				ui.draw_rect(tail_r, Color(l_col, 0.58 if bool(n.get("held", false)) else 0.42))
				ui.draw_rect(tail_r, Color(Color.WHITE, 0.85), false, 2.0)
			if bool(n.get("held", false)):
				ny = judge_y - 14.0
		var n_rect := Rect2(lx + 4.0, ny - nh * 0.5, nw, nh)
		if n_rect.position.y < track_top - 4.0 or n_rect.end.y > judge_y + 14.0:
			continue
		var acc := bool(n.get("accent", false))
		var note_fg := col_ink if li == 2 else Color.WHITE
		ui.call("_draw_pill", n_rect.grow(2.0 if acc else 0.0), l_col.lightened(0.10 if acc else 0.0), col_gold if (acc or h_dur > 0.05) else Color.WHITE, 3, 16)
		if note_fg == Color.WHITE:
			ui.call("_txt", LANE_DIRS[li], Vector2(n_rect.get_center().x, n_rect.position.y + 23.0), 20, Color(0.24, 0.06, 0.18, 0.42), 1, title_font)
		ui.call("_txt", LANE_DIRS[li], Vector2(n_rect.get_center().x, n_rect.position.y + 21.5), 20, note_fg, 1, title_font)

	for rp in hit_ripples:
		var rli := int(rp["lane"])
		var rt := float(rp["t"])
		var rcol: Color = rp["col"]
		var r_a := clampf(1.0 - rt, 0.0, 1.0)
		var rx := inner_x + float(rli) * (lane_w + lane_gap) + lane_w * 0.5
		var ry := judge_y - 14.0
		ui.draw_arc(Vector2(rx, ry), 20.0 + rt * 32.0, 0.0, TAU, 24, Color(rcol, r_a * 0.92), 3.2, true)
		var p_txt := "+%d" % int(rp["pts"])
		ui.call("_txt", p_txt, Vector2(rx + 1.0, ry - 21.0 - rt * 30.0), 14, Color(0.18, 0.04, 0.16, r_a * 0.75), 1, title_font)
		ui.call("_txt", p_txt, Vector2(rx, ry - 22.0 - rt * 30.0), 14, Color(rcol.darkened(0.45), r_a), 1, title_font)

	# 4 Large Bouncy Tactile Jelly Pads!
	var key_y := judge_y + 8.0
	for li in 4:
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var l_col: Color = LANE_COLS[li]
		var kp := float(key_press[li])
		var kr := Rect2(lx, key_y + kp * 4.0, lane_w, key_h - kp * 4.0)
		var k_fill := l_col.lightened(0.28) if kp > 0.1 else l_col
		var key_fg := col_ink if li == 2 else Color.WHITE
		ui.call("_draw_pill", kr, k_fill, Color.WHITE, 3, 20)
		if key_fg == Color.WHITE:
			ui.call("_txt", LANE_DIRS[li], Vector2(kr.get_center().x, kr.position.y + (40.0 if is_port else 36.0)), 30 if is_port else 25, Color(0.22, 0.06, 0.16, 0.45), 1, title_font)
		ui.call("_txt", LANE_DIRS[li], Vector2(kr.get_center().x, kr.position.y + (38.0 if is_port else 34.0)), 30 if is_port else 25, key_fg, 1, title_font)
		if not is_port:
			ui.call("_txt", LANE_KEYS[li], Vector2(kr.get_center().x, kr.end.y - 7.0), 12, Color("2b0824") if li == 2 else Color.WHITE, 1, title_font)
		ui.call("_add_hit", Rect2(lx, track_top, lane_w, track_h + key_h + 12.0), "rhythm_lane", li)
