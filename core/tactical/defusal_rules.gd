class_name CoreDefusalRules
extends RefCounted
## Layer 1 Reusable CS 5v5 Bomb Defusal Match & Round State Machine.
## ZERO game-specific imports. Tracks Freeze/Live/Planted/RoundEnd/Halftime/MatchOver,
## C4 plant/defuse/beep cadence, MR12 side swap, and win resolution.

enum Team { CT = 0, T = 1 }
enum Phase { FREEZE_BUY, LIVE, PLANTING, BOMB_PLANTED, DEFUSING, ROUND_END, HALFTIME, MATCH_OVER }

const FREEZE_DURATION := 10.0
const LIVE_DURATION := 115.0
const C4_FUSE_DURATION := 40.0
const ROUND_END_DURATION := 4.5
const HALFTIME_DURATION := 4.0
const PLANT_DURATION := 3.2
const DEFUSE_DURATION_BASE := 10.0
const DEFUSE_DURATION_KIT := 5.0

var first_to_win := 7 # MR12 quick competitive (6 rounds per half -> first to 7 wins!)
var half_rounds := 6
var round_num := 1
var phase: Phase = Phase.FREEZE_BUY
var phase_timer := FREEZE_DURATION
var ct_score := 0
var t_score := 0
var ct_loss_streak := 0
var t_loss_streak := 0
var sides_swapped := false
var player_team: int = Team.CT

var bomb_planted := false
var bomb_site := "" # "A" or "B"
var bomb_pos := Vector3.ZERO
var bomb_timer := C4_FUSE_DURATION
var bomb_beep_acc := 0.0
var bomb_beep_fired := false

var plant_progress := 0.0
var defuse_progress := 0.0
var defuse_needed := DEFUSE_DURATION_BASE

var last_winner := -1
var last_win_reason := ""
var last_objective_win := false
var last_timeout_win := false
var match_winner := -1


func reset_match(p_team: int = Team.CT, target_wins := 7) -> void:
	first_to_win = maxi(2, target_wins)
	half_rounds = maxi(1, first_to_win - 1)
	round_num = 1
	ct_score = 0
	t_score = 0
	ct_loss_streak = 1 # CS2 MR12 standard: pistol-round loser starts at 1 loss streak ($1900) to avoid 3-round eco spirals!
	t_loss_streak = 1
	sides_swapped = false
	player_team = p_team
	match_winner = -1
	start_round()


func start_round() -> void:
	phase = Phase.FREEZE_BUY
	phase_timer = FREEZE_DURATION
	bomb_planted = false
	bomb_site = ""
	bomb_pos = Vector3.ZERO
	bomb_timer = C4_FUSE_DURATION
	bomb_beep_acc = 0.0
	bomb_beep_fired = false
	plant_progress = 0.0
	defuse_progress = 0.0
	last_winner = -1
	last_win_reason = ""
	last_objective_win = false
	last_timeout_win = false


func skip_freeze() -> bool:
	if phase != Phase.FREEZE_BUY:
		return false
	phase = Phase.LIVE
	phase_timer = LIVE_DURATION
	return true


func is_live_combat() -> bool:
	return phase == Phase.LIVE or phase == Phase.PLANTING


func is_bomb_active() -> bool:
	return phase == Phase.BOMB_PLANTED or phase == Phase.DEFUSING


func phase_name() -> String:
	return String(Phase.keys()[int(phase)])


func cancel_bomb_action() -> void:
	if phase == Phase.PLANTING:
		phase = Phase.LIVE
		plant_progress = 0.0
	elif phase == Phase.DEFUSING:
		phase = Phase.BOMB_PLANTED
		defuse_progress = 0.0


func can_buy() -> bool:
	if phase == Phase.FREEZE_BUY:
		return true
	if is_live_combat() and (LIVE_DURATION - phase_timer) <= 20.0:
		return true
	return false


func buy_window_remaining() -> float:
	if phase == Phase.FREEZE_BUY:
		return phase_timer + 20.0
	if is_live_combat():
		return maxf(0.0, 20.0 - (LIVE_DURATION - phase_timer))
	return 0.0


func c4_beep_interval() -> float:
	## Classic escalating C4 beep cadence: 0.95s -> 0.45s -> 0.14s in final 5 seconds.
	if not bomb_planted:
		return 1.0
	var frac := clampf(bomb_timer / C4_FUSE_DURATION, 0.0, 1.0)
	if bomb_timer <= 5.0:
		return 0.14
	if bomb_timer <= 10.0:
		return 0.28
	return lerpf(0.32, 0.95, frac)


func step_plant(dt: float, active_hold: bool, site_name: String, pos: Vector3) -> bool:
	## Advances C4 plant hold (LIVE -> PLANTING -> BOMB_PLANTED); returns true on exact arm frame.
	if not is_live_combat() or bomb_planted:
		plant_progress = 0.0
		return false
	if not active_hold or site_name.is_empty():
		cancel_bomb_action()
		plant_progress = 0.0
		return false
	phase = Phase.PLANTING
	plant_progress = minf(PLANT_DURATION, plant_progress + dt)
	if plant_progress >= PLANT_DURATION:
		bomb_planted = true
		bomb_site = site_name
		bomb_pos = pos
		bomb_timer = C4_FUSE_DURATION
		bomb_beep_acc = 0.0
		phase = Phase.BOMB_PLANTED
		phase_timer = C4_FUSE_DURATION
		plant_progress = 0.0
		return true
	return false


func step_defuse(dt: float, active_hold: bool, has_kit: bool) -> bool:
	## Advances CT C4 defuse hold (BOMB_PLANTED -> DEFUSING -> ROUND_END); returns true on defuse frame.
	if not is_bomb_active() or not bomb_planted:
		defuse_progress = 0.0
		return false
	if not active_hold:
		cancel_bomb_action()
		defuse_progress = 0.0
		return false
	phase = Phase.DEFUSING
	defuse_needed = DEFUSE_DURATION_KIT if has_kit else DEFUSE_DURATION_BASE
	defuse_progress = minf(defuse_needed, defuse_progress + dt)
	if defuse_progress >= defuse_needed:
		defuse_progress = 0.0
		_finish_round(Team.CT, "C4 已成功拆除 · 反恐精英获胜", true)
		return true
	return false


func tick(dt: float, ct_alive: int, t_alive: int) -> Dictionary:
	## Advances timers and checks elimination / detonation / timeout transitions.
	var ev := {"phase_changed": false, "round_ended": false, "bomb_exploded": false, "beep": false, "entered_halftime": false, "halftime_swap": false, "start_next_round": false}
	bomb_beep_fired = false

	match phase:
		Phase.FREEZE_BUY:
			phase_timer -= dt
			if phase_timer <= 0.0:
				phase = Phase.LIVE
				phase_timer = LIVE_DURATION
				ev["phase_changed"] = true
		Phase.LIVE, Phase.PLANTING:
			phase_timer -= dt
			if t_alive <= 0:
				_finish_round(Team.CT, "全歼进攻方 · 反恐精英获胜", false)
				ev["round_ended"] = true
			elif ct_alive <= 0:
				_finish_round(Team.T, "全歼防守方 · 突袭方获胜", false)
				ev["round_ended"] = true
			elif phase_timer <= 0.0:
				last_timeout_win = true
				_finish_round(Team.CT, "回合时间耗尽 · 反恐精英守卫成功", false)
				ev["round_ended"] = true
		Phase.BOMB_PLANTED, Phase.DEFUSING:
			bomb_timer -= dt
			phase_timer = maxf(0.0, bomb_timer)
			bomb_beep_acc += dt
			var bi := c4_beep_interval()
			if bomb_beep_acc >= bi:
				bomb_beep_acc -= bi
				bomb_beep_fired = true
				ev["beep"] = true
			if bomb_timer <= 0.0:
				_finish_round(Team.T, "C4 引爆包点 %s · 突袭方获胜" % bomb_site, true)
				ev["bomb_exploded"] = true
				ev["round_ended"] = true
			elif ct_alive <= 0:
				_finish_round(Team.T, "防守方全灭 · 突袭方守包获胜", true)
				ev["round_ended"] = true
		Phase.ROUND_END:
			phase_timer -= dt
			if phase_timer <= 0.0:
				if ct_score >= first_to_win or t_score >= first_to_win:
					match_winner = Team.CT if ct_score >= first_to_win else Team.T
					phase = Phase.MATCH_OVER
					ev["phase_changed"] = true
				elif not sides_swapped and (ct_score + t_score) == half_rounds:
					phase = Phase.HALFTIME
					phase_timer = HALFTIME_DURATION
					ev["phase_changed"] = true
					ev["entered_halftime"] = true
				else:
					round_num += 1
					start_round()
					ev["start_next_round"] = true
		Phase.HALFTIME:
			phase_timer -= dt
			if phase_timer <= 0.0:
				sides_swapped = true
				var tmp := ct_score
				ct_score = t_score
				t_score = tmp
				player_team = Team.T if player_team == Team.CT else Team.CT
				ct_loss_streak = 1
				t_loss_streak = 1
				round_num += 1
				start_round()
				ev["halftime_swap"] = true
				ev["start_next_round"] = true
		Phase.MATCH_OVER:
			pass
	return ev


func _finish_round(winner: int, reason: String, objective_win: bool) -> void:
	last_winner = winner
	last_win_reason = reason
	last_objective_win = objective_win
	plant_progress = 0.0
	defuse_progress = 0.0
	if winner == Team.CT:
		ct_score += 1
	else:
		t_score += 1
	phase = Phase.ROUND_END
	phase_timer = ROUND_END_DURATION


func last_was_objective_win() -> bool:
	return last_objective_win
