class_name CoreTacticalEconomy
extends RefCounted
## Layer 1 Reusable CS-Style Round Economy & Loadout Purchase Engine.
## ZERO game-specific imports. Pure deterministic ledger validated by headless tests.

const START_MONEY := 800
const MAX_MONEY := 16000
const WIN_ELIM_REWARD := 3250
const WIN_OBJECTIVE_REWARD := 3500
const BOMB_PLANT_BONUS := 800
const MAX_TOTAL_UTILITY := 4
const LOSS_BONUS_TABLE := [1400, 1900, 2400, 2900, 3400]


static func make_wallet(team: int, start_money := START_MONEY) -> Dictionary:
	return {
		"team": team,
		"money": clampi(start_money, 0, MAX_MONEY),
		"primary": "",
		"secondary": "usp" if team == 0 else "glock",
		"armor": 0.0,
		"helmet": false,
		"defuse_kit": false,
		"he": 0,
		"flash": 0,
		"smoke": 0,
		"molo": 0,
	}


static func loss_bonus_for_streak(streak: int) -> int:
	var idx := clampi(streak - 1, 0, LOSS_BONUS_TABLE.size() - 1)
	return int(LOSS_BONUS_TABLE[idx])


static func add_money(wallet: Dictionary, delta: int) -> int:
	wallet["money"] = clampi(int(wallet.get("money", 0)) + delta, 0, MAX_MONEY)
	return int(wallet["money"])


static func award_kill(wallet: Dictionary, weapon_cfg: Dictionary) -> int:
	var reward := int(weapon_cfg.get("kill_reward", 300))
	return add_money(wallet, reward)


static func award_plant(wallet: Dictionary) -> int:
	return add_money(wallet, 300)


static func award_defuse(wallet: Dictionary) -> int:
	return add_money(wallet, 300)


static func total_utility_count(wallet: Dictionary) -> int:
	return int(wallet.get("he", 0)) + int(wallet.get("flash", 0)) + int(wallet.get("smoke", 0)) + int(wallet.get("molo", 0))


static func award_round_result(
	wallets: Array,
	winning_team: int,
	objective_win: bool,
	bomb_planted: bool,
	t_team_id: int,
	ct_loss_streak: int,
	t_loss_streak: int,
	timeout_loss := false
) -> Dictionary:
	## Updates team loss streaks and pays every wallet according to authentic CS economy rules (including T save $0 on timeout!).
	var next_ct_streak := maxi(0, ct_loss_streak - 1) if winning_team != t_team_id else mini(5, ct_loss_streak + 1)
	var next_t_streak := maxi(0, t_loss_streak - 1) if winning_team == t_team_id else mini(5, t_loss_streak + 1)
	var win_pay := WIN_OBJECTIVE_REWARD if objective_win else WIN_ELIM_REWARD
	for w in wallets:
		var team := int(w.get("team", 0))
		if team == winning_team:
			add_money(w, win_pay)
		else:
			if timeout_loss and team == t_team_id and bool(w.get("alive_at_end", false)):
				continue # Authentic CS anti-save rule: surviving T on time expiration gets $0!
			var ls := next_t_streak if team == t_team_id else next_ct_streak
			var pay := loss_bonus_for_streak(maxi(1, ls))
			if team == t_team_id and bomb_planted:
				pay += BOMB_PLANT_BONUS
			add_money(w, pay)
	return {
		"ct_loss_streak": next_ct_streak,
		"t_loss_streak": next_t_streak,
	}


static func reset_for_halftime(wallet: Dictionary, new_team: int) -> void:
	wallet["team"] = new_team
	wallet["money"] = START_MONEY
	wallet["primary"] = ""
	wallet["secondary"] = "usp" if new_team == 0 else "glock"
	wallet["armor"] = 0.0
	wallet["helmet"] = false
	wallet["defuse_kit"] = false
	wallet["he"] = 0
	wallet["flash"] = 0
	wallet["smoke"] = 0
	wallet["molo"] = 0


static func reset_on_death(wallet: Dictionary) -> void:
	wallet["primary"] = ""
	wallet["secondary"] = "usp" if int(wallet.get("team", 0)) == 0 else "glock"
	wallet["armor"] = 0.0
	wallet["helmet"] = false
	wallet["defuse_kit"] = false
	wallet["he"] = 0
	wallet["flash"] = 0
	wallet["smoke"] = 0
	wallet["molo"] = 0


static func buy_item(wallet: Dictionary, item_id: String, catalog: Dictionary, is_ct: bool) -> Dictionary:
	## Validates and applies a weapon, gear, or utility purchase. Returns {ok, reason, cost}.
	var money := int(wallet.get("money", 0))
	var weapons: Dictionary = catalog.get("weapons", {})
	var gear: Dictionary = catalog.get("gear", {})
	var util: Dictionary = catalog.get("utility", {})

	if weapons.has(item_id):
		var wcfg: Dictionary = weapons[item_id]
		var req_team := String(wcfg.get("team", ""))
		if req_team == "ct" and not is_ct:
			return {"ok": false, "reason": "仅防守方(CT)可购此枪", "cost": 0}
		if req_team == "t" and is_ct:
			return {"ok": false, "reason": "仅进攻方(T)可购此枪", "cost": 0}
		var slot := int(wcfg.get("slot", 1))
		var cost := int(wcfg.get("price", 0))
		if slot not in [1, 2]:
			return {"ok": false, "reason": "基础近战武器无需购买", "cost": 0}
		if slot == 1 and String(wallet.get("primary", "")) == item_id:
			return {"ok": false, "reason": "已装备该主武器", "cost": 0}
		if slot == 2 and String(wallet.get("secondary", "")) == item_id:
			return {"ok": false, "reason": "已装备该副武器", "cost": 0}
		if money < cost:
			return {"ok": false, "reason": "资金不足 ($%d)" % cost, "cost": 0}
		wallet["money"] = money - cost
		if slot == 1:
			wallet["primary"] = item_id
		elif slot == 2:
			wallet["secondary"] = item_id
		return {"ok": true, "reason": "购入 " + String(wcfg.get("name", item_id)), "cost": cost}

	if gear.has(item_id):
		var gcfg: Dictionary = gear[item_id]
		var cost := int(gcfg.get("price", 0))
		if item_id == "defuse_kit":
			if not is_ct:
				return {"ok": false, "reason": "仅防守方(CT)可购买拆弹器", "cost": 0}
			if bool(wallet.get("defuse_kit", false)):
				return {"ok": false, "reason": "已持有拆弹器", "cost": 0}
			if money < cost:
				return {"ok": false, "reason": "资金不足 ($%d)" % cost, "cost": 0}
			wallet["money"] = money - cost
			wallet["defuse_kit"] = true
			return {"ok": true, "reason": "购入拆弹器", "cost": cost}
		if item_id == "kevlar":
			if float(wallet.get("armor", 0.0)) >= 99.5:
				return {"ok": false, "reason": "防弹衣已满", "cost": 0}
			if money < cost:
				return {"ok": false, "reason": "资金不足 ($%d)" % cost, "cost": 0}
			wallet["money"] = money - cost
			wallet["armor"] = 100.0
			return {"ok": true, "reason": "购入防弹衣", "cost": cost}
		if item_id == "kevlar_helmet":
			var has_full_kev := float(wallet.get("armor", 0.0)) >= 99.5
			var has_helm := bool(wallet.get("helmet", false))
			if has_full_kev and has_helm:
				return {"ok": false, "reason": "全甲已满", "cost": 0}
			var eff_cost := 350 if has_full_kev else (650 if has_helm else cost)
			if money < eff_cost:
				return {"ok": false, "reason": "资金不足 ($%d)" % eff_cost, "cost": 0}
			wallet["money"] = money - eff_cost
			wallet["armor"] = 100.0
			wallet["helmet"] = true
			return {"ok": true, "reason": "购入全甲+头盔", "cost": eff_cost}

	if util.has(item_id):
		var ucfg: Dictionary = util[item_id]
		var req_t := String(ucfg.get("team", ""))
		if req_t == "ct" and not is_ct:
			return {"ok": false, "reason": "仅防守方(CT)可购燃烧弹", "cost": 0}
		if req_t == "t" and is_ct:
			return {"ok": false, "reason": "仅进攻方(T)可购燃烧瓶", "cost": 0}
		var cost := int(ucfg.get("price", 0))
		var cap := int(ucfg.get("max", 1))
		var wkey := String(ucfg.get("wallet_key", item_id))
		var cur := int(wallet.get(wkey, 0))
		if cur >= cap:
			return {"ok": false, "reason": "携带已达上限", "cost": 0}
		if total_utility_count(wallet) >= MAX_TOTAL_UTILITY:
			return {"ok": false, "reason": "投掷物总数已满 (最多4枚)", "cost": 0}
		if money < cost:
			return {"ok": false, "reason": "资金不足 ($%d)" % cost, "cost": 0}
		wallet["money"] = money - cost
		wallet[wkey] = cur + 1
		return {"ok": true, "reason": "购入 " + String(ucfg.get("name", item_id)), "cost": cost}

	return {"ok": false, "reason": "未知军械", "cost": 0}


static func ai_autobuy(wallet: Dictionary, catalog: Dictionary, is_ct: bool, prefer_awp := false) -> Array[String]:
	## Authentic tactical bot buy strategy: upgrades surviving MP9/FAMAS/Galil into full rifles/AWP + buys utility!
	var bought: Array[String] = []
	var m := int(wallet.get("money", 0))
	var cur_p := String(wallet.get("primary", ""))
	var is_eco_gun := cur_p.is_empty() or cur_p in ["mp9", "famas", "galil"]
	if m >= 5800 and prefer_awp and cur_p != "awp":
		if buy_item(wallet, "kevlar_helmet", catalog, is_ct).ok: bought.append("kevlar_helmet")
		if buy_item(wallet, "awp", catalog, is_ct).ok: bought.append("awp")
	elif m >= 3900 and is_eco_gun:
		if buy_item(wallet, "kevlar_helmet", catalog, is_ct).ok: bought.append("kevlar_helmet")
		var rifle := "m4a1" if is_ct else "ak47"
		if buy_item(wallet, rifle, catalog, is_ct).ok: bought.append(rifle)
	elif m >= 2850 and cur_p.is_empty():
		if buy_item(wallet, "kevlar", catalog, is_ct).ok: bought.append("kevlar")
		var budget_r := "famas" if is_ct else "galil"
		if buy_item(wallet, budget_r, catalog, is_ct).ok: bought.append(budget_r)
	elif m >= 2100 and cur_p.is_empty():
		if buy_item(wallet, "kevlar", catalog, is_ct).ok: bought.append("kevlar")
		if buy_item(wallet, "mp9", catalog, is_ct).ok: bought.append("mp9")
	elif m >= 800 and float(wallet.get("armor", 0.0)) < 50.0:
		if buy_item(wallet, "kevlar", catalog, is_ct).ok: bought.append("kevlar")
	# Always top off helmet/armor if carrying a primary and flush with cash!
	if not String(wallet.get("primary", "")).is_empty() and int(wallet.get("money", 0)) >= 1200:
		if buy_item(wallet, "kevlar_helmet", catalog, is_ct).ok: bought.append("kevlar_helmet")
	if is_ct and not bool(wallet.get("defuse_kit", false)) and int(wallet.get("money", 0)) >= 900:
		if buy_item(wallet, "defuse_kit", catalog, is_ct).ok: bought.append("defuse_kit")
	# Equip tactical smoke & flashbang on full-buy rounds so bots execute real site utility!
	if not String(wallet.get("primary", "")).is_empty() and int(wallet.get("money", 0)) >= 700:
		if int(wallet.get("smoke", 0)) == 0 and buy_item(wallet, "smoke", catalog, is_ct).ok: bought.append("smoke")
		if int(wallet.get("flash", 0)) == 0 and int(wallet.get("money", 0)) >= 400 and buy_item(wallet, "flash", catalog, is_ct).ok: bought.append("flash")
	return bought
