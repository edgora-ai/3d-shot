class_name DressUpSession
extends RefCounted

## Layer 3 Persistent Saved-Look Wardrobe Slots, Style Wish Orders & State Controller Builder
## Keeps player-created outfits across sessions and drives rewarding dress-up mini-goals.

const SAVE_PATH := "user://dressup_saved_looks.json"

var saved_slots: Array[Dictionary] = [{}, {}, {}]
var wish_idx := 0
var wishes_done := 0
var persist_enabled := true
var song_bests: Dictionary = {} # song_idx_str -> {"score": int, "stars": int, "grade": String}
var _last_profile_cache: Dictionary = {}

const WISHES := [
	{"title": "兔宝心愿：去[头饰]戴皇冠或兔耳！", "reward": 4, "rule": "crown_or_bunny"},
	{"title": "花仙心愿：穿公主/花瓣裙+[魔法屋]翅膀！", "reward": 4, "rule": "gown_wings"},
	{"title": "偶像心愿：[小可爱]双马尾+偶像/兔兔裙！", "reward": 4, "rule": "idol_twin"},
	{"title": "彩虹心愿：粉/蓝/青色系+[魔法屋]拿宝贝！", "reward": 4, "rule": "candy_prop"},
	{"title": "魔法心愿：[发与眼]换新发色+宝石瞳色！", "reward": 4, "rule": "hair_eye_dye"},
]


func load_slots(path := SAVE_PATH) -> void:
	saved_slots = [{}, {}, {}]
	if not persist_enabled or not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d := parsed as Dictionary
		wish_idx = clampi(int(d.get("wish_idx", 0)), 0, WISHES.size() - 1)
		wishes_done = maxi(0, int(d.get("wishes_done", 0)))
		var raw_slots: Variant = d.get("slots", [])
		if raw_slots is Array:
			for i in mini(3, (raw_slots as Array).size()):
				var item: Variant = (raw_slots as Array)[i]
				if item is Dictionary:
					saved_slots[i] = (item as Dictionary).duplicate(true)
		var sb: Variant = d.get("song_bests", {})
		if sb is Dictionary:
			song_bests = (sb as Dictionary).duplicate(true)
		_last_profile_cache = d.duplicate(true)


func restore_profile(catalog: DressUpCatalog, base_sel: Dictionary) -> Dictionary:
	## Restores persistent star_bank, unlocked items, pet_type & last-worn look across Day-2 launches!
	var out_sel := base_sel.duplicate(true)
	if not persist_enabled or _last_profile_cache.is_empty():
		return out_sel
	if catalog != null:
		if _last_profile_cache.has("star_bank"):
			catalog.star_bank = maxi(0, int(_last_profile_cache.get("star_bank", catalog.star_bank)))
		var u_raw: Variant = _last_profile_cache.get("unlocked", {})
		if u_raw is Dictionary:
			for uk in (u_raw as Dictionary).keys():
				if bool((u_raw as Dictionary)[uk]):
					catalog.unlocked[String(uk)] = true
		if _last_profile_cache.has("runway_theme_idx"):
			catalog.runway_theme_idx = maxi(0, int(_last_profile_cache.get("runway_theme_idx", 0)))
	var last_s: Variant = _last_profile_cache.get("last_sel", {})
	if last_s is Dictionary:
		for k in (last_s as Dictionary).keys():
			out_sel[String(k)] = int((last_s as Dictionary)[k])
	return out_sel


func saved_pet_type() -> int:
	return clampi(int(_last_profile_cache.get("pet_type", 0)), 0, 2)


func record_song_best(track_idx: int, score: int, stars: int, grade: String) -> bool:
	var k := str(track_idx)
	var prev: Dictionary = song_bests.get(k, {})
	var is_new := score > int(prev.get("score", -1))
	song_bests[k] = {
		"score": maxi(score, int(prev.get("score", 0))),
		"stars": maxi(stars, int(prev.get("stars", 0))),
		"grade": grade if is_new else String(prev.get("grade", grade)),
	}
	return is_new


func save_profile(catalog: DressUpCatalog, sel: Dictionary, pet_type := 0, path := SAVE_PATH) -> void:
	if not persist_enabled:
		return
	var payload := {
		"wish_idx": wish_idx,
		"wishes_done": wishes_done,
		"slots": saved_slots,
		"song_bests": song_bests,
		"last_sel": sel.duplicate(),
		"pet_type": pet_type,
	}
	if catalog != null:
		payload["star_bank"] = catalog.star_bank
		payload["unlocked"] = catalog.unlocked.duplicate()
		payload["runway_theme_idx"] = catalog.runway_theme_idx
	_last_profile_cache = payload.duplicate(true)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload))
	f.close()


func save_slots_to_disk(path := SAVE_PATH) -> void:
	if not persist_enabled:
		return
	var payload := _last_profile_cache.duplicate(true)
	payload["wish_idx"] = wish_idx
	payload["wishes_done"] = wishes_done
	payload["slots"] = saved_slots
	payload["song_bests"] = song_bests
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload))
	f.close()


func save_slot(slot_i: int, sel: Dictionary, label: String, path := SAVE_PATH) -> void:
	if slot_i < 0 or slot_i >= saved_slots.size():
		return
	saved_slots[slot_i] = {
		"name": label,
		"sel": sel.duplicate(),
	}
	save_slots_to_disk(path)


func has_slot(slot_i: int) -> bool:
	if slot_i < 0 or slot_i >= saved_slots.size():
		return false
	return not saved_slots[slot_i].is_empty() and saved_slots[slot_i].get("sel") is Dictionary


func get_slot_sel(slot_i: int) -> Dictionary:
	if not has_slot(slot_i):
		return {}
	return (saved_slots[slot_i]["sel"] as Dictionary).duplicate()


func current_wish() -> Dictionary:
	return WISHES[wish_idx % WISHES.size()]


func check_wish_fulfilled(sel: Dictionary) -> Dictionary:
	var w := current_wish()
	var rule := String(w.get("rule", ""))
	var matched := false
	match rule:
		"crown_or_bunny":
			matched = int(sel.get("hair_acc_idx", 0)) in [1, 2]
		"gown_wings":
			matched = int(sel.get("outfit_idx", 0)) in [0, 2] and int(sel.get("wing_idx", 0)) > 0
		"idol_twin":
			matched = int(sel.get("hairstyle_idx", 0)) == 1 and int(sel.get("outfit_idx", 0)) in [1, 3]
		"candy_prop":
			matched = int(sel.get("palette_idx", 0)) in [0, 2, 3] and int(sel.get("prop_idx", 0)) > 0
		"hair_eye_dye":
			matched = int(sel.get("hair_color_idx", 0)) > 0 and int(sel.get("eye_color_idx", 0)) > 0
	if not matched:
		return {}
	var reward := int(w.get("reward", 4))
	wish_idx = (wish_idx + 1) % WISHES.size()
	wishes_done += 1
	save_slots_to_disk()
	return {"title": String(w.get("title", "")), "reward": reward}


func describe_change(catalog: DressUpCatalog, key: String, idx: int) -> Dictionary:
	match key:
		"outfit_idx":
			if idx >= 0 and idx < catalog.outfits.size():
				var n := String(catalog.outfits[idx].get("name", ""))
				return {"toast": "换上新裙子：" + n, "col": "ff6fa5", "bubble": "这件" + n + "好美呀！", "dur": 2.0}
		"hair_acc_idx":
			if idx == 0:
				return {"toast": "摘下头饰啦~", "col": "a77bff"}
			elif idx > 0 and idx < catalog.hair_accessories.size():
				var n := String(catalog.hair_accessories[idx].get("name", ""))
				return {"toast": "戴上头饰：" + n, "col": "ffb838", "bubble": "闪亮" + n + "！✨", "dur": 1.8}
		"hairstyle_idx":
			if idx >= 0 and idx < catalog.hairstyles.size():
				return {"toast": "换上新发型：" + String(catalog.hairstyles[idx].get("name", "")), "col": "a77bff"}
		"wing_idx":
			if idx == 0:
				return {"toast": "收起背饰啦~", "col": "43cfa8"}
			elif idx > 0 and idx < catalog.back_wings.size():
				return {"toast": "背上啦：" + String(catalog.back_wings[idx].get("name", "")), "col": "43cfa8", "bubble": "我有漂亮小翅膀啦！", "dur": 1.8}
		"prop_idx":
			if idx == 0:
				return {"toast": "放好手里的小物啦~", "col": "ffb838"}
			elif idx > 0 and idx < catalog.hand_props.size():
				return {"toast": "拿好宝贝：" + String(catalog.hand_props[idx].get("name", "")), "col": "ffb838", "bubble": "看我的宝贝！", "dur": 1.8}
	return {}


func build_state_controller(m: Object) -> CoreModeStateController:
	var ctrl := CoreModeStateController.from_json_file(DressUpCatalog.STATE_MATRIX_PATH)
	var fn_in := func() -> void: m.set("in_wardrobe", true)
	var fn_out := func() -> void: m.set("in_wardrobe", false)
	var fn_rst := func() -> void:
		m.set("cam_yaw", 0.0)
		m.set("hero_yaw", 0.0)
	var fn_conf := func() -> void:
		if m.get("world") != null and m.get("avatar") != null:
			m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 1.1, "ff9ec8", 18)
			m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 1.2, "ffd86b", 14)
	var fn_vel := func() -> void:
		m.set("vel_xz", Vector2.ZERO)
		m.set("vel_y", 0.0)
	var fn_dspin := func() -> void: m.set("_double_spin_t", 0.0)
	var fn_stw := func() -> void:
		if m.get("avatar") != null: m.get("avatar")._twirl_t = 0.0
	var fn_clp := func() -> void:
		if m.get("avatar") != null: m.get("avatar").clear_poses()
	var fn_ptw := func() -> void:
		if m.get("avatar") != null: m.get("avatar").trigger_twirl()
		if m.get("world") != null and m.get("avatar") != null: m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 0.9, "ffd86b", 14)
		if m.get("audio") != null: m.get("audio").play("du_twirl")
	var fn_pwv := func() -> void:
		if m.get("avatar") != null: m.get("avatar").trigger_wave()
		if m.get("audio") != null: m.get("audio").play("du_chime")
	var fn_jmp := func() -> void:
		if m.get("world") != null and m.get("avatar") != null: m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 0.2, "ff9ec8", 10)
		if m.get("toys") != null: m.get("toys").trigger_pet_hop()
		if m.get("audio") != null: m.get("audio").play("du_jump")
	var fn_djmp := func() -> void:
		m.set("_double_spin_t", 0.45)
		if m.get("world") != null and m.get("avatar") != null: m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 0.35, "ffe278", 16)
		if m.get("audio") != null: m.get("audio").play("du_double_jump")
	var fn_twp := func() -> void:
		if m.get("avatar") != null: m.get("avatar").trigger_twirl()
		if m.get("world") != null:
			m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 0.9, "ffb8d8", 18)
			m.get("world").trigger_deer_reaction()
		if m.get("audio") != null: m.get("audio").play("du_twirl")
	var fn_lnd := func() -> void:
		if m.get("world") != null and m.get("avatar") != null: m.get("world").spawn_sparkles(m.get("avatar").position + Vector3.UP * 0.1, "b8f4d4", 6)
		if m.get("audio") != null: m.get("audio").play("du_land", -10.0)
	var hooks := {
		"open_wardrobe_cam": fn_in, "close_wardrobe_cam": fn_out, "reset_turntable": fn_rst,
		"spawn_confetti": fn_conf, "reset_velocity": fn_vel, "reset_jump_spin": fn_dspin,
		"stop_twirl": fn_stw, "clear_pose": fn_clp, "play_wardrobe_twirl": fn_ptw,
		"play_cute_wave": fn_pwv, "spawn_jump_sparkles": fn_jmp, "spawn_double_jump_rings": fn_djmp,
		"spawn_twirl_petals": fn_twp, "play_land_petals": fn_lnd,
	}
	for k in hooks.keys():
		ctrl.register_cleanup(String(k), hooks[k] as Callable)
	return ctrl
