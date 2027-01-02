class_name DressUpRhythm
extends RefCounted

## Starlight Concert Stage — Kid-Joyful Audition x O2Jam Rhythm Engine & Translucent Stage HUD.
## Designed for 6-10yo kids & families: crystal translucent pastel lanes over the 3D stage,
## large glowing star/heart notes, forgiving hit windows, ZERO scolding MISS popups,
## Audition-style glowing SHOWTIME beat button, and 3-Star stage rewards!

const LOOKAHEAD := 1.65
const HIT_PERFECT := 0.175
const HIT_GREAT := 0.300
const HIT_GOOD := 0.440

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
var _scheduled_until := 0.0
var _chart_idx := 0
var _stars_awarded := 0
var _last_floor_beat := -1
var _free_mel_i := 0


func sync_audio(audio) -> void:
	if audio == null:
		return
	track_idx = int(audio.dance_track_idx)
	bpm = float(audio.current_song_bpm())
	song_name = String(audio.current_song_name())
	beat_sec = 60.0 / maxf(80.0, bpm)
	bar_len = beat_sec * 16.0


func start(reset_stats := true, audio = null) -> void:
	if audio != null:
		sync_audio(audio)
	active = true
	song_t = 0.0
	_scheduled_until = 0.0
	_chart_idx = 0
	_last_floor_beat = -1
	notes.clear()
	hit_ripples.clear()
	for i in 4:
		lane_flash[i] = 0.0
		key_press[i] = 0.0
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


func stop() -> void:
	active = false
	notes.clear()
	hit_ripples.clear()
	showtime_t = 0.0


func build_summary() -> Dictionary:
	var hit_n := perfect_cnt + great_cnt + good_cnt
	var total := hit_n + miss_cnt
	if hit_n <= 0:
		return {}
	var acc := clampi(roundi(float(hit_n) / float(maxi(1, total)) * 100.0), 0, 100)
	var bonus := maxi(stage_stars, 1 if hit_n >= 3 else 0)
	return {
		"msg": "🎉 演唱会圆满落幕！得分 %d · %d★奖杯 · 最高连击 %d！%s" % [score, stage_stars, max_combo, ("⭐+%d" % bonus) if bonus > 0 else ""],
		"bonus": bonus,
		"acc": acc,
	}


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
	# Musical beat charts aligned to our 32-beat studio melodies!
	var p_easy_0 := [
		[0.0, 0, 2, true],  [1.5, 2, 4, false], [2.5, 3, 5, false], [4.0, 1, 4, true],
		[5.5, 0, 2, false], [7.0, 2, 5, false], [8.0, 1, 1, true],  [9.5, 2, 4, false],
		[10.5, 3, 6, false],[12.0, 2, 5, true], [14.0, 0, 2, true], [14.0, 3, 5, true],
	]
	var p_easy_1 := [
		[0.0, 0, 4, true],  [1.0, 1, 5, false], [2.0, 2, 6, true],  [4.0, 3, 4, true],
		[5.0, 2, 5, false], [6.0, 1, 6, false], [8.0, 3, 3, true],  [9.5, 2, 4, false],
		[10.5, 0, 2, true], [12.0, 1, 4, true], [13.5, 2, 5, false],[14.5, 0, 4, true], [14.5, 3, 6, true],
	]
	var p_easy_2 := [
		[0.0, 0, 4, true],  [1.0, 1, 5, false], [2.0, 2, 6, true],  [4.0, 2, 4, true],
		[5.5, 1, 2, false], [6.5, 0, 4, false], [8.0, 1, 2, true],  [9.0, 2, 4, false],
		[10.0, 3, 5, true], [12.0, 2, 6, true], [14.0, 1, 4, true], [14.0, 2, 6, true],
	]
	var p_hard := [
		[0.0, 0, 2, true],  [0.75, 1, 4, false], [1.5, 2, 5, false], [2.5, 3, 6, false],
		[4.0, 2, 5, true],  [4.75, 1, 4, false], [5.5, 0, 2, false], [6.5, 2, 4, false],
		[8.0, 1, 1, true],  [8.75, 2, 2, false], [9.5, 3, 4, false], [10.5, 2, 6, false],
		[12.0, 0, 5, true], [13.5, 1, 4, false], [14.0, 0, 2, true], [14.0, 3, 5, true], [15.0, 2, 4, false],
	]
	var easy_sets := [p_easy_0, p_easy_1, p_easy_2]
	var src: Array = p_hard if difficulty == 1 else easy_sets[clampi(track_idx, 0, 2)]
	var rot := (_chart_idx % 2) * (1 if track_idx == 1 else 2)
	for raw in src:
		var lane := (int(raw[1]) + rot) % 4
		notes.append({
			"time": bar_t + float(raw[0]) * beat_sec,
			"lane": lane,
			"scale": int(raw[2]),
			"accent": bool(raw[3]),
			"hit": false,
			"missed": false,
		})
	_chart_idx += 1


func tick(dt: float, avatar, _toys, world, _audio, catalog, ui, _game) -> void:
	if not active:
		return
	song_t += dt
	if showtime_t > 0.0:
		showtime_t = maxf(0.0, showtime_t - dt)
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

	var write_i := 0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if not bool(n["hit"]) and not bool(n["missed"]) and song_t - float(n["time"]) > HIT_GOOD:
			n["missed"] = true
			miss_cnt += 1
			combo = maxi(0, combo / 2)
			# Soft sparkle fade — NEVER scold children with harsh MISS text!
		if float(n["time"]) >= song_t - 0.55 and not bool(n["hit"]):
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
		if world != null and avatar != null and cur_beat % 2 == 0:
			var ang := float(cur_beat) * 0.9
			var sp_p: Vector3 = avatar.position + Vector3(cos(ang) * 1.05, 0.14, sin(ang) * 1.05)
			world.spawn_sparkles(sp_p, "ffe26a" if (cur_beat % 4 == 0 or showtime_t > 0.0) else "ff9ec8", 6, 0.55)
	if ui != null:
		ui.queue_redraw()


func trigger_showtime_action(avatar, toys, world, audio, catalog, ui, game) -> void:
	if not active:
		return
	fever = 0.0
	showtime_t = 3.0
	score += 220
	if toys != null: toys.trigger_pet_celebrate()
	if avatar != null and avatar.has_method("trigger_rhythm_move"):
		avatar.trigger_rhythm_move(3, true, combo)
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null: audio.play("du_showtime", -3.0)
	if catalog != null and _stars_awarded < 6:
		_stars_awarded += 1
		catalog.star_bank += 1
	judge_text = "✨ SHOWTIME 大招 +220!"
	judge_col = Color("ffbe2e")
	judge_timer = 1.25
	judge_pop = 1.0
	if game != null and game.has_method("show_speech_bubble"):
		game.show_speech_bubble("✨ 闪耀炫舞转圈圈! ⭐+1", 2.0)
	if ui != null:
		ui.queue_redraw()


func hit_lane(lane: int, avatar, toys, world, audio, catalog, ui, game) -> String:
	if not active or lane < 0 or lane > 3:
		return ""
	lane_flash[lane] = 1.0
	key_press[lane] = 1.0

	var best_i := -1
	var best_abs := 999.0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if int(n["lane"]) != lane or bool(n["hit"]) or bool(n["missed"]):
			continue
		var diff := absf(float(n["time"]) - song_t)
		if diff <= HIT_GOOD and diff < best_abs:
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
	hit_n["hit"] = true
	var grade := "GOOD"
	var pts := 75
	var gain := 0.12
	var col := Color("4dc3ff")
	var label := "GOOD ♪"
	if best_abs <= HIT_PERFECT:
		grade = "PERFECT"
		pts = 160
		gain = 0.18
		col = Color("ffbe2e")
		label = "PERFECT ★"
		perfect_cnt += 1
	elif best_abs <= HIT_GREAT:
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
	ui.call("_txt", cmb_s, bar_r.position + Vector2(12.0, 45.0), 11, Color("e67e00") if stage_stars > 0 else col_ink, 0, title_font)

	var mid_x := bar_x + (112.0 if is_port else 138.0)
	var mid_w := bar_w - (112.0 if is_port else 138.0) - 144.0
	var song_r := Rect2(mid_x, bar_y + 7.0, mid_w, 25.0)
	ui.call("_draw_pill", song_r, Color("ffeaf4"), Color("ff94c2"), 1, 13)
	ui.call("_txt", "♪ %s ↻" % song_name, Vector2(song_r.get_center().x, song_r.position.y + 17.0), 11, Color("c4286a"), 1, title_font)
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

	# 2. Translucent Pastel Stage Highway (keeps the 3D dancing stage visible beneath notes!)
	var deck_w := minf(sr.size.x - 12.0, 412.0 if is_port else 404.0)
	var track_h := 168.0 if is_port else 156.0
	var key_h := 74.0 if is_port else 64.0
	var pad := 8.0
	var deck_h := track_h + key_h + pad * 2.0 + 18.0
	var deck_x := vsz.x * 0.5 - deck_w * 0.5
	var deck_y := sr.end.y - deck_h - (4.0 if is_port else 8.0)

	# Audition Beat Ball Guide + Big Celebration Showtime Trigger Pill above track!
	var beat_bar_r := Rect2(vsz.x * 0.5 - 122.0, deck_y - 24.0, 244.0, 20.0)
	ui.call("_draw_pill", beat_bar_r, Color(col_cream, 0.88), col_gold if fever >= 0.7 else Color("ffb8dc"), 2, 10)
	var phase := fmod(song_t, beat_sec * 4.0) / maxf(0.01, beat_sec * 4.0)
	var tgt_x := beat_bar_r.end.x - 26.0
	ui.draw_circle(Vector2(tgt_x, beat_bar_r.get_center().y), 7.5, Color(col_gold, 0.35))
	ui.draw_arc(Vector2(tgt_x, beat_bar_r.get_center().y), 7.5, 0.0, TAU, 16, col_gold, 2.0, true)
	var ball_x := lerpf(beat_bar_r.position.x + 14.0, tgt_x, phase)
	ui.draw_circle(Vector2(ball_x, beat_bar_r.get_center().y), 6.0, col_pink)
	ui.draw_circle(Vector2(ball_x - 1.5, beat_bar_r.get_center().y - 1.5), 2.0, Color.WHITE)
	if fever >= 0.55:
		var st_r := Rect2(vsz.x * 0.5 + 128.0, deck_y - 28.0, 74.0, 26.0) if not is_port else Rect2(vsz.x * 0.5 - 52.0, deck_y - 68.0, 104.0, 28.0)
		var pulse_st := 0.5 + 0.5 * sin(song_t * 10.0)
		ui.call("_draw_pill", st_r, col_gold.lerp(col_pink, pulse_st * 0.35), Color.WHITE, 2, 14)
		ui.call("_txt", "✨ 炫舞大招", Vector2(st_r.get_center().x, st_r.position.y + 18.0), 11, Color.WHITE, 1, title_font)
		ui.call("_add_hit", st_r, "rhythm_showtime")

	if judge_timer > 0.0 and not judge_text.is_empty():
		var j_sc := 1.0 + judge_pop * 0.22
		var jy_off := 56.0 if (is_port and fever >= 0.55) else 56.0
		var j_r := Rect2(vsz.x * 0.5 - 98.0 * j_sc, deck_y - jy_off, 196.0 * j_sc, 29.0)
		if not (is_port and fever >= 0.55):
			ui.call("_draw_pill", j_r, Color(col_cream, clampf(judge_timer * 2.2, 0.0, 0.96)), judge_col, 2, 14)
			ui.call("_txt", judge_text, Vector2(j_r.get_center().x, j_r.position.y + 20.0), 14, judge_col.darkened(0.28), 1, title_font)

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
		ui.draw_circle(rc, 20.0 + fl * 5.0, Color(Color.WHITE, 0.45 + fl * 0.35))
		ui.draw_arc(rc, 20.0 + fl * 4.0, 0.0, TAU, 24, l_col, 3.0, true)
		ui.call("_txt", LANE_DIRS[li], rc + Vector2(0.0, 6.0), 16, l_col.darkened(0.25), 1, title_font)

	ui.draw_line(Vector2(inner_x, judge_y - 14.0), Vector2(inner_x + inner_w, judge_y - 14.0), Color(1.0, 1.0, 1.0, 0.85), 3.0, true)

	# Large Juicy Candy Star/Gem Falling Notes!
	for n in notes:
		if bool(n["hit"]) or bool(n["missed"]):
			continue
		var dt_hit := float(n["time"]) - song_t
		if dt_hit < -0.22 or dt_hit > LOOKAHEAD:
			continue
		var li := clampi(int(n["lane"]), 0, 3)
		var l_col: Color = LANE_COLS[li]
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var ny := (judge_y - 14.0) - dt_hit * px_per_sec
		var nw := lane_w - 8.0
		var nh := 32.0
		var n_rect := Rect2(lx + 4.0, ny - nh * 0.5, nw, nh)
		if n_rect.position.y < track_top - 4.0 or n_rect.end.y > judge_y + 14.0:
			continue
		var acc := bool(n.get("accent", false))
		var note_fg := col_ink if li == 2 else Color.WHITE
		ui.call("_draw_pill", n_rect.grow(2.0 if acc else 0.0), l_col.lightened(0.10 if acc else 0.0), col_gold if acc else Color.WHITE, 3, 16)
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
		ui.call("_txt", "+%d" % int(rp["pts"]), Vector2(rx, ry - 22.0 - rt * 30.0), 14, Color(Color.WHITE, r_a), 1, title_font)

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
			ui.call("_txt", LANE_KEYS[li], Vector2(kr.get_center().x, kr.end.y - 8.0), 11, col_ink if li == 2 else Color(1.0, 1.0, 1.0, 0.90), 1, ui_font)
		ui.call("_add_hit", Rect2(lx, track_top, lane_w, track_h + key_h + 12.0), "rhythm_lane", li)
