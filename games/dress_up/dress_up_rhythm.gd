class_name DressUpRhythm
extends RefCounted

## Audition x O2Jam 4-Lane Rhythm Dance Engine & Stage HUD for 《星梦换装乐园》.
## Features 3 selectable synth dance tracks (120 / 128 / 108 BPM), O2Jam chords
## & falling candy notes, Audition beat bar LEDs, hit ripple shockwaves & SHOWTIME!

const LOOKAHEAD := 1.45
const HIT_PERFECT := 0.115
const HIT_GREAT := 0.195
const HIT_GOOD := 0.285

const LANE_DIRS := ["←", "↓", "↑", "→"]
const LANE_KEYS := ["D", "F", "J", "K"]
const LANE_COLS := [
	Color("ff5c99"), # ← Strawberry Pink
	Color("4db8ff"), # ↓ Sky Candy Blue
	Color("ffbe2e"), # ↑ Starlight Gold
	Color("b27bff"), # → Lavender Violet
]

var active := false
var difficulty := 0 # 0 = 入门, 1 = 挑战
var track_idx := 0
var bpm := 120.0
var beat_sec := 0.5
var bar_len := 8.0
var song_name := "星梦糖果屋"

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

var judge_text := ""
var judge_col := Color("ffbe2e")
var judge_timer := 0.0
var judge_pop := 0.0

var notes: Array[Dictionary] = []
var hit_ripples: Array[Dictionary] = []
var lane_flash := [0.0, 0.0, 0.0, 0.0]
var key_press := [0.0, 0.0, 0.0, 0.0]
var _scheduled_until := 0.0
var _chart_idx := 0
var _stars_awarded := 0
var _last_floor_beat := -1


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
		_stars_awarded = 0
	judge_text = "♪ %s" % song_name
	judge_col = Color("ff5c99")
	judge_timer = 1.5
	judge_pop = 1.0
	_schedule_ahead()


func stop() -> void:
	active = false
	notes.clear()
	hit_ripples.clear()
	showtime_t = 0.0


func build_summary() -> Dictionary:
	var total := perfect_cnt + great_cnt + good_cnt + miss_cnt
	if total <= 0:
		return {}
	var hit_n := perfect_cnt + great_cnt + good_cnt
	var acc := roundi(float(hit_n) / float(total) * 100.0)
	var bonus := 2 if (acc >= 85 and max_combo >= 8) else (1 if hit_n >= 4 else 0)
	return {
		"msg": "🎉 舞台谢幕！得分 %d · 最高 %d 连击 · 准确度 %d%%！%s" % [score, max_combo, acc, ("⭐+%d" % bonus) if bonus > 0 else ""],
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
	# Emit beat-locked 16-beat charts customized per track & difficulty (in beat units * beat_sec).
	var p_easy_0 := [
		[0.0, 0, 0, true], [1.0, 3, 2, false], [2.0, 1, 4, false], [3.0, 2, 6, false],
		[4.0, 0, 5, true], [5.0, 1, 4, false], [6.0, 3, 2, false], [7.0, 2, 4, false],
		[8.0, 1, 3, true], [9.0, 2, 5, false], [10.0, 3, 6, false], [11.0, 0, 5, false],
		[12.0, 0, 4, true], [12.5, 1, 2, false], [13.0, 2, 1, false], [14.0, 0, 0, true], [14.0, 3, 4, true],
	]
	var p_easy_1 := [
		[0.0, 0, 4, true], [1.0, 1, 5, false], [2.0, 2, 6, true], [3.0, 3, 5, false],
		[4.0, 2, 3, true], [5.0, 1, 4, false], [6.0, 0, 5, false], [7.0, 1, 6, false],
		[8.0, 3, 4, true], [9.0, 2, 5, false], [10.0, 1, 6, true], [11.0, 0, 5, false],
		[12.0, 1, 3, true], [13.0, 2, 5, false], [14.0, 0, 4, true], [14.0, 3, 6, true],
	]
	var p_easy_2 := [
		[0.0, 0, 4, true], [1.0, 1, 5, false], [2.0, 2, 6, false], [3.0, 3, 4, false],
		[4.0, 2, 2, true], [5.0, 1, 4, false], [6.0, 0, 5, false], [7.5, 2, 3, false],
		[8.0, 3, 1, true], [9.0, 2, 3, false], [10.0, 1, 5, false], [11.0, 0, 4, false],
		[12.0, 1, 2, true], [13.0, 2, 4, false], [14.0, 1, 5, true], [14.0, 2, 6, true],
	]
	var p_hard := [
		[0.0, 0, 0, true],  [0.5, 1, 2, false], [1.0, 2, 4, false], [1.5, 3, 6, false],
		[2.0, 2, 5, true],  [2.5, 1, 4, false], [3.0, 0, 2, false], [3.5, 3, 4, false],
		[4.0, 1, 3, true],  [4.5, 2, 5, false], [5.0, 3, 6, false], [5.5, 2, 5, false],
		[6.0, 0, 4, true],  [7.0, 1, 2, false], [7.5, 2, 1, false],
		[8.0, 0, 0, true],  [8.5, 2, 4, false], [9.0, 3, 6, false], [9.5, 1, 5, false],
		[10.0, 2, 6, true], [10.5, 3, 5, false],[11.0, 1, 4, false],[11.5, 0, 2, false],
		[12.0, 0, 1, true], [12.5, 1, 3, false],[13.0, 2, 5, false],[13.5, 3, 6, false],
		[14.0, 0, 4, true], [14.0, 3, 6, true], [15.0, 1, 2, false],[15.0, 2, 4, true],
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


func tick(dt: float, avatar, toys, world, _audio, _catalog, ui, _game) -> void:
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
		rp["t"] = float(rp["t"]) + dt * 3.4
		if float(rp["t"]) < 1.0:
			hit_ripples[rw] = rp
			rw += 1
	hit_ripples.resize(rw)

	_schedule_ahead()

	var missed_any := false
	var write_i := 0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if not bool(n["hit"]) and not bool(n["missed"]) and song_t - float(n["time"]) > HIT_GOOD:
			n["missed"] = true
			miss_cnt += 1
			combo = 0
			fever = maxf(0.0, fever - 0.08)
			judge_text = "MISS · 加油!"
			judge_col = Color("b697b8")
			judge_timer = 0.75
			judge_pop = 0.6
			missed_any = true
		if float(n["time"]) >= song_t - 0.45 and not bool(n["hit"]):
			notes[write_i] = n
			write_i += 1
	notes.resize(write_i)

	if missed_any and toys != null:
		toys.set_dancing(true)

	# Beat-synced floor stage shimmer rings every 2 beats
	var cur_beat := int(floorf(song_t / beat_sec))
	if cur_beat != _last_floor_beat:
		_last_floor_beat = cur_beat
		if world != null and avatar != null and cur_beat % 2 == 0:
			var ang := float(cur_beat) * 0.9
			var sp_p: Vector3 = avatar.position + Vector3(cos(ang) * 0.95, 0.14, sin(ang) * 0.95)
			world.spawn_sparkles(sp_p, "ffe26a" if (cur_beat % 4 == 0 or showtime_t > 0.0) else "ff9ec8", 5, 0.48)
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

	if best_i < 0:
		if audio != null:
			audio.play("du_clap", -12.0, 0.95 + float(lane) * 0.08)
		if avatar != null and avatar.has_method("trigger_rhythm_move"):
			avatar.trigger_rhythm_move(lane, false, combo)
		if ui != null:
			ui.queue_redraw()
		return ""

	var hit_n: Dictionary = notes[best_i]
	hit_n["hit"] = true
	var grade := "GOOD"
	var pts := 50
	var gain := 0.08
	var col := Color("4db8ff")
	var label := "GOOD ♪"
	if best_abs <= HIT_PERFECT:
		grade = "PERFECT"
		pts = 150
		gain = 0.16
		col = Color("ffbe2e")
		label = "PERFECT ★"
		perfect_cnt += 1
	elif best_abs <= HIT_GREAT:
		grade = "GREAT"
		pts = 95
		gain = 0.12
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
	judge_text = "%s ×%d" % [label, combo] if combo >= 3 else label
	judge_col = col
	judge_timer = 0.85
	judge_pop = 1.0
	hit_ripples.append({"lane": lane, "t": 0.0, "col": col, "pts": gained_pts})

	if audio != null:
		var note_k := "du_note_%d" % clampi(int(hit_n.get("scale", lane)), 0, 6)
		audio.play(note_k, -4.0 if grade == "PERFECT" else -7.0, 1.0)

	var trigger_show := fever >= 0.99 or (combo > 0 and combo % 12 == 0)
	if avatar != null and avatar.has_method("trigger_rhythm_move"):
		avatar.trigger_rhythm_move(lane, bool(hit_n.get("accent", false)) or trigger_show, combo)
	if toys != null:
		toys.trigger_pet_hop()

	if world != null and avatar != null:
		var hex_c := "ffe26a" if grade == "PERFECT" else ("ff9ec8" if grade == "GREAT" else "8be2ff")
		world.spawn_sparkles(avatar.position + Vector3.UP * 0.95, hex_c, 10 if grade == "PERFECT" else 6, 0.65)

	if trigger_show:
		fever = 0.0
		showtime_t = 2.6
		if toys != null: toys.trigger_pet_celebrate()
		if avatar != null: avatar.trigger_twirl()
		if world != null and avatar != null:
			world.spawn_magic_transform(avatar.position)
			world.trigger_deer_reaction()
		if audio != null: audio.play("du_showtime", -4.0)
		if catalog != null and _stars_awarded < 6:
			_stars_awarded += 1
			catalog.star_bank += 1
		if game != null and game.has_method("show_speech_bubble"):
			game.show_speech_bubble("✨ SHOWTIME 炫舞爆发！⭐+1", 1.8)
	if ui != null:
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

	# 1. Compact Top Rhythm Score / Song Switch / Fever / Difficulty / Exit Strip
	var bar_w := minf(sr.size.x - 12.0, 422.0 if is_port else 520.0)
	var bar_x := vsz.x * 0.5 - bar_w * 0.5
	var bar_y := sr.position.y + (46.0 if is_port else 50.0)
	var bar_r := Rect2(bar_x, bar_y, bar_w, 56.0)
	ui.call("_draw_pill", bar_r, Color(col_cream, 0.94), col_gold if showtime_t > 0.0 else col_pink, 2, 18)

	ui.call("_txt", "♫ %d" % score, bar_r.position + Vector2(12.0, 23.0), 15, Color("d82b71"), 0, title_font)
	var cmb_s := ("SHOWTIME! ★" if showtime_t > 0.0 else ("COMBO ×%d" % combo if combo >= 2 else "节拍接音符"))
	ui.call("_txt", cmb_s, bar_r.position + Vector2(12.0, 44.0), 11, Color("e67e00") if showtime_t > 0.0 else col_ink, 0, title_font)

	# Center Song Switcher Pill stacked cleanly above FEVER gauge!
	var mid_x := bar_x + (104.0 if is_port else 128.0)
	var mid_w := bar_w - (104.0 if is_port else 128.0) - 144.0
	var song_r := Rect2(mid_x, bar_y + 7.0, mid_w, 24.0)
	ui.call("_draw_pill", song_r, Color("ffeaf4"), Color("ff94c2"), 1, 12)
	ui.call("_txt", "♪ %s ↻" % song_name, Vector2(song_r.get_center().x, song_r.position.y + 16.0), 11, Color("c4286a"), 1, title_font)
	ui.call("_add_hit", song_r, "rhythm_song")

	var fv_r := Rect2(mid_x + 4.0, bar_y + 36.0, mid_w - 8.0, 12.0)
	box.bg_color = Color("f4dfec")
	box.border_color = col_pink
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.shadow_size = 0
	ui.draw_style_box(box, fv_r)
	var fill_w := (fv_r.size.x - 4.0) * (1.0 if showtime_t > 0.0 else fever)
	if fill_w > 2.0:
		box.bg_color = col_gold if showtime_t > 0.0 else col_pink
		box.set_border_width_all(0)
		box.set_corner_radius_all(5)
		ui.draw_style_box(box, Rect2(fv_r.position + Vector2(2.0, 2.0), Vector2(fill_w, fv_r.size.y - 4.0)))

	# Difficulty toggle + Exit Rhythm buttons inside top strip
	var diff_r := Rect2(bar_r.end.x - 138.0, bar_y + 13.0, 62.0, 30.0)
	ui.call("_draw_pill", diff_r, Color("fff3c4") if difficulty == 1 else Color("ffe8f4"), col_gold if difficulty == 1 else Color("b27bff"), 1, 15)
	ui.call("_txt", "挑战" if difficulty == 1 else "入门", Vector2(diff_r.get_center().x, diff_r.position.y + 20.0), 12, col_ink, 1, title_font)
	ui.call("_add_hit", diff_r, "rhythm_diff")

	var exit_r := Rect2(bar_r.end.x - 70.0, bar_y + 13.0, 62.0, 30.0)
	ui.call("_draw_pill", exit_r, col_pink, Color.WHITE, 2, 15)
	ui.call("_txt", "✕ 停舞", Vector2(exit_r.get_center().x, exit_r.position.y + 20.0), 12, Color.WHITE, 1, title_font)
	ui.call("_add_hit", exit_r, "rhythm_exit")

	# 2. Bottom-Center Audition x O2Jam 4-Lane Candy Rhythm Deck!
	var deck_w := minf(sr.size.x - 16.0, 392.0 if is_port else 372.0)
	var track_h := 162.0 if is_port else 156.0
	var key_h := 66.0 if is_port else 58.0
	var pad := 8.0
	var deck_h := track_h + key_h + pad * 2.0 + 18.0
	var deck_x := vsz.x * 0.5 - deck_w * 0.5
	var deck_y := sr.end.y - deck_h - (2.0 if is_port else 6.0)
	var deck_r := Rect2(deck_x, deck_y, deck_w, deck_h)

	if judge_timer > 0.0 and not judge_text.is_empty():
		var j_sc := 1.0 + judge_pop * 0.22
		var j_r := Rect2(vsz.x * 0.5 - 92.0 * j_sc, deck_y - 38.0, 184.0 * j_sc, 32.0)
		ui.call("_draw_pill", j_r, Color(col_cream, clampf(judge_timer * 2.2, 0.0, 0.96)), judge_col, 2, 16)
		ui.call("_txt", judge_text, Vector2(j_r.get_center().x, j_r.position.y + 22.0), 15, col_ink if judge_col == Color("b697b8") else judge_col.darkened(0.28), 1, title_font)

	var beat_pulse := 0.5 + 0.5 * cos(fmod(song_t, beat_sec) / beat_sec * TAU)
	ui.call("_draw_pill", deck_r, Color(0.14, 0.06, 0.18, 0.78), col_gold if showtime_t > 0.0 else col_pink.lerp(Color.WHITE, beat_pulse * 0.35), 3, 20)

	# 8-Beat Audition Bar Progress LEDs along top of deck
	var bar_dot_y := deck_y + 10.0
	var cur_beat := int(floorf(fmod(song_t, bar_len) / beat_sec)) % 8
	for bi in 8:
		var bx := deck_x + pad + (float(bi) + 0.5) * ((deck_w - pad * 2.0) / 8.0)
		var lit := bi == cur_beat
		ui.draw_circle(Vector2(bx, bar_dot_y), 4.5 if lit else 3.0, col_gold if lit else Color(1.0, 0.85, 0.95, 0.28))

	var inner_x := deck_x + pad
	var inner_w := deck_w - pad * 2.0
	var lane_gap := 6.0
	var lane_w := (inner_w - lane_gap * 3.0) / 4.0
	var track_top := deck_y + 20.0
	var judge_y := track_top + track_h
	var px_per_sec := track_h / LOOKAHEAD

	# Draw 4 lanes + receptor rings
	for li in 4:
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var l_col: Color = LANE_COLS[li]
		var fl := float(lane_flash[li])
		ui.draw_rect(Rect2(lx, track_top, lane_w, track_h), Color(l_col, 0.10 + fl * 0.28))
		ui.draw_rect(Rect2(lx, track_top, lane_w, track_h), Color(Color.WHITE, 0.14), false, 1.0)
		var rc_center := Vector2(lx + lane_w * 0.5, judge_y - 10.0)
		ui.draw_circle(rc_center, 15.0 + fl * 4.0, Color(l_col, 0.22 + fl * 0.45))
		ui.draw_arc(rc_center, 15.0 + fl * 3.0, 0.0, TAU, 20, Color.WHITE if fl > 0.2 else l_col, 2.2, true)
		ui.call("_txt", LANE_DIRS[li], rc_center + Vector2(0.0, 5.0), 14, Color(Color.WHITE, 0.65 + fl * 0.35), 1, title_font)

	ui.draw_line(Vector2(inner_x, judge_y - 10.0), Vector2(inner_x + inner_w, judge_y - 10.0), Color(1.0, 0.96, 0.85, 0.88), 2.8, true)

	# Draw falling candy-gem directional notes kept consistently lane-colored!
	for n in notes:
		if bool(n["hit"]):
			continue
		var dt_hit := float(n["time"]) - song_t
		if dt_hit < -0.18 or dt_hit > LOOKAHEAD:
			continue
		var li := clampi(int(n["lane"]), 0, 3)
		var l_col: Color = LANE_COLS[li]
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var ny := (judge_y - 10.0) - dt_hit * px_per_sec
		var nh := 24.0
		var n_rect := Rect2(lx + 4.0, ny - nh * 0.5, lane_w - 8.0, nh)
		if n_rect.position.y < track_top - 4.0 or n_rect.end.y > judge_y + 12.0:
			continue
		var acc := bool(n.get("accent", false))
		var note_fg := col_ink if li == 2 else Color.WHITE
		ui.call("_draw_pill", n_rect.grow(1.5 if acc else 0.0), l_col.lightened(0.14 if acc else 0.0), col_gold if acc else Color.WHITE, 3 if acc else 2, 11)
		if note_fg == Color.WHITE:
			ui.call("_txt", LANE_DIRS[li], Vector2(n_rect.get_center().x, n_rect.position.y + 19.2), 16, Color(0.24, 0.06, 0.18, 0.45), 1, title_font)
		ui.call("_txt", LANE_DIRS[li], Vector2(n_rect.get_center().x, n_rect.position.y + 18.0), 16, note_fg, 1, title_font)

	# Draw expanding hit ripple shockwaves & floating +score chips
	for rp in hit_ripples:
		var rli := int(rp["lane"])
		var rt := float(rp["t"])
		var rcol: Color = rp["col"]
		var r_a := clampf(1.0 - rt, 0.0, 1.0)
		var rx := inner_x + float(rli) * (lane_w + lane_gap) + lane_w * 0.5
		var ry := judge_y - 10.0
		ui.draw_arc(Vector2(rx, ry), 16.0 + rt * 28.0, 0.0, TAU, 24, Color(rcol, r_a * 0.90), 2.8, true)
		ui.call("_txt", "+%d" % int(rp["pts"]), Vector2(rx, ry - 18.0 - rt * 28.0), 12, Color(Color.WHITE, r_a), 1, title_font)

	# Draw 4 tactile chunky bottom candy keys
	var key_y := judge_y + 8.0
	for li in 4:
		var lx := inner_x + float(li) * (lane_w + lane_gap)
		var l_col: Color = LANE_COLS[li]
		var kp := float(key_press[li])
		var kr := Rect2(lx, key_y + kp * 3.0, lane_w, key_h - kp * 3.0)
		var k_fill := l_col.lightened(0.28) if kp > 0.1 else l_col
		var key_fg := col_ink if li == 2 else Color.WHITE
		ui.call("_draw_pill", kr, k_fill, Color.WHITE, 3 if kp > 0.1 else 2, 16)
		if key_fg == Color.WHITE:
			ui.call("_txt", LANE_DIRS[li], Vector2(kr.get_center().x, kr.position.y + (35.5 if is_port else 32.5)), 26 if is_port else 23, Color(0.22, 0.06, 0.16, 0.45), 1, title_font)
		ui.call("_txt", LANE_DIRS[li], Vector2(kr.get_center().x, kr.position.y + (34.0 if is_port else 31.0)), 26 if is_port else 23, key_fg, 1, title_font)
		if not is_port:
			ui.call("_txt", LANE_KEYS[li], Vector2(kr.get_center().x, kr.end.y - 8.0), 11, col_ink if li == 2 else Color(1.0, 1.0, 1.0, 0.88), 1, ui_font)
		ui.call("_add_hit", Rect2(lx, track_top, lane_w, track_h + key_h + 10.0), "rhythm_lane", li)
