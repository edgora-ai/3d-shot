class_name DressUpCatalog
extends RefCounted

## Layer 3 Wardrobe & Asset Catalog for Starlight Dress-Up.
## Validates asset_manifest.json, reaction_matrix.json, and wardrobe_catalog.json
## through Layer 1 CoreDataSchemas.

const MANIFEST_PATH := "res://data/dress_up/asset_manifest.json"
const REACTION_PATH := "res://data/dress_up/reaction_matrix.json"
const CATALOG_PATH := "res://data/dress_up/wardrobe_catalog.json"
const STATE_MATRIX_PATH := "res://data/dress_up/state_matrix.json"

var manifest_ok := false
var reaction_ok := false
var characters: Array[Dictionary] = []
var hairstyles: Array[Dictionary] = []
var outfits: Array[Dictionary] = []
var palettes: Array[Dictionary] = []
var hair_colors: Array[Dictionary] = []
var eye_colors: Array[Dictionary] = []
var hair_accessories: Array[Dictionary] = []
var back_wings: Array[Dictionary] = []
var hand_props: Array[Dictionary] = []
var presets: Array[Dictionary] = []
var reaction_rules: Dictionary = {}
var star_bank := 6
var unlocked: Dictionary = {}
var runway_theme_idx := 0

const RUNWAY_THEMES := [
	{"name": "梦幻星光公主", "outfits": [0, 4], "palettes": [0, 1, 6], "accs": [1, 4, 8], "wings": [1, 2], "props": [1]},
	{"name": "元气甜心偶像", "outfits": [1, 3], "palettes": [0, 2, 5], "accs": [2, 3, 5], "wings": [3], "props": [2]},
	{"name": "森林花仙童话", "outfits": [2, 0], "palettes": [3, 4, 1], "accs": [6, 7, 1], "wings": [1, 2], "props": [3]},
	{"name": "彩虹糖果派对", "outfits": [3, 1, 4], "palettes": [2, 5, 7], "accs": [2, 4, 5], "wings": [1, 3], "props": [1, 2]},
]


const UNLOCK_COSTS := {
	"outfit_idx:4": 8,
	"palette_idx:6": 4,
	"palette_idx:7": 4,
	"hair_acc_idx:4": 5,
	"hair_acc_idx:6": 5,
	"hair_acc_idx:7": 5,
	"hair_acc_idx:8": 6,
}


func load_and_validate() -> bool:
	var m_raw: Variant = CoreDataSchemas.load_json(MANIFEST_PATH)
	if m_raw is Dictionary:
		var m_res := CoreDataSchemas.validate_asset_manifest(m_raw as Dictionary, false)
		manifest_ok = bool(m_res.get("ok", false))

	var r_raw: Variant = CoreDataSchemas.load_json(REACTION_PATH)
	if r_raw is Dictionary:
		var r_res := CoreDataSchemas.validate_reaction_matrix(r_raw as Dictionary)
		reaction_ok = bool(r_res.get("ok", false))
		reaction_rules = (r_raw as Dictionary).get("reactions", {})

	var c_raw: Variant = CoreDataSchemas.load_json(CATALOG_PATH)
	if not (c_raw is Dictionary):
		return false
	var c := c_raw as Dictionary
	characters = _to_dict_array(c.get("characters", []))
	hairstyles = _to_dict_array(c.get("hairstyles", []))
	outfits = _to_dict_array(c.get("outfits", []))
	palettes = _to_dict_array(c.get("palettes", []))
	hair_colors = _to_dict_array(c.get("hair_colors", []))
	eye_colors = _to_dict_array(c.get("eye_colors", []))
	hair_accessories = _to_dict_array(c.get("hair_accessories", []))
	back_wings = _to_dict_array(c.get("back_wings", []))
	hand_props = _to_dict_array(c.get("hand_props", []))
	presets = _to_dict_array(c.get("presets", []))
	reset_unlocks()

	return manifest_ok and reaction_ok and not characters.is_empty() and not outfits.is_empty() and not hair_accessories.is_empty()


func reset_unlocks() -> void:
	star_bank = 6
	unlocked.clear()


func unlock_cost(key: String, idx: int) -> int:
	var uk := "%s:%d" % [key, idx]
	if unlocked.has(uk):
		return 0
	return int(UNLOCK_COSTS.get(uk, 0))


func is_unlocked(key: String, idx: int) -> bool:
	return unlock_cost(key, idx) <= 0


func try_unlock(key: String, idx: int, spend_stars := true) -> Dictionary:
	var cost := unlock_cost(key, idx)
	if cost <= 0:
		return {"ok": true, "already": true, "cost": 0}
	if spend_stars and star_bank < cost:
		return {"ok": false, "need": cost - star_bank, "cost": cost}
	if spend_stars:
		star_bank -= cost
	unlocked["%s:%d" % [key, idx]] = true
	return {"ok": true, "already": false, "cost": cost}


func unlock_random_reward(rng: RandomNumberGenerator) -> Dictionary:
	var locked_pool: Array[Dictionary] = []
	for uk in UNLOCK_COSTS.keys():
		if not unlocked.has(uk):
			var parts := String(uk).split(":")
			if parts.size() == 2:
				locked_pool.append({"key": parts[0], "idx": int(parts[1]), "uk": uk})
	if locked_pool.is_empty():
		return {}
	var pick: Dictionary = locked_pool[rng.randi_range(0, locked_pool.size() - 1)]
	unlocked[String(pick["uk"])] = true
	return pick


func collection_progress() -> Dictionary:
	var total := hairstyles.size() + outfits.size() + palettes.size() + maxi(0, hair_accessories.size() - 1) + maxi(0, back_wings.size() - 1) + maxi(0, hand_props.size() - 1)
	var locked_left := 0
	for uk in UNLOCK_COSTS.keys():
		if not unlocked.has(uk):
			locked_left += 1
	return {"owned": maxi(0, total - locked_left), "total": total}


func current_runway_theme() -> Dictionary:
	return RUNWAY_THEMES[runway_theme_idx % RUNWAY_THEMES.size()]


func rate_look(sel: Dictionary, advance_theme := false) -> Dictionary:
	## Theme-aware Runway Challenge scoring (74-100): matches active theme's outfit, palette, accessories & props!
	var theme := current_runway_theme()
	var pts := 74
	var oi := int(sel.get("outfit_idx", 0))
	var pi := int(sel.get("palette_idx", 0))
	var ai := int(sel.get("hair_acc_idx", 0))
	var wi := int(sel.get("wing_idx", 0))
	var pri := int(sel.get("prop_idx", 0))
	var matched_tags: Array[String] = []
	if oi in (theme["outfits"] as Array):
		pts += 9; matched_tags.append("契合礼服")
	else:
		pts += 3
	if pi in (theme["palettes"] as Array):
		pts += 6; matched_tags.append("主题配色")
	else:
		pts += 2
	if ai > 0:
		pts += 5 if (ai in (theme["accs"] as Array)) else 2
		if ai in (theme["accs"] as Array): matched_tags.append("点睛头饰")
	if wi > 0:
		pts += 4 if (wi in (theme["wings"] as Array)) else 2
	if pri > 0:
		pts += 4 if (pri in (theme["props"] as Array)) else 2
	if int(sel.get("hair_color_idx", 0)) > 0 or int(sel.get("eye_color_idx", 0)) > 0:
		pts += 2
	pts = clampi(pts, 74, 100)
	var grade := "SSS" if pts >= 96 else ("SS" if pts >= 89 else ("S+" if pts >= 82 else "A+"))
	var tname := String(theme.get("name", "梦幻星光公主"))
	var title := ("「%s」冠军！" % tname) if pts >= 96 else (("「%s」闪耀新星！" % tname) if pts >= 89 else ("主题：%s" % tname))
	if advance_theme:
		runway_theme_idx = (runway_theme_idx + 1) % RUNWAY_THEMES.size()
	return {"score": pts, "grade": grade, "title": title, "theme": tname, "tags": matched_tags}


func _to_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item in raw as Array:
			if item is Dictionary:
				out.append(item as Dictionary)
	return out


func default_selection() -> Dictionary:
	return {
		"char_idx": 0,
		"hairstyle_idx": 2, # Default long wavy princess hair so first impression is 100% dreamy girl!
		"outfit_idx": 0,
		"palette_idx": 0,
		"hair_color_idx": 0,
		"eye_color_idx": 0,
		"hair_acc_idx": 1, # Start wearing sparkling Princess Tiara so it looks adorable immediately!
		"wing_idx": 1,     # Shimmering butterfly wings!
		"prop_idx": 0,
	}


func randomize_selection(rng: RandomNumberGenerator, keep_char := false, cur_char := 0, only_unlocked := false) -> Dictionary:
	var oi := rng.randi_range(0, maxi(0, outfits.size() - 1))
	var pi := rng.randi_range(0, maxi(0, palettes.size() - 1))
	var ai := rng.randi_range(1, maxi(1, hair_accessories.size() - 1))
	if only_unlocked:
		var u_o: Array[int] = []
		for i in outfits.size():
			if is_unlocked("outfit_idx", i): u_o.append(i)
		if not u_o.is_empty(): oi = u_o[rng.randi_range(0, u_o.size() - 1)]
		var u_p: Array[int] = []
		for i in palettes.size():
			if is_unlocked("palette_idx", i): u_p.append(i)
		if not u_p.is_empty(): pi = u_p[rng.randi_range(0, u_p.size() - 1)]
		var u_a: Array[int] = []
		for i in range(1, hair_accessories.size()):
			if is_unlocked("hair_acc_idx", i): u_a.append(i)
		if not u_a.is_empty(): ai = u_a[rng.randi_range(0, u_a.size() - 1)]
	return {
		"char_idx": cur_char if keep_char else rng.randi_range(0, maxi(0, characters.size() - 1)),
		"hairstyle_idx": rng.randi_range(0, maxi(0, hairstyles.size() - 1)),
		"outfit_idx": oi,
		"palette_idx": pi,
		"hair_color_idx": rng.randi_range(0, maxi(0, hair_colors.size() - 1)),
		"eye_color_idx": rng.randi_range(0, maxi(0, eye_colors.size() - 1)),
		"hair_acc_idx": ai,
		"wing_idx": rng.randi_range(0, maxi(0, back_wings.size() - 1)),
		"prop_idx": rng.randi_range(0, maxi(0, hand_props.size() - 1)),
	}


func apply_preset(base_sel: Dictionary, preset_idx: int) -> Dictionary:
	var out := base_sel.duplicate()
	if preset_idx < 0 or preset_idx >= presets.size():
		return out
	var p: Variant = presets[preset_idx].get("sel", {})
	if p is Dictionary:
		for k in (p as Dictionary).keys():
			out[k] = int((p as Dictionary)[k])
	return out


func reaction_for(stimulus: String, target_class: String) -> Dictionary:
	var row: Variant = reaction_rules.get(stimulus, {})
	if row is Dictionary:
		var cell: Variant = (row as Dictionary).get(target_class, {})
		if cell is Dictionary:
			return cell as Dictionary
	return {}
