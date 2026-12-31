class_name CoreBRInventory
extends RefCounted
## Layer 1 Pure Battle Royale Tactical Loadout, Ammo, Attachments, Split-Zone Armor & Meds Rules.
## ZERO imports from games/ or engine-specific scene nodes; 100% deterministic & headless-testable.

const HELMET_MAX := [0.0, 80.0, 150.0, 230.0]
const HELMET_MIT := [0.0, 0.30, 0.42, 0.55]
const VEST_MAX := [0.0, 75.0, 100.0, 125.0]
const VEST_MIT := [0.0, 0.30, 0.42, 0.55]
const BACKPACK_CAP := [120, 180, 240, 320]
const BOMB_ORDER := ["frag", "smoke", "flash", "molotov", "c4"]
const OPTIC_ORDER := ["none", "reddot", "x4", "x8"]
const MUZZLE_ORDER := ["none", "comp", "suppressor"]

var primary_1: Dictionary = {}
var primary_2: Dictionary = {}
var sidearm: Dictionary = {}
var melee_id := "knife"
var active_slot := 1 # 1=Primary1, 2=Primary2, 3=Sidearm, 4=Melee, 5=Throwable
var active_bomb := "frag"

var ammo := {"556": 0, "762": 0, "9mm": 0, "12ga": 0, "300": 0}
var bombs := {"frag": 0, "smoke": 0, "flash": 0, "molotov": 0, "c4": 0}
var optics_owned: Array[String] = ["none"]
var muzzles_owned: Array[String] = ["none"]
var ext_mags_owned := 0

var helmet_tier := 0
var helmet_hp := 0.0
var vest_tier := 0
var vest_hp := 0.0
var backpack_tier := 0

var bandages := 0
var first_aids := 0
var medkits := 0
var energy_drinks := 0
var boost := 0.0 # 0..100 PUBG energy boost meter (passive HP regen + sprint bonus)


static func make_weapon_entry(wid: String, catalog: Dictionary, optic := "none", muzzle := "none", ext := false) -> Dictionary:
	var weapons: Dictionary = catalog.get("weapons", {})
	var cfg: Dictionary = weapons.get(wid, {})
	var cap := int(cfg.get("ext_mag_size", cfg.get("mag_size", 30))) if ext else int(cfg.get("mag_size", 30))
	var opt := optic
	if opt == "none" and cfg.has("scoped_default"):
		opt = String(cfg.get("scoped_default", "none"))
	return {
		"id": wid,
		"mag": cap,
		"optic": opt,
		"muzzle": muzzle,
		"ext_mag": ext,
	}


func reset_for_match(catalog: Dictionary) -> void:
	primary_1 = make_weapon_entry("m4a1", catalog, "reddot", "none", false)
	primary_2 = {}
	sidearm = make_weapon_entry("usp", catalog, "none", "suppressor", false)
	melee_id = "knife"
	active_slot = 1
	active_bomb = "frag"
	ammo = {"556": 90, "762": 60, "9mm": 48, "12ga": 16, "300": 10}
	bombs = {"frag": 2, "smoke": 2, "flash": 2, "molotov": 2, "c4": 1}
	optics_owned = ["none", "reddot"]
	muzzles_owned = ["none"]
	ext_mags_owned = 0
	helmet_tier = 1
	helmet_hp = HELMET_MAX[1]
	vest_tier = 1
	vest_hp = VEST_MAX[1]
	backpack_tier = 1
	bandages = 4
	first_aids = 2
	medkits = 1
	energy_drinks = 2
	boost = 0.0


func equip_slot(slot_i: int) -> bool:
	if slot_i == 1 and not primary_1.is_empty():
		active_slot = 1; return true
	if slot_i == 2 and not primary_2.is_empty():
		active_slot = 2; return true
	if slot_i == 3 and not sidearm.is_empty():
		active_slot = 3; return true
	if slot_i == 4:
		active_slot = 4; return true
	if slot_i == 5:
		active_slot = 5
		if int(bombs.get(active_bomb, 0)) <= 0:
			cycle_bomb(1)
		return true
	return false


func active_weapon_entry() -> Dictionary:
	match active_slot:
		1: return primary_1
		2: return primary_2
		3: return sidearm
		4: return {"id": melee_id, "mag": 0, "optic": "none", "muzzle": "none", "ext_mag": false}
		_: return {}


func active_weapon_id() -> String:
	if active_slot == 5:
		return active_bomb
	var e := active_weapon_entry()
	return String(e.get("id", melee_id))


func active_weapon_cfg(catalog: Dictionary) -> Dictionary:
	var weapons: Dictionary = catalog.get("weapons", {})
	var wid := active_weapon_id()
	if weapons.has(wid):
		return weapons[wid]
	return weapons.get(melee_id, {})


func mag_capacity(entry: Dictionary, catalog: Dictionary) -> int:
	if entry.is_empty():
		return 0
	var cfg: Dictionary = catalog.get("weapons", {}).get(String(entry.get("id", "")), {})
	return int(cfg.get("ext_mag_size", cfg.get("mag_size", 0))) if bool(entry.get("ext_mag", false)) else int(cfg.get("mag_size", 0))


func ammo_reserve_for(entry: Dictionary, catalog: Dictionary) -> int:
	if entry.is_empty():
		return 0
	var cfg: Dictionary = catalog.get("weapons", {}).get(String(entry.get("id", "")), {})
	var atype := String(cfg.get("ammo_type", ""))
	return int(ammo.get(atype, 0)) if not atype.is_empty() else 0


func can_fire(catalog: Dictionary) -> bool:
	if active_slot == 4:
		return true
	if active_slot == 5:
		return int(bombs.get(active_bomb, 0)) > 0
	var e := active_weapon_entry()
	if e.is_empty():
		return false
	var cap := mag_capacity(e, catalog)
	return cap <= 0 or int(e.get("mag", 0)) > 0


func consume_round() -> bool:
	var e := active_weapon_entry()
	if e.is_empty():
		return false
	var m := int(e.get("mag", 0))
	if m <= 0:
		return false
	e["mag"] = m - 1
	return true


func can_reload(catalog: Dictionary) -> bool:
	if active_slot not in [1, 2, 3]:
		return false
	var e := active_weapon_entry()
	if e.is_empty():
		return false
	var cap := mag_capacity(e, catalog)
	return cap > 0 and int(e.get("mag", 0)) < cap and ammo_reserve_for(e, catalog) > 0


func finish_reload(catalog: Dictionary) -> int:
	if not can_reload(catalog):
		return 0
	var e := active_weapon_entry()
	var cfg: Dictionary = catalog.get("weapons", {}).get(String(e.get("id", "")), {})
	var atype := String(cfg.get("ammo_type", ""))
	var cap := mag_capacity(e, catalog)
	var need := cap - int(e.get("mag", 0))
	var avail := int(ammo.get(atype, 0))
	var load_n := mini(need, avail)
	if load_n <= 0:
		return 0
	ammo[atype] = avail - load_n
	e["mag"] = int(e.get("mag", 0)) + load_n
	return load_n


func pickup_weapon(wid: String, catalog: Dictionary, optic := "none", muzzle := "none", ext := false) -> Dictionary:
	var weapons: Dictionary = catalog.get("weapons", {})
	if not weapons.has(wid):
		return {"ok": false, "slot": 0}
	var cfg: Dictionary = weapons[wid]
	var kind := String(cfg.get("slot_kind", "primary"))
	var entry := make_weapon_entry(wid, catalog, optic, muzzle, ext)
	if optic != "none" and optic not in optics_owned:
		optics_owned.append(optic)
	if muzzle != "none" and muzzle not in muzzles_owned:
		muzzles_owned.append(muzzle)
	var atype := String(cfg.get("ammo_type", ""))
	if not atype.is_empty():
		var bonus := 45 if atype in ["556", "762", "9mm"] else (12 if atype == "12ga" else 10)
		ammo[atype] = mini(360, int(ammo.get(atype, 0)) + bonus)
	if kind == "sidearm":
		sidearm = entry
		return {"ok": true, "slot": 3, "name": String(cfg.get("name", wid))}
	elif kind == "melee":
		melee_id = wid
		return {"ok": true, "slot": 4, "name": String(cfg.get("name", wid))}
	if primary_1.is_empty():
		primary_1 = entry
		active_slot = 1
		return {"ok": true, "slot": 1, "name": String(cfg.get("name", wid))}
	if primary_2.is_empty() and String(primary_1.get("id", "")) != wid:
		primary_2 = entry
		active_slot = 2
		return {"ok": true, "slot": 2, "name": String(cfg.get("name", wid))}
	if active_slot == 2:
		primary_2 = entry
		return {"ok": true, "slot": 2, "name": String(cfg.get("name", wid))}
	primary_1 = entry
	active_slot = 1
	return {"ok": true, "slot": 1, "name": String(cfg.get("name", wid))}


func cycle_optic(catalog: Dictionary) -> String:
	var e := active_weapon_entry()
	if e.is_empty() or active_slot not in [1, 2]:
		return "none"
	var cfg: Dictionary = catalog.get("weapons", {}).get(String(e.get("id", "")), {})
	var cur := String(e.get("optic", "none"))
	var allowed: Array[String] = []
	for op in OPTIC_ORDER:
		if op in optics_owned or op == String(cfg.get("scoped_default", "")):
			if op == "x8" and String(cfg.get("category", "")) not in ["sniper", "rifle"]:
				continue
			allowed.append(op)
	if allowed.is_empty():
		return "none"
	var idx := allowed.find(cur)
	var nxt := allowed[(idx + 1) % allowed.size()]
	e["optic"] = nxt
	return nxt


func cycle_muzzle() -> String:
	var e := active_weapon_entry()
	if e.is_empty() or active_slot not in [1, 2, 3]:
		return "none"
	var cur := String(e.get("muzzle", "none"))
	var allowed: Array[String] = []
	for mz in MUZZLE_ORDER:
		if mz in muzzles_owned:
			allowed.append(mz)
	if allowed.is_empty():
		return "none"
	var nxt := allowed[(allowed.find(cur) + 1) % allowed.size()]
	e["muzzle"] = nxt
	return nxt


func toggle_ext_mag(catalog: Dictionary) -> bool:
	var e := active_weapon_entry()
	if e.is_empty() or active_slot not in [1, 2, 3]:
		return false
	if bool(e.get("ext_mag", false)):
		e["ext_mag"] = false
		var cap := mag_capacity(e, catalog)
		e["mag"] = mini(int(e.get("mag", 0)), cap)
		return false
	if ext_mags_owned <= 0:
		return false
	e["ext_mag"] = true
	return true


func cycle_bomb(dir := 1) -> String:
	var cur_i := BOMB_ORDER.find(active_bomb)
	if cur_i < 0:
		cur_i = 0
	for step in range(1, BOMB_ORDER.size() + 1):
		var cand: String = BOMB_ORDER[posmod(cur_i + step * dir, BOMB_ORDER.size())]
		if int(bombs.get(cand, 0)) > 0:
			active_bomb = cand
			return active_bomb
	return active_bomb


func consume_bomb(kind: String) -> bool:
	var c := int(bombs.get(kind, 0))
	if c <= 0:
		return false
	bombs[kind] = c - 1
	if bombs[kind] <= 0 and active_bomb == kind:
		cycle_bomb(1)
	return true


func equip_armor(kind: String, tier: int) -> bool:
	var t := clampi(tier, 1, 3)
	match kind:
		"helmet":
			if t > helmet_tier or (t == helmet_tier and helmet_hp < HELMET_MAX[t] * 0.85):
				helmet_tier = t; helmet_hp = HELMET_MAX[t]; return true
		"vest":
			if t > vest_tier or (t == vest_tier and vest_hp < VEST_MAX[t] * 0.85):
				vest_tier = t; vest_hp = VEST_MAX[t]; return true
		"backpack":
			if t > backpack_tier:
				backpack_tier = t; return true
	return false


func absorb_hit(raw_dmg: float, is_headshot: bool) -> Dictionary:
	## Split-zone PUBG ballistic mitigation: helmet protects headshots, vest protects torso/limbs.
	var hp_dmg := raw_dmg
	var absorbed := 0.0
	var broke_helmet := false
	var broke_vest := false
	if is_headshot and helmet_tier > 0 and helmet_hp > 0.0:
		var mit: float = HELMET_MIT[helmet_tier]
		var want_abs := raw_dmg * mit
		absorbed = minf(helmet_hp, want_abs)
		helmet_hp = maxf(0.0, helmet_hp - absorbed)
		hp_dmg = maxf(0.0, raw_dmg - absorbed)
		if helmet_hp <= 0.01:
			helmet_tier = 0; helmet_hp = 0.0; broke_helmet = true
	elif not is_headshot and vest_tier > 0 and vest_hp > 0.0:
		var mit: float = VEST_MIT[vest_tier]
		var want_abs := raw_dmg * mit
		absorbed = minf(vest_hp, want_abs)
		vest_hp = maxf(0.0, vest_hp - absorbed)
		hp_dmg = maxf(0.0, raw_dmg - absorbed)
		if vest_hp <= 0.01:
			vest_tier = 0; vest_hp = 0.0; broke_vest = true
	return {
		"hp_dmg": hp_dmg,
		"absorbed": absorbed,
		"broke_helmet": broke_helmet,
		"broke_vest": broke_vest,
	}


func armor_shield_total() -> float:
	return vest_hp + helmet_hp * 0.5


func armor_shield_max() -> float:
	var vm: float = VEST_MAX[clampi(vest_tier, 0, 3)]
	var hm: float = HELMET_MAX[clampi(helmet_tier, 0, 3)] * 0.5
	return maxf(75.0, vm + hm)


func grant_crate_loot(tier: int, rng: RandomNumberGenerator, catalog: Dictionary) -> Array[String]:
	## Deterministic PUBG supply crate / air-drop gear progression (Lv1 -> Lv2 -> Lv3 full tactical kit!)
	var gained: Array[String] = []
	var tgt_t := clampi(tier + 1, 1, 3)
	if equip_armor("helmet", tgt_t): gained.append("三级头" if tgt_t == 3 else ("二级头" if tgt_t == 2 else "一级头"))
	if equip_armor("vest", tgt_t): gained.append("三级甲" if tgt_t == 3 else ("二级甲" if tgt_t == 2 else "一级甲"))
	if equip_armor("backpack", tgt_t): gained.append("三级包" if tgt_t == 3 else ("二级包" if tgt_t == 2 else "一级包"))
	if tier == 0:
		var pool0 := ["mp9", "shotgun", "ak47", "m4a1"]
		var w0: String = pool0[rng.randi() % pool0.size()]
		var r0 := pickup_weapon(w0, catalog, "reddot")
		if bool(r0.ok): gained.append(String(r0.name))
		bandages = mini(12, bandages + 3)
		energy_drinks = mini(6, energy_drinks + 1)
		bombs["frag"] = mini(6, int(bombs.frag) + 1)
		bombs["molotov"] = mini(5, int(bombs.molotov) + 1)
	elif tier == 1:
		var pool1 := ["ak47", "m4a1", "shotgun", "deagle"]
		var w1: String = pool1[rng.randi() % pool1.size()]
		if "x4" not in optics_owned: optics_owned.append("x4")
		if "comp" not in muzzles_owned: muzzles_owned.append("comp")
		ext_mags_owned = mini(4, ext_mags_owned + 1)
		var r1 := pickup_weapon(w1, catalog, "x4", "comp", true)
		if bool(r1.ok): gained.append(String(r1.name) + "+4倍镜")
		first_aids = mini(5, first_aids + 1)
		energy_drinks = mini(6, energy_drinks + 1)
		bombs["frag"] = mini(6, int(bombs.frag) + 1)
		bombs["smoke"] = mini(6, int(bombs.smoke) + 1)
		bombs["flash"] = mini(6, int(bombs.flash) + 1)
		bombs["molotov"] = mini(5, int(bombs.molotov) + 1)
	else:
		# Air-Drop Legendary Kit: AWM + 8x Scope + Suppressor + ExtMag + Sticky C4 + Full Lv3!
		for op in ["reddot", "x4", "x8"]:
			if op not in optics_owned: optics_owned.append(op)
		for mz in ["comp", "suppressor"]:
			if mz not in muzzles_owned: muzzles_owned.append(mz)
		ext_mags_owned = mini(4, ext_mags_owned + 2)
		var r2 := pickup_weapon("awp", catalog, "x8", "suppressor", true)
		if bool(r2.ok): gained.append("AWM+8倍消音")
		if primary_1.get("id", "") == "awp" and primary_2.is_empty():
			pickup_weapon("ak47", catalog, "x4", "comp", true)
		medkits = mini(4, medkits + 1)
		energy_drinks = mini(6, energy_drinks + 2)
		bombs["frag"] = mini(6, int(bombs.frag) + 2)
		bombs["smoke"] = mini(6, int(bombs.smoke) + 2)
		bombs["molotov"] = mini(5, int(bombs.molotov) + 2)
		bombs["c4"] = mini(4, int(bombs.c4) + 2)
		gained.append("遥控C4×2")
	return gained


func tick_boost(dt: float, cur_hp: float, max_hp: float) -> float:
	if boost <= 0.01:
		return cur_hp
	boost = maxf(0.0, boost - dt * 1.45)
	var regen := (3.2 if boost >= 60.0 else 1.6) * dt
	return minf(max_hp, cur_hp + regen)
