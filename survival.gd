extends Node3D

# ==============================================================================
# 《风屿行者》旷野之息环境温度生存、采集食材与营火烹饪系统 (BotW Survival & Cooking)
#   - True dynamic ambient temperature (°C) from Biome + Elevation + Hour + Weather + Fire/Water
#   - Extreme Cold (<-2°C) & Extreme Heat (>38°C) real survival effects mitigated by fire, water, or cooked meals
#   - 18 Sculpted 3D Forageable World Ingredients (Spicy Pepper, Wild Berry, Coastal Coconut, Frost Shroom)
#   - Interactive Campfire Cooking Pot: cook gathered ingredients into steaming buff dishes (+HP, +Shield, Cold/Heat Resist, +30% ATK!)
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const FORAGE_SCENES = {
	"pepper": preload("res://assets/props/forage_pepper.glb"),
	"berry": preload("res://assets/props/forage_berry.glb"),
	"shroom": preload("res://assets/props/forage_shroom.glb"),
	"coconut": preload("res://assets/props/forage_coconut.glb"),
}
const COOKING_POT_SCENE = preload("res://assets/props/cooking_pot_pro.glb")

const INGREDIENTS = {
	"meat": {"name": "鲜嫩鹿肉", "col": "ff6e54", "glow": 1.35, "buff": "feast", "dish": "旷野炭烤极品鹿排", "desc": "满血满体 + 60 黄金护盾 + 90s 强攻 +28%"},
	"pepper": {"name": "暖身赤辣椒", "col": "ff4628", "glow": 1.4, "buff": "cold_resist", "dish": "烈焰辣味海鲜锅", "desc": "120s 免疫雪山严寒 + 回满生命"},
	"coconut": {"name": "冰爽海湾椰果", "col": "52e8c4", "glow": 1.2, "buff": "heat_resist", "dish": "冰镇椰香果盘", "desc": "120s 免疫大漠酷暑 + 回满体力"},
	"berry": {"name": "翡翠活力野果", "col": "ff88b8", "glow": 1.1, "buff": "atk_boost", "dish": "风屿秘制炙烤果串", "desc": "90s 全武器伤害 +28% + 满血"},
	"shroom": {"name": "霜冠黄金菇", "col": "ffd868", "glow": 1.6, "buff": "gold_heart", "dish": "黄金松茸滋补煲", "desc": "获得 +45 临时黄金护盾 + 满血"},
}

var game: Node
var world: Island
var art := Art.new()
var time := 0.0

# Live Survival Telemetry
var temp_c := 24.0
var temp_state := 0  # -1 = Freezing (<-2C), 0 = Comfort, 1 = Scorching (>38C)
var _prev_temp_state := 0
var temp_chip_cd := 0.0

# Real Forageable Inventory & Cooked Food Buffs
var bag := {"meat": 0, "pepper": 1, "coconut": 1, "berry": 1, "shroom": 0}
var cold_resist_t := 0.0
var heat_resist_t := 0.0
var atk_boost_t := 0.0
var bonus_shield := 0.0
var meals_cooked := 0

# 3D Forageable World Resource Nodes & Campfire Cooking Pots
var nodes: Array[Dictionary] = []
var pots: Array[Dictionary] = []

func setup(owner: Node):
	game = owner
	world = game.world
	name = "SurvivalCooking"
	if game and game.progress and not game.progress.survival_bag.is_empty():
		for bk in game.progress.survival_bag:
			bag[bk] = int(game.progress.survival_bag[bk])
	rebuild()

func rebuild():
	for c in get_children(): c.queue_free()
	nodes.clear()
	pots.clear()
	world = game.world
	if not world: return
	_build_forageables()
	_build_cooking_pots()

func _spawn_item(kind: String, xz: Vector2):
	var gy: float = world.height(xz)
	if gy <= Island.SEA + 0.45: return
	var info: Dictionary = INGREDIENTS[kind]
	var pos3 := Vector3(xz.x, gy, xz.y)
	var root := art.node(self, pos3)
	# Sculpted Multi-Material Botanical PBR GLB + subtle natural dew sparkle (replaces green-X & orb placeholders!)
	if FORAGE_SCENES.has(kind):
		var plant := (FORAGE_SCENES[kind] as PackedScene).instantiate() as Node3D
		plant.name = "Forage_" + kind
		plant.scale = Vector3.ONE * 1.18
		plant.rotation.y = fmod(absf(xz.x * 0.37 + xz.y * 0.61), TAU)
		for mn in plant.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 68.0
		root.add_child(plant)
	var glint := art.piece(root, "gem", Vector3(0.0, 0.56, 0.0), Vector3(0.055, 0.085, 0.055), String(info.col), 2.4)
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.visibility_range_end = 52.0
	nodes.append({"node": root, "glint": glint, "kind": kind, "pos": pos3, "alive": true, "respawn_t": 0.0})

func _build_forageables():
	var spots := [
		# Windbell Overlook & Café hillside (immediate discovery!)
		["pepper", Island.START + Vector2(6.5, -10.5)],
		["berry", Island.START + Vector2(-5.5, -14.0)],
		["coconut", Island.START + Vector2(-18.0, -34.0)],
		["pepper", Island.SITES[0] + Vector2(8.0, 10.0)],
		["berry", Island.SITES[0] + Vector2(-9.5, 8.5)],
		["shroom", Island.SITES[0] + Vector2(12.5, -4.0)],
		# Crimson Maple Valley & Foothills
		["pepper", Island.SITES[1] + Vector2(-8.0, 8.0)],
		["shroom", Island.SITES[1] + Vector2(9.0, -6.0)],
		["berry", Island.SITES[1] + Vector2(4.0, 12.0)],
		# Coastal Beach & Mirror City Park Edges
		["coconut", Vector2(-16.0, 520.0)],
		["coconut", Vector2(42.0, 504.0)],
		["berry", Island.CITY + Vector2(-46.0, 20.0)],
		# Frost Peak (SITES[2]) & Sky Temple Foothills (SITES[5])
		["pepper", Island.SITES[2] + Vector2(7.0, 9.5)],
		["shroom", Island.SITES[2] + Vector2(-8.0, 8.0)],
		# Red-Rock Canyon & Desert Heat Zone (SITES[4])
		["coconut", Island.SITES[4] + Vector2(8.5, 9.0)],
		["pepper", Island.SITES[4] + Vector2(-8.5, -7.5)],
		["shroom", Island.SITES[5] + Vector2(-24.0, 20.0)],
		["pepper", Island.SITES[5] + Vector2(24.0, 18.0)],
	]
	for sp in spots:
		var kind_s := String(sp[0])
		# Keep cooling coconuts on DESERT (essential for 39°C heat resistance!), only replace coconuts on FROST!
		if kind_s == "coconut" and world.map_id == Island.MapId.FROST:
			kind_s = "berry"
		_spawn_item(kind_s, _clear_grass_spot(sp[1] as Vector2, 1.8))

func _clear_grass_spot(seed_xz: Vector2, rad := 2.4) -> Vector2:
	var best_cand := seed_xz
	var best_span := 999.0
	for ri in 54:
		var ang := float(ri) * 2.39996
		var dist := 0.0 if ri == 0 else (2.2 + float(ri) * 0.95)
		var cand := seed_xz + Vector2(cos(ang), sin(ang)) * dist
		var gy: float = world.height(cand)
		if gy <= Island.SEA + 0.8: continue
		if world.slope(cand).y < 0.86: continue
		if world.blocked(cand, gy + 0.4, rad): continue
		if world.surface_kind(cand, gy) == 0: continue  # Stay off asphalt roads!
		var hmax := gy; var hmin := gy
		for ox: float in [-1.2, 1.2]:
			for oz: float in [-1.2, 1.2]:
				var ch := world.height(cand + Vector2(ox, oz))
				hmax = maxf(hmax, ch); hmin = minf(hmin, ch)
		var span := hmax - hmin
		if span < best_span:
			best_span = span
			best_cand = cand
		if span <= 0.30:
			return cand
	if world.height(best_cand) <= Island.SEA + 0.8:
		for fb in [Island.START, Island.SITES[0], Island.SITES[1], Island.SITES[4]]:
			var f_cand: Vector2 = fb + Vector2(cos(seed_xz.x), sin(seed_xz.y)) * 12.0
			if world.height(f_cand) > Island.SEA + 0.8:
				return f_cand
	return best_cand

func _build_cooking_pots():
	# Mount classic BotW cast-iron simmering cooking pots over glowing stone firepits on verified clear grassy/snowy clearings (pot 0 right in Windbell Overlook welcome meadow!)
	var pot_seeds := [
		Island.START + Vector2(-12.5, -16.5),
		Island.SITES[1] + Vector2(-13.5, 13.0),
		Island.SITES[2] + Vector2(12.5, 12.5),
		Island.SITES[4] + Vector2(13.0, 13.0),
	]
	for raw_xz: Vector2 in pot_seeds:
		var xz := _clear_grass_spot(raw_xz, 2.4)
		var gy: float = world.height(xz)
		if gy <= Island.SEA + 0.6: continue
		var hmax := gy
		for ox: float in [-1.15, 1.15]:
			for oz: float in [-1.15, 1.15]:
				hmax = maxf(hmax, world.height(xz + Vector2(ox, oz)))
		var pos3 := Vector3(xz.x, hmax + 0.04, xz.y)
		var root := art.node(self, pos3)
		# Buried cylindrical stone hearth retaining pad so cooking pot NEVER floats on mountain slopes!
		var pad := art.piece(root, "tube", Vector3(0.0, -0.58, 0.0), Vector3(2.45, 1.20, 2.45), "56626c")
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.visibility_range_end = 95.0
		# AAA Sculpted BotW Campfire Cooking Pot GLB (10 hearth stones, charred logs, cast-iron cauldron, brass rim, forged tripod & linked chain!)
		var pot_inst := COOKING_POT_SCENE.instantiate() as Node3D
		pot_inst.name = "CookingPotPro"
		for mn in pot_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 95.0
		root.add_child(pot_inst)
		# Volumetric shader campfire flame beneath cauldron instead of solid geometric cone!
		var flame := Node3D.new()
		flame.name = "PotFlame"
		flame.position = Vector3(0.0, 0.14, 0.0)
		var fmat := ShaderMaterial.new()
		fmat.shader = preload("res://shaders/wildfire.gdshader")
		fmat.set_shader_parameter("intensity", 1.15)
		fmat.set_shader_parameter("seed_phase", xz.x * 0.13)
		var fq := QuadMesh.new()
		fq.size = Vector2(0.58, 0.56)
		for ai in 3:
			var fmi := MeshInstance3D.new()
			fmi.mesh = fq
			fmi.material_override = fmat
			fmi.position = Vector3(0.0, 0.24, 0.0)
			fmi.rotation.y = float(ai) * PI / 3.0
			fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fmi.visibility_range_end = 85.0
			flame.add_child(fmi)
		root.add_child(flame)
		var stew := art.piece(root, "tube", Vector3(0.0, 0.89, 0.0), Vector3(0.84, 0.08, 0.84), "ffb848", 2.0)
		var steam_mat := StandardMaterial3D.new()
		steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		steam_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.22)
		steam_mat.no_depth_test = false
		var steams: Array = []
		for wi in 3:
			var wisp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 10; sm.rings = 6
			wisp.mesh = sm
			wisp.material_override = steam_mat
			wisp.position = Vector3(0.0, 1.08 + float(wi) * 0.24, 0.0)
			wisp.scale = Vector3(0.18, 0.13, 0.18)
			wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wisp.visibility_range_end = 78.0
			root.add_child(wisp)
			steams.append(wisp)
		stew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stew.visibility_range_end = 95.0
		pots.append({"node": root, "pot": pot_inst, "pos": pos3, "stew": stew, "flame": flame, "steams": steams})

func total_ingredients() -> int:
	var n := 0
	for v in bag.values(): n += int(v)
	return n

func compute_temperature(pos3: Vector3, include_fire := true) -> float:
	if not world: return 22.0
	# Climate-controlled indoor Café / Garage / Mart / Safehouse shelter!
	if game and game.interiors and not game.interiors.current_interior.is_empty():
		return 21.5
	var base_t := 24.0
	if world.map_id == Island.MapId.DESERT:
		base_t = 39.0
	elif world.map_id == Island.MapId.FROST:
		base_t = -9.0
	else:
		# Pacific Island biome & altitude gradient: Frost Peak (SITES[2]) & Starfall Alpine (SITES[5]) freeze, Red-Rock Canyon (SITES[4]) scorches, Mirror City (SITES[3]) stays a pleasant coastal metropolis!
		var bname: String = world.ecology.biome_name(pos3, world.underwater_active) if world.ecology else ""
		var xz2 := Vector2(pos3.x, pos3.z)
		var is_canyon := false
		if bname == "霜冠雪山" or bname == "极光雪原" or bname == "霜镜要塞" or bname.contains("垂星") or xz2.distance_to(Island.SITES[2]) < 240.0 or xz2.distance_to(Island.SITES[5]) < 220.0 or (pos3.y > 125.0 and bname != "赤霞荒峡"):
			base_t = -8.0
		elif bname == "镜海都会":
			base_t = 25.0
		elif bname == "赤霞荒峡" or bname == "赤岩峡谷" or xz2.distance_to(Island.SITES[4]) < 260.0:
			base_t = 38.5
			is_canyon = true
		elif bname == "丹枫秋谷":
			base_t = 19.5
		if not is_canyon:
			base_t -= maxf(0.0, (pos3.y - 42.0) * 0.14)
	# Day/night cycle modulation: hotter at 14:00, colder at 03:00!
	var hr: float = world.hour
	base_t += sin((hr - 8.0) * PI / 12.0) * 7.5
	# Weather modifiers
	if world.weather == Island.Weather.STORM: base_t -= (3.0 if world.map_id == Island.MapId.DESERT else 5.0)
	elif world.weather == Island.Weather.AURORA: base_t -= 7.0
	# Cap campfire/pot warming to a cozy 26°C ceiling (warms freezing tundra cleanly without causing noon/desert heatstroke!)
	if include_fire:
		var near_fire := false
		if game and game.chemistry:
			for f in game.chemistry.fires:
				if (f.pos as Vector3).distance_to(pos3) < 7.5:
					near_fire = true; break
		if not near_fire:
			for pt in pots:
				if (pt.pos as Vector3).distance_to(pos3) < 6.5:
					near_fire = true; break
		if not near_fire and world.ecology and world.ecology.has_method("nearest_campfire"):
			if world.ecology.nearest_campfire(pos3, 6.5).is_finite():
				near_fire = true
		if near_fire:
			base_t = maxf(base_t, minf(26.0, base_t + 16.0))
	if game and game.driving:
		base_t = lerpf(base_t, 21.5, 0.45)
	if game and (game.swimming or world.underwater_active):
		base_t = minf(base_t, 16.0)
	return clampf(base_t, -22.0, 52.0)

func _choose_best_ingredient(at: Vector3) -> String:
	var ambient_t := compute_temperature(at, false)
	if ambient_t < 2.0 and int(bag.get("pepper", 0)) > 0: return "pepper"
	if ambient_t > 34.0 and int(bag.get("coconut", 0)) > 0: return "coconut"
	for cand in ["meat", "shroom", "pepper", "berry", "coconut"]:
		if int(bag.get(cand, 0)) > 0:
			return cand
	return ""

func interact_hint(pos3: Vector3) -> String:
	if not visible: return ""
	for n in nodes:
		if bool(n.alive) and (n.pos as Vector3).distance_to(pos3) < 3.0:
			return "E    采摘「%s」" % String(INGREDIENTS[String(n.kind)].name)
	for pt in pots:
		if (pt.pos as Vector3).distance_to(pos3) < 3.6:
			var pick := _choose_best_ingredient(Vector3(pt.pos))
			if not pick.is_empty():
				return "E    烹饪「%s」（背包食材 ×%d）" % [String(INGREDIENTS[pick].dish), total_ingredients()]
			return "E    营火取暖回血（采摘辣椒/椰果/野果/金菇可在此烹饪！）"
	return ""

func try_interact(pos3: Vector3) -> bool:
	if not visible or not game: return false
	# 1. Harvest nearby 3D forageable ingredient!
	for n in nodes:
		if bool(n.alive) and (n.pos as Vector3).distance_to(pos3) < 3.0:
			var k: String = String(n.kind)
			n.alive = false
			n.respawn_t = 90.0
			(n.node as Node3D).visible = false
			bag[k] = int(bag.get(k, 0)) + 1
			if game.progress:
				game.progress.survival_bag = bag.duplicate()
				game.save()
			var info: Dictionary = INGREDIENTS[k]
			game.hero.trigger_interact()
			if game.fx:
				game.fx.burst(Vector3(n.pos) + Vector3.UP * 0.4, String(info.col), 14, 1.0)
				game.fx.pulse(Vector3(n.pos) + Vector3.UP * 0.25, String(info.col), 3.2, Vector3.UP)
			if game.sound: game.sound.play("orb", -11.0, 1.32)
			game.stunt_toast = "采集「%s」 ×1  (背包 %d)" % [String(info.name), int(bag[k])]
			game.stunt_toast_time = 2.2
			game.stunt_toast_col = Color(String(info.col))
			return true
	# 2. Cook at BotW Campfire Cooking Pot!
	for pt in pots:
		if (pt.pos as Vector3).distance_to(pos3) < 3.6:
			return cook_best_meal(Vector3(pt.pos))
	return false

func cook_best_meal(at: Vector3) -> bool:
	if not game: return false
	var pick := _choose_best_ingredient(at)
	if pick.is_empty():
		game.hero.trigger_interact()
		game.hp = game.max_hp()
		game.stamina = 100.0
		game.exhausted = false
		if game.fx: game.fx.pulse(at + Vector3.UP * 0.8, "ffaa44", 5.5, Vector3.UP)
		if game.sound: game.sound.play("orb", -11.0, 1.05)
		game.stunt_toast = "在营火旁取暖歇息 · 生命与体力已回满!"
		game.stunt_toast_time = 2.4
		game.stunt_toast_col = Color("ffbe62")
		return true
	var info: Dictionary = INGREDIENTS[pick]
	var already_full: bool = float(game.hp) >= float(game.max_hp()) - 0.5 and float(game.stamina) >= 99.5
	if already_full:
		var buff_full := false
		match String(info.buff):
			"feast": buff_full = bonus_shield >= 58.0 and atk_boost_t >= 75.0
			"cold_resist": buff_full = cold_resist_t >= 100.0
			"heat_resist": buff_full = heat_resist_t >= 100.0
			"atk_boost": buff_full = atk_boost_t >= 75.0
			"gold_heart": buff_full = bonus_shield >= 43.0
		if buff_full:
			game.notify("生命与「%s」增益均已满额，暂无需重复消耗食材！" % String(info.dish), 2.4)
			return true
	if game.hero.has_method("trigger_consume"):
		game.hero.trigger_consume()
	else:
		game.hero.trigger_interact()
	game.hp = game.max_hp()
	game.stamina = 100.0
	game.exhausted = false
	bag[pick] = maxi(0, int(bag[pick]) - 1)
	meals_cooked += 1
	if game.progress:
		game.progress.survival_bag = bag.duplicate()
		game.progress.save()
	match String(info.buff):
		"feast":
			bonus_shield = maxf(bonus_shield, 60.0)
			atk_boost_t = maxf(atk_boost_t, 90.0)
		"cold_resist": cold_resist_t = maxf(cold_resist_t, 120.0)
		"heat_resist": heat_resist_t = maxf(heat_resist_t, 120.0)
		"atk_boost": atk_boost_t = maxf(atk_boost_t, 90.0)
		"gold_heart": bonus_shield = maxf(bonus_shield, 45.0)
	if game.fx:
		game.fx.pulse(at + Vector3.UP * 0.9, "ffe278", 7.8, Vector3.UP)
		game.fx.burst_dir(at + Vector3.UP * 1.0, Vector3.UP, String(info.col), 24, 1.45, 0.95)
	if game.sound:
		game.sound.play("upgrade", -8.0, 1.22)
		game.sound.play("harp", -11.0, 1.15)
	game.stunt_toast = "烹饪成功「%s」 · %s!" % [String(info.dish), String(info.desc)]
	game.stunt_toast_time = 3.0
	game.stunt_toast_col = Color("ffe278")
	return true

func damage_multiplier() -> float:
	return 1.28 if atk_boost_t > 0.0 else 1.0

func absorb_damage(amount: float) -> float:
	if bonus_shield <= 0.0: return amount
	var used := minf(bonus_shield, amount)
	bonus_shield -= used
	return amount - used

func _exit_tree():
	art.clear()

func tick(dt: float, player_pos: Vector3):
	if not game or not is_instance_valid(world) or game.arena.visible or game.party.active or (game.royale and game.royale.active):
		visible = false
		return
	visible = true
	time += dt
	cold_resist_t = maxf(0.0, cold_resist_t - dt)
	heat_resist_t = maxf(0.0, heat_resist_t - dt)
	atk_boost_t = maxf(0.0, atk_boost_t - dt)

	# 1. Respawn harvested ingredients slowly when player is away & gently shimmer nearby botanical glints!
	for n in nodes:
		if not bool(n.alive):
			n.respawn_t = maxf(0.0, float(n.respawn_t) - dt)
			if float(n.respawn_t) <= 0.0 and (n.pos as Vector3).distance_to(player_pos) > 45.0:
				n.alive = true
				(n.node as Node3D).visible = true
		elif n.has("glint") and (n.pos as Vector3).distance_squared_to(player_pos) < 38.0 * 38.0:
			var gl: Node3D = n.glint as Node3D
			if is_instance_valid(gl):
				gl.position.y = 0.56 + sin(time * 3.2 + (n.pos as Vector3).x) * 0.055
				gl.rotation.y = time * 1.9

	# 2. Gentle simmering steam wisps & flickering campfire flame above nearby cooking pots!
	for pt in pots:
		var near_pot := (pt.pos as Vector3).distance_squared_to(player_pos) < 60.0 * 60.0
		if near_pot:
			if pt.has("flame") and is_instance_valid(pt.flame):
				var fl: Node3D = pt.flame
				fl.scale = Vector3(0.94 * (1.0 + sin(time * 9.5) * 0.12), 0.96 * (1.0 + cos(time * 12.2) * 0.18), 0.94 * (1.0 - sin(time * 8.4) * 0.10))
			if pt.has("stew") and is_instance_valid(pt.stew):
				(pt.stew as MeshInstance3D).position.y = 0.91 + sin(time * 5.2) * 0.012
			if pt.has("steams"):
				var w_arr: Array = pt.steams
				for wi in w_arr.size():
					var wisp: MeshInstance3D = w_arr[wi]
					if not is_instance_valid(wisp): continue
					var ph := fposmod(time * 0.55 + float(wi) / float(w_arr.size()), 1.0)
					wisp.position = Vector3(sin(time * 2.1 + float(wi) * 2.1) * 0.14 * ph, 1.00 + ph * 0.72, cos(time * 1.8 + float(wi) * 1.7) * 0.12 * ph)
					var sc := sin(ph * PI) * (0.65 + ph * 0.55)
					wisp.scale = Vector3(0.20, 0.14, 0.20) * maxf(0.05, sc)
			if game.fx and Engine.get_physics_frames() % 14 == 0:
				game.fx.burst_dir(Vector3(pt.pos) + Vector3.UP * 0.95, Vector3.UP, "fff0cc", 2, 0.72, 0.45)

	# 3. Compute live environmental temperature & apply authentic BotW survival pressure if unprotected!
	var want_t := compute_temperature(player_pos)
	temp_c = lerpf(temp_c, want_t, minf(1.0, dt * 2.2))
	var indoor: bool = game.interiors != null and not game.interiors.current_interior.is_empty()
	if indoor:
		temp_c = lerpf(temp_c, 22.0, minf(1.0, dt * 4.0))
	if temp_c <= -2.0 and cold_resist_t <= 0.0 and not game.driving and not game.boating and not indoor:
		temp_state = -1
		temp_chip_cd -= dt
		if temp_chip_cd <= 0.0:
			temp_chip_cd = 2.6
			if game.hp > 1.0:
				game.hp = maxf(1.0, game.hp - 4.5)
				game.red_edge = maxf(game.red_edge, 0.35)
	elif temp_c >= 38.0 and heat_resist_t <= 0.0 and not game.driving and not game.boating and not indoor:
		temp_state = 1
		temp_chip_cd -= dt
		if temp_chip_cd <= 0.0:
			temp_chip_cd = 1.8
			game.stamina = maxf(8.0, game.stamina - 14.0)
			game.red_edge = maxf(game.red_edge, 0.22)
	else:
		temp_state = 0
		temp_chip_cd = 2.0
	if temp_state != _prev_temp_state:
		if temp_state == -1:
			game.notify("极寒预警 · 体温流失中！靠近营火或烹饪暖身赤辣椒抗寒", 3.4)
		elif temp_state == 1:
			game.notify("酷暑预警 · 体力加速消耗！入水降温或烹饪海湾椰果耐热", 3.4)
		_prev_temp_state = temp_state
