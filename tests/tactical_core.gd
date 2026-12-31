extends SceneTree
## Headless Layer 1 Tactical Core Unit Suite (tests/tactical_core.gd)
## Directly verifies CoreTacticalBallistics, CoreTacticalEconomy, CoreDefusalRules,
## data/skywake/cs_weapons.json, and data/skywake/cs_state_matrix.json.

const BallisticsMod = preload("res://core/tactical/tactical_ballistics.gd")
const EconomyMod = preload("res://core/tactical/tactical_economy.gd")
const DefusalMod = preload("res://core/tactical/defusal_rules.gd")
const BRInvMod = preload("res://core/tactical/br_inventory_rules.gd")

var _pass := 0
var _fail := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	# 1. Load & validate CS Weapons JSON catalog
	var f := FileAccess.open("res://data/skywake/cs_weapons.json", FileAccess.READ)
	_check(f != null, "cs_weapons.json opens cleanly")
	var cat: Dictionary = JSON.parse_string(f.get_as_text()) if f else {}
	var weapons: Dictionary = cat.get("weapons", {})
	var cs_schema := CoreDataSchemas.validate_cs_weapon_catalog(cat)
	_check(bool(cs_schema.get("ok", false)), "cs_weapons.json passes CoreDataSchemas.validate_cs_weapon_catalog")
	for wid in ["knife", "usp", "glock", "deagle", "mp9", "famas", "galil", "m4a1", "ak47", "awp"]:
		_check(weapons.has(wid), "weapon catalog contains " + wid)

	# 2. Validate cs_state_matrix.json via Layer 1 CoreStateMatrix
	var sm := CoreStateMatrix.from_json_file("res://data/skywake/cs_state_matrix.json")
	_check(sm != null, "cs_state_matrix.json loads cleanly")
	var audit: Dictionary = sm.audit_completeness() if sm else {}
	_check(bool(audit.get("ok", false)), "cs_state_matrix.json passes audit_completeness")
	_check(CoreDefusalRules.Phase.keys() == Array(sm.states), "CoreDefusalRules.Phase 8 states match cs_state_matrix.json 1-to-1")

	# 3. CoreTacticalBallistics: Counter-strafe, AK 1-tap headshot through helmet, AWP 1-shot torso, smoke LOS & flash
	var ak: Dictionary = weapons["ak47"]
	var m4: Dictionary = weapons["m4a1"]
	var awp: Dictionary = weapons["awp"]
	_check(CoreTacticalBallistics.is_counter_strafed(0.0, true), "standstill is counter-strafed")
	_check(CoreTacticalBallistics.is_counter_strafed(1.1, true), "slow counter-strafe <= 1.35 m/s")
	_check(CoreTacticalBallistics.is_counter_strafed(2.4, true, true), "CS crab-walk crouch move <= 2.75 m/s stays accurate")
	_check(not CoreTacticalBallistics.is_counter_strafed(5.2, true), "full run is NOT counter-strafed")
	_check(not CoreTacticalBallistics.is_counter_strafed(0.0, false), "airborne is NOT counter-strafed")

	var sp_still := CoreTacticalBallistics.compute_spread_rad(ak, 0.0, true, false, 0, 0.0)
	var sp_run := CoreTacticalBallistics.compute_spread_rad(ak, 5.3, true, false, 0, 0.0)
	var sp_air := CoreTacticalBallistics.compute_spread_rad(ak, 0.0, false, false, 0, 0.0)
	_check(sp_run > sp_still * 8.0, "running AK spread >> standstill spread")
	_check(sp_air > sp_run, "airborne AK spread > running spread")
	for gun_id in ["usp", "deagle", "mp9", "m4a1", "ak47", "awp"]:
		var s0 := CoreTacticalBallistics.spray_offset_deg(weapons[gun_id], 0)
		_check(s0.is_zero_approx(), "%s first-shot spray offset is strictly (0,0) (got %s)" % [gun_id, str(s0)])
	_check(CoreTacticalBallistics.spray_offset_deg(ak, 5).y > CoreTacticalBallistics.spray_offset_deg(ak, 0).y, "AK spray climbs vertically")

	var ak_hs := CoreTacticalBallistics.compute_damage(ak, CoreTacticalBallistics.HIT_HEAD, 15.0, 100.0, true)
	_check(float(ak_hs.hp_damage) >= 100.0, "AK-47 1-taps helmeted head at 15m (got %.1f)" % float(ak_hs.hp_damage))
	var m4_hs := CoreTacticalBallistics.compute_damage(m4, CoreTacticalBallistics.HIT_HEAD, 15.0, 100.0, true)
	_check(float(m4_hs.hp_damage) < 100.0 and float(m4_hs.hp_damage) > 80.0, "M4A1-S helmeted headshot deals 80..99 dmg (got %.1f)" % float(m4_hs.hp_damage))
	var awp_chest := CoreTacticalBallistics.compute_damage(awp, CoreTacticalBallistics.HIT_CHEST, 35.0, 100.0, true)
	_check(float(awp_chest.hp_damage) >= 100.0, "AWP 1-shots armored chest at 35m (got %.1f)" % float(awp_chest.hp_damage))

	var smokes := [{"pos": Vector3(0.0, 0.0, 10.0), "radius": 4.4, "life": 10.0}]
	_check(CoreTacticalBallistics.ray_blocked_by_smoke(Vector3(0, 1.5, 0), Vector3(0, 1.5, 20), smokes), "ray through smoke is blocked")
	_check(not CoreTacticalBallistics.ray_blocked_by_smoke(Vector3(12, 1.5, 0), Vector3(12, 1.5, 20), smokes), "ray outside smoke is clear")
	var fl_front := CoreTacticalBallistics.flash_intensity(Vector3(0, 1.5, -8), Vector3(0, 1.5, 0), Vector3(0, 0, -1), true)
	var fl_back := CoreTacticalBallistics.flash_intensity(Vector3(0, 1.5, 8), Vector3(0, 1.5, 0), Vector3(0, 0, -1), true)
	_check(fl_front > 0.7 and fl_back < 0.3, "flashbang blinds facing viewer strongly and turned-away weakly")

	# 4. CoreTacticalEconomy: Pistol round $800, loss streaks, plant bonus, purchase validation, halftime reset
	var w_ct := CoreTacticalEconomy.make_wallet(CoreDefusalRules.Team.CT)
	var w_t := CoreTacticalEconomy.make_wallet(CoreDefusalRules.Team.T)
	_check(int(w_ct.money) == 800, "pistol round starts with $800")
	_check(CoreTacticalEconomy.buy_item(w_ct, "kevlar", cat, true).ok, "CT can buy $650 Kevlar on pistol round")
	_check(not CoreTacticalEconomy.buy_item(w_ct, "knife", cat, true).ok, "buy_item rejects slot-3 knife cleanly")
	var w_rep := CoreTacticalEconomy.make_wallet(CoreDefusalRules.Team.CT, 3000)
	w_rep["armor"] = 100.0; w_rep["helmet"] = false
	var rep1 := CoreTacticalEconomy.buy_item(w_rep, "kevlar_helmet", cat, true)
	_check(rep1.ok and int(rep1.cost) == 350, "helmet upgrade with 100 Kevlar costs $350 (got %d)" % int(rep1.cost))
	w_rep["armor"] = 60.0; w_rep["helmet"] = true
	var rep2 := CoreTacticalEconomy.buy_item(w_rep, "kevlar_helmet", cat, true)
	_check(rep2.ok and int(rep2.cost) == 650, "damaged armor repair with helmet costs $650 (got %d)" % int(rep2.cost))
	_check(not CoreTacticalEconomy.buy_item(w_ct, "m4a1", cat, true).ok, "CT cannot afford M4A1 with $150 left")
	_check(not CoreTacticalEconomy.buy_item(w_rep, "ak47", cat, true).ok, "CT faction lock rejects AK-47 purchase")
	_check(not CoreTacticalEconomy.buy_item(w_t, "defuse_kit", cat, false).ok, "T cannot buy CT Defuse Kit")
	var w_t_rich := CoreTacticalEconomy.make_wallet(CoreDefusalRules.Team.T, 5000)
	_check(CoreTacticalEconomy.buy_item(w_t_rich, "ak47", cat, false).ok and CoreTacticalEconomy.buy_item(w_t_rich, "molotov", cat, false).ok and int(w_t_rich.molo) == 1, "T buys AK-47 + Molotov cleanly")
	_check(not CoreTacticalEconomy.buy_item(w_t_rich, "m4a1", cat, false).ok, "T faction lock rejects M4A1-S purchase")
	var st := CoreTacticalEconomy.award_round_result([w_ct, w_t], CoreDefusalRules.Team.CT, true, true, CoreDefusalRules.Team.T, 0, 0)
	_check(int(w_ct.money) == 150 + 3500, "CT receives $3500 defuse win reward")
	_check(int(w_t.money) == 800 + 1400 + 800, "T receives $1400 loss + $800 plant bonus")
	_check(int(st.t_loss_streak) == 1, "T loss streak increments to 1")
	CoreTacticalEconomy.reset_for_halftime(w_ct, CoreDefusalRules.Team.T)
	_check(int(w_ct.money) == 800 and String(w_ct.primary).is_empty(), "halftime resets wallet to $800 pistol")

	# 5. CoreDefusalRules: Freeze -> Live -> Plant -> Beep -> Defuse -> Halftime Swap -> Match Win
	var r := CoreDefusalRules.new()
	r.reset_match(CoreDefusalRules.Team.CT, 3) # short 2-round half -> first to 3 wins
	_check(r.phase == CoreDefusalRules.Phase.FREEZE_BUY, "match starts in FREEZE_BUY")
	_check(r.skip_freeze() and r.phase == CoreDefusalRules.Phase.LIVE, "skip_freeze enters LIVE")
	_check(not r.step_plant(2.0, true, "A", Vector3.ZERO) and r.phase == CoreDefusalRules.Phase.PLANTING, "2.0s plant hold enters PLANTING phase")
	r.cancel_bomb_action()
	_check(r.phase == CoreDefusalRules.Phase.LIVE and r.plant_progress == 0.0, "cancel_bomb_action returns PLANTING to LIVE with 0 progress")
	_check(not r.step_plant(2.0, true, "A", Vector3.ZERO) and r.phase == CoreDefusalRules.Phase.PLANTING, "resumed 2.0s plant hold re-enters PLANTING")
	_check(r.step_plant(1.5, true, "A", Vector3.ZERO) and r.bomb_planted and r.phase == CoreDefusalRules.Phase.BOMB_PLANTED, "3.2s plant arms C4")
	var ev_b := r.tick(1.0, 5, 5)
	_check(bool(ev_b.beep), "planted C4 emits audible beep")
	_check(not r.step_defuse(2.0, true, true) and r.phase == CoreDefusalRules.Phase.DEFUSING, "partial defuse enters DEFUSING phase")
	r.cancel_bomb_action()
	_check(r.phase == CoreDefusalRules.Phase.BOMB_PLANTED and r.defuse_progress == 0.0, "cancel_bomb_action returns DEFUSING to BOMB_PLANTED")
	_check(r.step_defuse(5.1, true, true) and r.ct_score == 1 and r.phase == CoreDefusalRules.Phase.ROUND_END, "CT defuses C4 in 5s with kit and scores")
	_check(r.last_was_objective_win() and r.defuse_progress == 0.0 and r.plant_progress == 0.0, "defuse sets objective_win=true and clears progress")
	var ev_n := r.tick(5.0, 5, 5)
	_check(bool(ev_n.start_next_round) and r.round_num == 2, "round end advances to round 2")
	r.skip_freeze()
	var ev_elim := r.tick(0.1, 5, 0) # CT wins round 2 -> 2-0 -> enters HALFTIME
	_check(bool(ev_elim.round_ended) and r.ct_score == 2 and not r.last_was_objective_win(), "T elimination awards CT round 2 with objective_win=false")
	r.tick(5.0, 5, 0)
	_check(r.phase == CoreDefusalRules.Phase.HALFTIME, "2 rounds triggers HALFTIME")
	var ev_ht := r.tick(4.5, 5, 5)
	_check(bool(ev_ht.halftime_swap) and r.sides_swapped and r.t_score == 2 and r.player_team == CoreDefusalRules.Team.T, "halftime swaps scores & player side")

	# 6. CoreBRInventory (Battle Royale V3 PUBG Inventory, Attachments, 5 Bombs & Split-Zone Armor)
	var brf := FileAccess.open("res://data/skywake/br_weapons.json", FileAccess.READ)
	_check(brf != null, "br_weapons.json opens cleanly")
	var brcat: Dictionary = JSON.parse_string(brf.get_as_text()) if brf else {}
	for bwid in ["ak47", "m4a1", "mp9", "shotgun", "awp", "deagle", "usp", "knife"]:
		_check((brcat.get("weapons", {}) as Dictionary).has(bwid), "br_weapons.json contains " + bwid)
	for btid in ["frag", "smoke", "flash", "molotov", "c4"]:
		_check((brcat.get("throwables", {}) as Dictionary).has(btid), "br_weapons.json contains bomb " + btid)
	var bi := CoreBRInventory.new()
	bi.reset_for_match(brcat)
	_check(bi.active_weapon_id() == "m4a1" and bi.helmet_tier == 1 and bi.vest_tier == 1 and bi.backpack_tier == 1, "BR inventory starts with M416 + Lv1 Helmet/Vest/Backpack")
	_check(bi.consume_round() and int(bi.primary_1.mag) == 29, "firing M416 consumes 1 round cleanly")
	var loaded_n := bi.finish_reload(brcat)
	_check(loaded_n == 1 and int(bi.primary_1.mag) == 30 and int(bi.ammo["556"]) == 89, "BR reload conserves reserve ammo accurately")
	var pk2 := bi.pickup_weapon("awp", brcat, "x8", "suppressor", true)
	_check(bool(pk2.ok) and int(pk2.slot) == 2 and String(bi.primary_2.id) == "awp" and int(bi.primary_2.mag) == 7, "picking up AWM+ExtMag populates Primary 2 with 7-round mag")
	_check(bi.equip_slot(2) and bi.active_weapon_id() == "awp", "equip_slot(2) switches cleanly to AWM")
	var nxt_op := bi.cycle_optic(brcat)
	_check(nxt_op in CoreBRInventory.OPTIC_ORDER, "cycle_optic switches among owned optics cleanly")
	_check(bi.equip_armor("helmet", 3) and bi.equip_armor("vest", 3) and bi.equip_armor("backpack", 3), "Lv3 Helmet/Vest/Backpack upgrade cleanly")
	var hs_hit := bi.absorb_hit(100.0, true)
	_check(absf(float(hs_hit.absorbed) - 55.0) < 0.1 and absf(float(hs_hit.hp_dmg) - 45.0) < 0.1 and absf(bi.vest_hp - 125.0) < 0.1, "Lv3 Helmet absorbs 55% headshot damage without touching Vest")
	var bd_hit := bi.absorb_hit(100.0, false)
	_check(absf(float(bd_hit.absorbed) - 55.0) < 0.1 and absf(bi.vest_hp - 70.0) < 0.1, "Lv3 Vest absorbs 55% torso damage independently of Helmet")
	var br_rng := RandomNumberGenerator.new(); br_rng.seed = 99
	var drop_gained := bi.grant_crate_loot(2, br_rng, brcat)
	_check(not drop_gained.is_empty() and "x8" in bi.optics_owned and "suppressor" in bi.muzzles_owned and int(bi.bombs["c4"]) >= 2, "Air-Drop crate grants 8x scope, suppressor, Lv3 gear & C4")

	print("TACTICAL_CORE %d/%d checks passed; failures=%d" % [_pass, _pass + _fail, _fail])
	quit(0 if _fail == 0 else 1)
