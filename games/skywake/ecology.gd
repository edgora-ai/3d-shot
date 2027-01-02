extends Node3D

const Art = preload("res://platform/render/art.gd")
const SEABIRD_SCENE = preload("res://assets/wildlife/seabird_pro.glb")
const STAG_SCENE = preload("res://assets/wildlife/stag_deer.glb")
const MANTA_SCENE = preload("res://assets/wildlife/manta_ray.glb")
const WHALE_SCENE = preload("res://assets/wildlife/whale_sky.glb")
static var _wildlife_meshes := {}
const NPC_SCENES = [
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]

const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const ANIME_OPAQUE_SHADER = preload("res://shaders/anime_char_opaque.gdshader")
const SPRAY_GLOW_SHADER = preload("res://shaders/spray_glow.gdshader")

var world: Node3D
var art: Art
var time := 0.0

# Atmospheric & Weather VFX
var snow_node: MultiMeshInstance3D
var snow_mat: ShaderMaterial
var rain_node: MultiMeshInstance3D
var rain_mat: ShaderMaterial
var sand_node: MultiMeshInstance3D
var sand_mat: ShaderMaterial
var sandstorm_level := 0.0
var sand_wind_dir := Vector2(0.84, -0.54).normalized()
var stunt_ramps: Array[Dictionary] = []
var landmark_colliders: Array[Dictionary] = []
var critters_node: MultiMeshInstance3D
var critters_mat: ShaderMaterial
var godray_mat: ShaderMaterial
var river_mat: ShaderMaterial
var falls_mat: ShaderMaterial
var mist_mat: ShaderMaterial
var godray_nodes: Array[Node3D] = []
var bolt_root: Node3D
var bolt_mat: StandardMaterial3D
var bolt_flash := 0.0
var bolt_targets := [
	Vector2(-1014., -798.),
	Vector2(-472., -412.),
	Vector2(4., -1288.),
	Vector2(1072., 946.),
	Vector2(-650., 110.),
]

# Waterfalls & Updraft Zones
var waterfall_spots: Array[Dictionary] = []
var mist_plumes: Array[Node3D] = []

# Living Wildlife
var seabirds: Array[Dictionary] = []
var stags: Array[Dictionary] = []
var mantas: Array[Dictionary] = []
var whale_root: Node3D
var whale_fin_l: Node3D
var whale_fin_r: Node3D
var whale_fluke: Node3D
var whale_spray: MeshInstance3D

# Friendly Living Island NPCs & Campfire Lights
var npcs: Array[Dictionary] = []
var camp_lights: Array[OmniLight3D] = []
var camp_spots: Array[Vector3] = []
var camp_decks: Array[Dictionary] = []
var last_npc_whisper := -1
var whisper_cooldown := 0.0

func setup(island_ref: Node3D):
	world = island_ref
	art = world.art
	name = "LivingEcology"
	_build_biome_landmarks()
	_build_waterfalls_and_rivers()
	_build_godrays()
	_build_lightning_bolt()
	_build_snow_and_critters()
	_build_sandstorm_and_ramps()
	_build_wildlife()
	_build_npcs_and_camps()
	# Distance-cull & turn off shadow casting on ecology wildlife/accents (zero shadow-cascade thrash, shadow blobs handle grounding!)
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if is_gles3 and is_instance_valid(critters_node) and critters_node.multimesh:
		critters_node.multimesh.visible_instance_count = 48
	for mi_n in find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.visibility_range_end <= 0.0:
			var aabb_sz := mi.get_aabb().size.length()
			if aabb_sz < 16.0:
				mi.visibility_range_end = 82.0 if is_gles3 else 135.0

func biome_name(pos: Vector3, underwater := false) -> String:
	if underwater: return "绿洲秘潭" if world.map_id == world.MapId.DESERT else ("极冰海湾" if world.map_id == world.MapId.FROST else "沉月水母湾")
	var p := Vector2(pos.x, pos.z)
	for sk in world.SKY_ISLANDS:
		if pos.y > float(sk.y) - 18.0 and p.distance_to(sk.pos) < float(sk.r) + 18.0:
			return String(sk.name)
	for isle in world.OUTER_ISLES:
		if p.distance_to(isle.pos) < float(isle.r) + 40.0:
			return String(isle.name)
	if world.map_id == world.MapId.DESERT:
		return "炽阳沙海" if p.distance_to(world.CITY) > world.CITY_HALF + 35. else "炽阳古城"
	if world.map_id == world.MapId.FROST:
		return "极光雪原" if p.distance_to(world.CITY) > world.CITY_HALF + 35. else "霜镜要塞"
	if absf(p.x - world.CITY.x) < world.CITY_HALF + 35. and absf(p.y - world.CITY.y) < world.CITY_HALF + 35.:
		return "镜海都会"
	if pos.y > 148.0 and p.x < -300. and p.y < -250.:
		return "霜冠雪山"
	if p.distance_to(Vector2(1140., 980.)) < 620.:
		return "赤霞荒峡"
	if p.distance_to(Vector2(-820., 340.)) < 340. and world.height(p) > world.SEA + 1.0:
		return "丹枫秋谷"
	if p.distance_to(Vector2(4., -1288.)) < 480.:
		return "垂星高地"
	if p.distance_to(Vector2(-440., -360.)) < 280.:
		return "苍澜瀑布"
	return "风铃海岸"

func waterfall_updraft(pos: Vector3) -> float:
	for wf in waterfall_spots:
		var base: Vector3 = wf.base
		var horiz := Vector2(pos.x - base.x, pos.z - base.z).length()
		if horiz < wf.radius and pos.y >= base.y - 4.0 and pos.y <= wf.top_y + 18.0:
			return 1.0 - smoothstep(wf.radius * 0.35, wf.radius, horiz)
	return 0.0

func nearest_npc(pos: Vector3, max_dist := 6.5) -> int:
	var best := -1
	var best_d := max_dist
	for i in npcs.size():
		var d := pos.distance_to(npcs[i].pos)
		if d < best_d:
			best_d = d
			best = i
	return best

func talk_to_npc(idx: int) -> String:
	if idx < 0 or idx >= npcs.size(): return ""
	var npc: Dictionary = npcs[idx]
	var lines: Array = npc.lines
	var msg: String = "%s：%s" % [npc.title, String(lines[int(npc.cursor) % lines.size()])]
	npc.cursor = (int(npc.cursor) + 1) % lines.size()
	last_npc_whisper = idx
	whisper_cooldown = 18.0
	return msg

func nearest_campfire(pos: Vector3, max_dist := 5.2) -> Vector3:
	var best := Vector3.INF
	var best_d := max_dist
	for cp in camp_spots:
		var d := pos.distance_to(cp)
		if d < best_d:
			best_d = d
			best = cp
	return best

func check_npc_whisper(player_pos: Vector3, dt: float) -> String:
	if whisper_cooldown > 0.0:
		whisper_cooldown = maxf(0.0, whisper_cooldown - dt)
		return ""
	for i in npcs.size():
		var npc: Dictionary = npcs[i]
		var d := player_pos.distance_to(npc.pos)
		if d < 9.5 and i != last_npc_whisper:
			last_npc_whisper = i
			whisper_cooldown = 16.0
			return "%s：%s" % [npc.title, String(npc.lines[0])]
	if last_npc_whisper >= 0:
		if player_pos.distance_to(npcs[last_npc_whisper].pos) > 22.0:
			last_npc_whisper = -1
	return ""

func strike_camp_npcs(origin: Vector3, dir: Vector3, reach: float, is_ranged: bool, fx_ref = null, sound_ref = null) -> Dictionary:
	for i in npcs.size():
		var npc: Dictionary = npcs[i]
		var nd: Node3D = npc.node
		if not is_instance_valid(nd) or not nd.visible: continue
		var mid := nd.position + Vector3.UP * 1.1
		var hit := false
		if is_ranged:
			var ray := mid - origin
			var depth := ray.dot(dir)
			if depth > 0.4 and depth < reach and (ray - dir * depth).length() < 0.72:
				hit = true
		else:
			var off := mid - origin
			var flat := Vector2(off.x, off.z)
			if off.length() <= reach + 0.7 and (flat.length_squared() < 0.04 or flat.normalized().dot(Vector2(dir.x, dir.z).normalized()) > -0.15):
				hit = true
		if hit:
			npc["parry_t"] = 0.85
			var to_p := Vector2(origin.x - nd.position.x, origin.z - nd.position.z)
			if to_p.length_squared() > 0.04:
				nd.rotation.y = atan2(-to_p.x, -to_p.y)
			if fx_ref:
				fx_ref.pulse(mid, "82fff4", 3.4, Vector3(-dir.x, 0.1, -dir.z).normalized())
				fx_ref.burst_dir(mid, -dir, "ffe278", 16, 1.25, 0.72)
			if sound_ref:
				sound_ref.play("gong", -9.5, 1.55)
			frighten_stags(mid, 18.0)
			return {"hit": true, "pos": mid, "title": String(npc.title), "idx": i}
	return {"hit": false}

func nearest_stag(pos3: Vector3, max_dist := 5.2) -> int:
	var best_i := -1
	var best_d := max_dist
	for i in stags.size():
		var s: Dictionary = stags[i]
		if not bool(s.get("alive", true)) or bool(s.get("mounted", false)): continue
		var d: float = (s.pos as Vector3).distance_to(pos3)
		if d < best_d:
			best_d = d
			best_i = i
	return best_i

func stag_interact_hint(pos3: Vector3, player_stealth: bool) -> String:
	var idx := nearest_stag(pos3, 5.2)
	if idx < 0: return ""
	var s: Dictionary = stags[idx]
	if bool(s.get("tamed", false)):
		return "E    骑乘已驯服「风屿灵鹿」· Shift 策马疾驰"
	if player_stealth or (s.pos as Vector3).distance_to(pos3) < 4.5:
		return "E    潜行驯服并骑乘「山林灵鹿」!"
	return ""

func hunt_stag_ray(origin: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var best_d := max_dist
	var best_i := -1
	for i in stags.size():
		var s: Dictionary = stags[i]
		if not bool(s.get("alive", true)) or bool(s.get("mounted", false)): continue
		var mid := Vector3(s.pos) + Vector3.UP * 0.95
		var ray := mid - origin
		var depth := ray.dot(dir)
		if depth < 0.5 or depth > best_d: continue
		if (ray - dir * depth).length() <= 1.05:
			best_d = depth
			best_i = i
	if best_i < 0: return {"hit": false}
	return _complete_hunt(best_i)

func hunt_stag_melee(origin: Vector3, dir3: Vector3, reach: float) -> Dictionary:
	for i in stags.size():
		var s: Dictionary = stags[i]
		if not bool(s.get("alive", true)) or bool(s.get("mounted", false)): continue
		var mid := Vector3(s.pos) + Vector3.UP * 0.95
		if mid.distance_to(origin) > reach + 1.15: continue
		var flat := Vector2(mid.x - origin.x, mid.z - origin.z)
		if flat.length_squared() > 0.04 and flat.normalized().dot(Vector2(dir3.x, dir3.z).normalized()) < -0.1: continue
		return _complete_hunt(i)
	return {"hit": false}

func _complete_hunt(idx: int) -> Dictionary:
	var s: Dictionary = stags[idx]
	var p := Vector3(s.pos) + Vector3.UP * 0.9
	s.alive = false
	s.tamed = false
	s.mounted = false
	s.respawn_t = 75.0
	s["death_t"] = 0.55
	frighten_stags(p, 26.0)
	return {"hit": true, "pos": p}

func frighten_stags(origin: Vector3, radius: float):
	for s in stags:
		if not bool(s.get("alive", true)) or bool(s.get("mounted", false)): continue
		var sp: Vector3 = s.pos
		if sp.distance_to(origin) < radius:
			s.alert = 1.0
			var away := Vector2(sp.x - origin.x, sp.z - origin.z)
			if away.length_squared() < 0.1: away = Vector2.RIGHT
			away = away.normalized()
			s["flee_vel"] = away * 6.8
			s["flee_t"] = 2.2

func trigger_lightning_bolt(rng_seed: float):
	if not bolt_root: return
	var idx := posmod(int(rng_seed * 17.3), bolt_targets.size())
	var tgt: Vector2 = bolt_targets[idx]
	var h: float = world.height(tgt)
	bolt_root.position = Vector3(tgt.x, h, tgt.y)
	bolt_root.rotation.y = fposmod(rng_seed * 2.7, TAU)
	bolt_root.visible = true
	bolt_flash = 1.0

# ----------------------------------------------------------------------
# 1–5B. Extracted Biome Landmarks, Waterfalls, God-Rays, Weather & Stunt Ramps Builders
# ----------------------------------------------------------------------
func _build_biome_landmarks():
	EcologyBiomeBuilder.build_biome_landmarks(self)

func _build_waterfalls_and_rivers():
	EcologyBiomeBuilder.build_waterfalls_and_rivers(self)

func _build_godrays():
	EcologyBiomeBuilder.build_godrays(self)

func _build_lightning_bolt():
	EcologyBiomeBuilder.build_lightning_bolt(self)

func _build_snow_and_critters():
	EcologyBiomeBuilder.build_snow_and_critters(self)

func _build_sandstorm_and_ramps():
	EcologyBiomeBuilder.build_sandstorm_and_ramps(self)

func stunt_ramp_height(xz: Vector2, alt: float) -> float:
	if not visible: return -INF
	var best := -INF
	for rm in stunt_ramps:
		var r_xz: Vector2 = rm.xz
		if xz.distance_squared_to(r_xz) > 8.2 * 8.2: continue
		var xinv: Transform3D = rm.xform_inv
		var xf: Transform3D = rm.xform
		var lp: Vector3 = xinv * Vector3(xz.x, alt, xz.y)
		if absf(lp.x) <= 3.05 and absf(lp.z) <= 6.16:
			# Sloped deck rises smoothly from back entry (+6.16 -> 0.0m) up to launch lip (-6.16 -> 3.15m)!
			var frac := clampf((6.16 - lp.z) / 12.32, 0.0, 1.0)
			var deck_w: Vector3 = xf * Vector3(lp.x, frac * 3.15, lp.z)
			if alt >= deck_w.y - 0.58 and alt <= deck_w.y + 2.8:
				best = maxf(best, deck_w.y)
	return best

func stunt_ramp_slide(xz: Vector2, alt: float, radius := 0.4) -> Dictionary:
	if not visible: return {"pos": xz, "hit": false}
	var p := xz
	var hit := false
	for rm in stunt_ramps:
		var r_xz: Vector2 = rm.xz
		if p.distance_squared_to(r_xz) > 9.0 * 9.0: continue
		var xinv: Transform3D = rm.xform_inv
		var xf: Transform3D = rm.xform
		var lp: Vector3 = xinv * Vector3(p.x, alt, p.y)
		var hx := 3.05 + radius
		var hz := 6.16 + radius
		if absf(lp.x) >= hx or absf(lp.z) >= hz: continue
		var frac := clampf((6.16 - clampf(lp.z, -6.16, 6.16)) / 12.32, 0.0, 1.0)
		var deck_w: Vector3 = xf * Vector3(clampf(lp.x, -3.05, 3.05), frac * 3.15, clampf(lp.z, -6.16, 6.16))
		# Only push horizontally out of the concrete abutment when below the ramp deck (never block driving up the entry!)
		if alt < deck_w.y - 0.58:
			var dx := hx - absf(lp.x)
			var dz := hz - absf(lp.z)
			if dx < dz:
				lp.x = signf(lp.x if lp.x != 0.0 else 1.0) * hx
			else:
				lp.z = signf(lp.z if lp.z != 0.0 else -1.0) * hz
			var pushed_w: Vector3 = xf * lp
			p = Vector2(pushed_w.x, pushed_w.z)
			hit = true
	return {"pos": p, "hit": hit}

func camp_deck_height(xz: Vector2, alt: float) -> float:
	if not visible: return -INF
	var best := -INF
	for dk in camp_decks:
		var d_xz: Vector2 = dk.xz
		if xz.distance_squared_to(d_xz) > 4.2 * 4.2: continue
		var top_y: float = float(dk.top_y)
		if alt < top_y - 0.55 or alt > top_y + 2.4: continue
		var yv: float = float(dk.yaw)
		var d := xz - d_xz
		var ca := cos(yv); var sa := sin(yv)
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var hf: Vector2 = dk.half
		if absf(lx) <= hf.x + 0.15 and absf(lz) <= hf.y + 0.15:
			best = maxf(best, top_y)
	return best

func stunt_ramp_normal(xz: Vector2, alt: float) -> Vector3:
	if not visible: return Vector3.UP
	for rm in stunt_ramps:
		var r_xz: Vector2 = rm.xz
		if xz.distance_squared_to(r_xz) > 8.2 * 8.2: continue
		var xinv: Transform3D = rm.xform_inv
		var xf: Transform3D = rm.xform
		var lp: Vector3 = xinv * Vector3(xz.x, alt, xz.y)
		if absf(lp.x) <= 3.05 and absf(lp.z) <= 6.16:
			var frac := clampf((6.16 - lp.z) / 12.32, 0.0, 1.0)
			var deck_w: Vector3 = xf * Vector3(lp.x, frac * 3.15, lp.z)
			if alt >= deck_w.y - 0.65 and alt <= deck_w.y + 3.2:
				var loc_n := Vector3(0.0, 12.32, 3.15).normalized()
				return (xf.basis * loc_n).normalized()
	return Vector3.UP

func camera_blocked(eye: Vector3, pad := 0.0) -> bool:
	if not visible: return false
	var exz := Vector2(eye.x, eye.z)
	for rm in stunt_ramps:
		if exz.distance_squared_to(rm.xz as Vector2) > (8.5 + pad) * (8.5 + pad): continue
		var lp: Vector3 = (rm.xform_inv as Transform3D) * eye
		if absf(lp.x) <= 3.15 + pad and absf(lp.z) <= 6.25 + pad:
			var frac := clampf((6.16 - clampf(lp.z, -6.16, 6.16)) / 12.32, 0.0, 1.0)
			if lp.y >= -1.8 and lp.y <= frac * 3.15 - 0.08 + pad * 0.5:
				return true
	for dk in camp_decks:
		if exz.distance_squared_to(dk.xz as Vector2) > (4.4 + pad) * (4.4 + pad): continue
		var top_y: float = float(dk.top_y)
		if eye.y >= top_y - 3.6 and eye.y <= top_y - 0.06:
			var d := exz - (dk.xz as Vector2)
			var yv: float = float(dk.yaw)
			var ca := cos(yv); var sa := sin(yv)
			var lx := d.x * ca - d.y * sa
			var lz := d.x * sa + d.y * ca
			var hf: Vector2 = dk.half
			if absf(lx) <= hf.x + 0.12 + pad and absf(lz) <= hf.y + 0.12 + pad:
				return true
	for lc in landmark_colliders:
		var r_lc: float = float(lc.r) + pad
		if eye.y >= float(lc.base_y) and eye.y <= float(lc.top_y) and exz.distance_squared_to(lc.xz as Vector2) < r_lc * r_lc:
			return true
	return false

func camp_deck_slide(xz: Vector2, alt: float, radius := 0.4) -> Dictionary:
	if not visible: return {"pos": xz, "hit": false}
	var p := xz
	var hit := false
	for lc in landmark_colliders:
		if alt < float(lc.base_y) or alt > float(lc.top_y): continue
		var c_lc: Vector2 = lc.xz
		var min_d := float(lc.r) + radius
		var diff := p - c_lc
		var d2 := diff.length_squared()
		if d2 < min_d * min_d:
			var d := sqrt(d2)
			p = c_lc + ((diff / d) if d > 0.001 else Vector2.RIGHT) * min_d
			hit = true
	for dk in camp_decks:
		var d_xz: Vector2 = dk.xz
		if p.distance_squared_to(d_xz) > 4.6 * 4.6: continue
		var top_y: float = float(dk.top_y)
		if alt >= top_y - 0.45: continue
		var yv: float = float(dk.yaw)
		var d := p - d_xz
		var ca := cos(yv); var sa := sin(yv)
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var hf: Vector2 = dk.half + Vector2(radius, radius)
		if absf(lx) < hf.x and absf(lz) < hf.y:
			var dx := hf.x - absf(lx)
			var dz := hf.y - absf(lz)
			if dx < dz: lx = signf(lx if lx != 0.0 else 1.0) * hf.x
			else: lz = signf(lz if lz != 0.0 else 1.0) * hf.y
			p = d_xz + Vector2(lx * ca + lz * sa, -lx * sa + lz * ca)
			hit = true
	return {"pos": p, "hit": hit}

func sandstorm_tailwind() -> Vector2:
	if world.map_id != world.MapId.DESERT or sandstorm_level < 0.25:
		return Vector2.ZERO
	return sand_wind_dir * (16.5 * sandstorm_level)

# ----------------------------------------------------------------------
# 6. High-Poly Living Wildlife: Seabirds, Sika Stags, Manta Rays, Astral Tide-Whale!
# ----------------------------------------------------------------------
func _set_vis_range(node: Node, dist: float, no_shadow := true, merge_prefix := ""):
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi: continue
		var mln := mi.name.to_lower()
		if "skywake" in mln or "aero" in mln:
			mi.visible = false
			continue
		if not merge_prefix.is_empty() and mi.mesh:
			var mkey := merge_prefix + ":" + mi.name
			if not _wildlife_meshes.has(mkey):
				_wildlife_meshes[mkey] = Art.merge_flat_mesh(mi.mesh)
			mi.mesh = _wildlife_meshes[mkey]
		mi.visibility_range_end = 22.0 if "face" in mln else dist
		if no_shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_wildlife():
	var rng := RandomNumberGenerator.new()
	rng.seed = 81823

	# A. 24 Articulated Flapping Pacific Albatrosses in 3 Scenic Thermal Flocks!
	var flocks := [
		[Vector3(-190., 96., 180.),  220., 10], # Central Bay Overlook flock (clearly visible from START!)
		[Vector3(-440., 118., -350.),165., 8],  # Grand Waterfall thermal flock
		[Vector3(640., 84., -280.),  195., 6],  # Mirror City coastal marina flock
	]
	for fl in flocks:
		var center: Vector3 = fl[0]
		var rad: float = fl[1]
		var count: int = fl[2]
		for i in count:
			var b: Node3D = SEABIRD_SCENE.instantiate()
			b.scale = Vector3.ONE * rng.randf_range(1.15, 1.55)
			_set_vis_range(b, 220., true, "bird")
			add_child(b)
			var wl := b.find_child("WingL", true, false) as Node3D
			var wr := b.find_child("WingR", true, false) as Node3D
			seabirds.append({
				"node": b, "wl": wl, "wr": wr,
				"center": center, "rad": rad * rng.randf_range(0.75, 1.25),
				"speed": rng.randf_range(0.055, 0.088),
				"phase": float(i) * TAU / float(count) + rng.randf() * 0.4,
				"flap_speed": rng.randf_range(3.6, 5.2),
				"alt_off": rng.randf_range(-14., 18.),
			})

	# B. 14 Graceful Coastal Sika Stags grazing across meadows & maple glades!
	var stag_spots := [
		Vector2(-34., 496.), Vector2(-42., 486.), Vector2(-52., 516.), # Windbell Overlook sunlit meadow right in front of spawn!
		Vector2(-786., 348.), Vector2(-804., 336.), Vector2(-760., 318.), Vector2(-880., 360.), # Crimson Maple Valley!
		Vector2(-118., 396.), Vector2(-132., 382.), # Bay Headland clearing
		Vector2(86., 492.), Vector2(114., 466.),    # East ridge wildflowers
		Vector2(-68., -1180.), Vector2(54., -1192.), Vector2(72., -1210.), # Northern Starfall meadow
	]
	for idx in stag_spots.size():
		var p: Vector2 = stag_spots[idx]
		if world.road_distance(p) < 10.0: continue
		var h: float = world.height(p)
		if h < world.SEA + 2.0 or h > 155.: continue
		var s: Node3D = STAG_SCENE.instantiate()
		var sc := rng.randf_range(0.95, 1.18)
		s.scale = Vector3.ONE * sc
		var home := Vector3(p.x, h - 0.05, p.y)
		s.position = home
		s.rotation.y = rng.randf() * TAU
		# Enforce 100% velvety matte forest deer fur (SPECULAR_DISABLED + roughness=1.0 -> ZERO glossy plastic balloon glare at any angle!)
		for smn in s.find_children("*", "MeshInstance3D", true, false):
			var smi := smn as MeshInstance3D
			if not smi or not smi.mesh: continue
			for si in smi.mesh.get_surface_count():
				var sm := smi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D:
					var sm_n := sm.resource_name.to_lower()
					if "coat" in sm_n or "fur" in sm_n or "cream" in sm_n or "pad" in sm_n:
						var dup := sm.duplicate() as StandardMaterial3D
						dup.roughness = 1.0
						dup.metallic = 0.0
						dup.metallic_specular = 0.0
						dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
						smi.set_surface_override_material(si, dup)
		_set_vis_range(s, 135., true)
		var stag_sh := art.blob(s, Vector2(1.35, 2.20), true)
		stag_sh.position = Vector3(0.0, 0.04, 0.0)
		add_child(s)
		var hn := s.find_child("HeadNeck", true, false) as Node3D
		stags.append({
			"node": s, "head": hn,
			"leg_fl": s.find_child("LegFL", true, false) as Node3D,
			"leg_fr": s.find_child("LegFR", true, false) as Node3D,
			"leg_bl": s.find_child("LegBL", true, false) as Node3D,
			"leg_br": s.find_child("LegBR", true, false) as Node3D,
			"tail": s.find_child("Tail", true, false) as Node3D,
			"home": home, "pos": home,
			"yaw": s.rotation.y, "phase": rng.randf() * TAU, "gait": rng.randf() * TAU, "sc": sc,
			"alert": 0.0, "tamed": false, "alive": true, "respawn_t": 0.0, "mounted": false,
		})

	# C. 6 Bioluminescent Manta Rays (4 Underwater Moon Jellyfish Bay + 2 Ethereal Sky-Mantas!)
	for i in 6:
		var m: Node3D = MANTA_SCENE.instantiate()
		var sky_mode := i >= 4
		m.scale = Vector3.ONE * (2.6 if sky_mode else rng.randf_range(1.15, 1.65))
		_set_vis_range(m, 1800. if sky_mode else 180., true)
		add_child(m)
		mantas.append({
			"node": m, "sky": sky_mode,
			"wl": m.find_child("WingL", true, false) as Node3D,
			"wr": m.find_child("WingR", true, false) as Node3D,
			"tail": m.find_child("Tail", true, false) as Node3D,
			"center": Vector3(-340., 138., -440.) if sky_mode else Vector3(world.REEF_CENTER.x, -4.4 - float(i) * 0.9, world.REEF_CENTER.y),
			"rad": (118. + float(i - 4) * 38.) if sky_mode else (18. + float(i) * 11.),
			"speed": 0.14 if sky_mode else (0.22 + float(i) * 0.03),
			"phase": float(i) * 1.45,
		})

	# D. Legendary Pacific Astral Tide-Whale (cruises central turquoise bay & ascends into clouds in Mist/Rainbow/Aurora!)
	whale_root = WHALE_SCENE.instantiate()
	whale_root.scale = Vector3.ONE * 1.35
	whale_fin_l = whale_root.find_child("FinL", true, false) as Node3D
	whale_fin_r = whale_root.find_child("FinR", true, false) as Node3D
	whale_fluke = whale_root.find_child("TailFluke", true, false) as Node3D
	_set_vis_range(whale_root, 2600., true)
	add_child(whale_root)
	var spray_mat := ShaderMaterial.new()
	spray_mat.shader = SPRAY_GLOW_SHADER
	spray_mat.set_shader_parameter("tint", Vector3(0.55, 0.94, 1.0))
	spray_mat.set_shader_parameter("opacity", 0.34)
	whale_spray = art.mesh_node(whale_root, art.shapes.orb, spray_mat, Vector3(0., 0.8, 4.2))
	whale_spray.scale = Vector3(5.5, 2.2, 11.5)
	whale_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ----------------------------------------------------------------------
# 7. Living Friendly Island NPCs & Cozy Scenic Overlook Camps (人物与营地)
# ----------------------------------------------------------------------
func _tint_npc(root_node: Node, primary: Color, accent: Color, glow: Color):
	# Route all 8 camp NPCs through unified anime_char shader via surface override (ZERO .duplicate() bloat, preserves natural skin/eyes/hair!)
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi or not mi.mesh: continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var sn := src_m.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			sm.resource_name = src_m.resource_name
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in sn or "brow" in sn or "eyeline" in sn or "highlight" in sn or "extra" in sn or "hair" in sn
			sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var mtype := 0
			var tint := src_m.albedo_color
			if "eye" in sn or "highlight" in sn or "lash" in sn or "brow" in sn or "eyeline" in sn:
				mtype = 3
			elif "hair" in sn:
				mtype = 2
			elif "skin" in sn or "face" in sn or "body" in sn or "mouth" in sn:
				mtype = 1
			elif "visor" in sn or "glow" in sn or "emiss" in sn:
				mtype = 4
				sm.set_shader_parameter("emissive_col", glow)
				sm.set_shader_parameter("emissive_strength", 2.0)
			elif "pack" in sn or "trim" in sn or "accent" in sn:
				tint = tint.lerp(accent, 0.55)
			else:
				tint = tint.lerp(primary, 0.55)
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.58))
			sm.set_shader_parameter("rim_strength", 0.34)
			mi.set_surface_override_material(s, sm)

func _build_npcs_and_camps():
	# [pos2, yaw_deg, runner_idx, has_camp_deck, primary_col, accent_col, glow_col, title, [lines...]]
	var roster := [
		[Vector2(-20., 582.), 158.0, 0, true,  Color("5c8f6e"), Color("e8c474"), Color("6ef8e4"), "植物学者 · 林溪", [
			"清晨起雾时，风铃湾对岸的苍澜瀑布会浮起一道彩虹。",
			"山坡草丛里的梅花鹿不怕温柔走近的人，只有冲刺才会惊动它们。",
			"战斗时瞅准守卫红圈收紧的瞬间按 Q，可以触发「流风闪避」瞬间回满风能！"
		]],
		[Vector2(-816., 304.), 32.0, 1, true,  Color("b84c32"), Color("f0c878"), Color("ffd46e"), "水文画师 · 秋岚", [
			"沿着丹枫溪流滑翔，能看到成群的梅花鹿在红叶下饮水。",
			"入夜之后草丛间的蝴蝶会隐去，换作暖金色的流萤在枫谷飘舞。",
			"用流岚刀连斩第三段重斩，能劈出双层金青刀气，伤害提升六成！"
		]],
		[Vector2(-820., -780.), 145.0, 0, true, Color("d8e6f4"), Color("d94832"), Color("7ce8ff"), "冰川观测员 · 霜羽", [
			"日落时抬头看霜冠岭顶，整片雪峰都会染上玫瑰金的霞光！",
			"在雪山顶靠近营地篝火按 E 烤火歇息，可以立刻恢复全部生命与体力。",
			"极昼光矛（6 号武器）蓄力穿透时，沿途会炸开四道超音速光环。"
		]],
		[Vector2(1042., 926.), -55.0, 1, true, Color("c47e42"), Color("f0e2c4"), Color("ffad4c"), "地质勘探员 · 岩鸣", [
			"赤霞荒峡的天然石拱记录了千万年的风蚀，夜晚篝火很暖。",
			"暴雨天这里的红岩和公路会泛起湿润反光，落雷也常劈向高脊。",
			"遇到强敌围攻时，按 8 号潮生铃展开结界，圈内能稳稳挡下敌袭！"
		]],
		[Vector2(506., -338.), -120.0, 0, true, Color("48627a"), Color("e8b854"), Color("64f0ff"), "海港建筑师 · 镜明", [
			"天黑后镜海城的雨夜霓虹与海面倒影，是整座群岛最美的风景。",
			"开着赤隼按 F 展开 VTOL 涵道飞翼，可以从镜海主塔间穿云掠过！",
			"按 F5 切换不同天象，按 T 拨动昼夜，整座群岛会展现截然不同的光影。"
		]],
		[Vector2(-245., 398.), 140.0, 1, false, Color("3c828c"), Color("d8edf2"), Color("66ffe8"), "海洋生物学家 · 汐音", [
			"听，海湾深处星潮巨鲸在歌唱——极光或晨雾时它甚至会跃入云海！",
			"潜入中央海湾的沉月水母湾，还能遇见发光的远古石拱与深海魔鬼鱼。",
			"滑翔冲进瀑布水雾，清凉的上升气流会把你托举到悬崖之巅。"
		]],
		[Vector2(24., -1246.), 175.0, 0, false, Color("4e4682"), Color("f2cf70"), Color("b89cff"), "星象研究员 · 观星", [
			"按 F5 切换极光或晨雾，按 T 拨动时间，整座群岛会展现截然不同的画卷。",
			"轨道环站与六座风塔共振后，垂星圣殿的终极守卫就会苏醒。",
			"惊雷拳三连击的最后一拳会释放双向冲击波，适合近身破防！"
		]],
		[Vector2(752., -458.), 25.0, 1, false, Color("728290"), Color("eb7844"), Color("70f4ff"), "环岛旅人 · 驰风", [
			"从风铃坡展翼滑翔到瀑布水雾里，上升气流会把你托上悬崖顶端！",
			"上车后按 R 可以开启 8.97 公里环岛计时赛，漂移过弯超级爽快。",
			"星弦弓拉满弓弦时，箭尖的光环会收束成耀眼金星，伤害暴涨！"
		]],
	]
	for idx in roster.size():
		var cfg: Array = roster[idx]
		# Keep Pacific-only Mirror City & Bay biologist NPCs isolated to Map 0 Pacific Archipelago!
		if world.map_id != world.MapId.PACIFIC and idx in [4, 5, 7]: continue
		var p: Vector2 = cfg[0]
		var yaw: float = deg_to_rad(float(cfg[1]))
		var h: float = world.height(p)
		if h < world.SEA + 1.0: continue
		if not cfg[3] and world.map_id == world.MapId.PACIFIC and world.in_city(p):
			var rel_c: Vector2 = (p - world.CITY).abs()
			if rel_c.x >= 14.5 and rel_c.x <= 45.5 and rel_c.y >= 14.5 and rel_c.y <= 45.5:
				h += 0.19
		var base := Vector3(p.x, h, p.y)
		var deck_y := 0.0
		if cfg[3]:
			# Elevate camp_deck cleanly to highest corner so pilings (-3.65m) anchor deeply and ZERO dirt hill swallows deck/campfire!
			var max_ch := h
			for cx_d: float in [-2.56, 2.56]:
				for cz_d: float in [-1.85, 1.85]:
					var rp_d := p + Vector2(cx_d * cos(yaw) + cz_d * sin(yaw), -cx_d * sin(yaw) + cz_d * cos(yaw))
					max_ch = maxf(max_ch, world.height(rp_d))
			base = Vector3(p.x, max_ch + 0.06, p.y)
			art.stamp_glb("camp_deck", base, Vector3.ONE, Vector3(0., yaw, 0.), 360., false)
			deck_y = 0.24
			camp_decks.append({"xz": p, "yaw": yaw, "top_y": base.y + deck_y, "half": Vector2(2.56, 1.85)})
			var fire_pos := base + Basis.from_euler(Vector3(0., yaw, 0.)) * Vector3(-1.45, 0.45, -0.15)
			camp_spots.append(fire_pos)
			# Warm cozy campfire / lantern OmniLight glowing warmly at dusk & night!
			var cl := OmniLight3D.new()
			cl.position = base + Basis.from_euler(Vector3(0., yaw, 0.)) * Vector3(-1.55, 1.65, -0.85)
			cl.light_color = Color("ff9e44")
			cl.light_energy = 0.0
			cl.omni_range = 18.0
			cl.omni_attenuation = 1.25
			cl.shadow_enabled = false
			cl.distance_fade_enabled = true
			cl.distance_fade_begin = 55.0
			cl.distance_fade_length = 20.0
			cl.visible = false
			add_child(cl)
			camp_lights.append(cl)
		var npc_root := Node3D.new()
		var npc_node: Node3D = NPC_SCENES[int(cfg[2])].instantiate()
		if int(cfg[2]) == 1:
			npc_node.scale = Vector3.ONE * 0.965
		_tint_npc(npc_node, cfg[4], cfg[5], cfg[6])
		var stand_off := Basis.from_euler(Vector3(0., yaw, 0.)) * Vector3(0.45, deck_y, 0.25) if cfg[3] else Vector3.ZERO
		var npc_pos := base + stand_off
		npc_root.position = npc_pos
		npc_root.rotation.y = yaw
		_set_vis_range(npc_node, 95., true)
		var n_shad := art.blob(npc_root, Vector2(0.95, 0.95))
		n_shad.position.y = 0.045
		n_shad.visibility_range_end = 95.0
		npc_root.add_child(npc_node)
		add_child(npc_root)
		# Play smooth built-in Mixamo Idle skeletal animation in deterministic manual mode (zero additive bone drift!)
		var ap: AnimationPlayer = null
		var aps := npc_node.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			ap = aps[0] as AnimationPlayer
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for aname in ap.get_animation_list():
				if String(aname).to_lower() == "idle":
					var anim := ap.get_animation(aname)
					if anim: anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(aname)
					ap.advance(float(idx) * 0.73)
					break
		var skel: Skeleton3D = null
		var skels := npc_node.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty(): skel = skels[0] as Skeleton3D
		npcs.append({
			"node": npc_root, "mesh_node": npc_node, "pos": npc_pos, "base_yaw": yaw,
			"ap": ap, "skel": skel, "head_b": skel.find_bone("J_Bip_C_Head") if skel else -1,
			"title": String(cfg[7]), "lines": cfg[8], "cursor": 0,
		})

# ----------------------------------------------------------------------
# Real-Time Living Animation Loop (called from Island.tick)
# ----------------------------------------------------------------------
func animate_stag_gait(s: Dictionary, dt: float, spd: float, is_riding := false):
	var node: Node3D = s.node
	if not is_instance_valid(node): return
	var aspd := absf(spd)
	var move_w := clampf(aspd / 2.2, 0.0, 1.0)
	var gallop_w := smoothstep(5.5, 13.5, aspd)
	# Signed speed-synced hoof stride phase (ZERO reverse moonwalk & ZERO idle drift!)
	var gph: float = float(s.get("gait", 0.0)) + (dt * clampf(spd, -10.0, 22.0) * 1.42 if aspd >= 0.05 else 0.0)
	s["gait"] = gph
	var ease := minf(1.0, dt * 12.0)
	var amp := lerpf(0.50, 0.88, gallop_w) * move_w
	var fl: Node3D = s.get("leg_fl") as Node3D
	var fr: Node3D = s.get("leg_fr") as Node3D
	var bl: Node3D = s.get("leg_bl") as Node3D
	var br: Node3D = s.get("leg_br") as Node3D
	# Diagonal trot blends cleanly into 4-beat rotary gallop (front pair led, hind pair driving opposite)!
	var fl_t := sin(gph) * amp
	var fr_t := lerpf(sin(gph + PI), sin(gph + 0.45), gallop_w) * amp
	var bl_t := sin(gph + PI) * amp * 1.06
	var br_t := lerpf(sin(gph), sin(gph + PI + 0.45), gallop_w) * amp * 1.06
	if fl: fl.rotation.x = lerpf(fl.rotation.x, fl_t, ease)
	if fr: fr.rotation.x = lerpf(fr.rotation.x, fr_t, ease)
	if bl: bl.rotation.x = lerpf(bl.rotation.x, bl_t, ease)
	if br: br.rotation.x = lerpf(br.rotation.x, br_t, ease)
	# Organic spine pitch rock during gallop bounding (+X lifts front chest up as forelegs reach forward!)
	# Guard with `not is_riding` so hillside slope Basis applied by `game.gd` is never clobbered!
	if not is_riding:
		var pitch_t := sin(gph - 0.45) * lerpf(0.025, 0.11, gallop_w) * move_w
		node.rotation.x = lerpf(node.rotation.x, pitch_t, ease)
	var hn: Node3D = s.get("head") as Node3D
	if hn and (is_riding or move_w > 0.12):
		# Negative X stretches neck gracefully forward during gallop; rhythmic bob counter-balances stride!
		var head_t := -0.06 - 0.16 * gallop_w + sin(gph - 0.72) * 0.13 * move_w
		hn.rotation.x = lerpf(hn.rotation.x, head_t, minf(1.0, dt * 9.0))
		hn.rotation.y = lerpf(hn.rotation.y, sin(time * 2.8 + float(s.phase)) * 0.06 * (1.0 - gallop_w), minf(1.0, dt * 6.0))
	var tl: Node3D = s.get("tail") as Node3D
	if tl:
		# Negative X raises white alarm flag tail during flee/gallop; gentle lateral swish when calm!
		var flag_lift := maxf(float(s.get("alert", 0.0)) * 0.75, move_w)
		tl.rotation.x = lerpf(tl.rotation.x, lerpf(0.14, -0.58, flag_lift), ease)
		tl.rotation.y = sin(time * (4.5 if move_w > 0.2 else 2.1) + float(s.phase)) * (0.24 if move_w > 0.2 else 0.16)

static func clear_caches():
	EcologyBiomeBuilder.clear_caches()
	_wildlife_meshes.clear()

func _exit_tree():
	snow_mat = null
	rain_mat = null
	sand_mat = null
	critters_mat = null
	godray_mat = null
	river_mat = null
	falls_mat = null
	mist_mat = null
	bolt_mat = null
	_wildlife_meshes.clear()

func tick(dt: float, eye: Vector3, player_stealth := false, in_interior := false):
	if not visible: return
	time += dt
	var day: float = world.light_level
	var dusk: float = world.twilight
	var dawn: float = world.dawn_level
	var storm: float = 1.0 if world.weather == world.Weather.STORM else 0.0
	var raining: bool = world.is_raining() if world.has_method("is_raining") else (world.weather == world.Weather.STORM and world.map_id == world.MapId.PACIFIC)
	var mist: float = 1.0 if world.weather == world.Weather.MIST else 0.0
	var rainbow: float = 1.0 if world.weather == world.Weather.RAINBOW else 0.0
	var aurora: float = 1.0 if world.weather == world.Weather.AURORA else 0.0
	if falls_mat:
		falls_mat.set_shader_parameter("day", day)
		falls_mat.set_shader_parameter("dusk", dusk)
	if mist_mat:
		mist_mat.set_shader_parameter("day", day)
		mist_mat.set_shader_parameter("dusk", dusk)

	# 1. Volumetric God-Rays (radiant at Dawn, Morning Mist, Rainbow & Golden Sunset!)
	if godray_mat:
		var ray_str := clampf((0.42 + 0.58 * dusk + 0.65 * mist + 0.45 * rainbow) * (0.25 + 0.75 * day) * (1.0 - storm * 0.92), 0.0, 1.35)
		if aurora > 0.5 and day < 0.35:
			ray_str = 0.65
			godray_mat.set_shader_parameter("ray_color", Vector3(0.28, 0.96, 0.82))
		else:
			var rc := Vector3(1.0, 0.94, 0.78).lerp(Vector3(1.0, 0.66, 0.46), clampf(dusk * 0.85, 0.0, 1.0))
			rc = rc.lerp(Vector3(1.0, 0.74, 0.78), dawn * 0.55)
			godray_mat.set_shader_parameter("ray_color", rc)
		godray_mat.set_shader_parameter("strength", ray_str)
		for rn in godray_nodes:
			rn.visible = ray_str > 0.05 and not world.underwater_active

	# 2. River & Butterflies/Fireflies shader state
	if river_mat:
		river_mat.set_shader_parameter("day", day)
		river_mat.set_shader_parameter("dusk", dusk)
	if critters_mat:
		critters_mat.set_shader_parameter("day", day)
		critters_mat.set_shader_parameter("storm", storm)
		critters_node.visible = not world.underwater_active and not in_interior and world.map_id == world.MapId.PACIFIC

	# 3. High-Altitude Alpine Snowfall & Dynamic 3D Slanted Storm Rain Streaks (biome-isolated & sheltered indoors!)
	var outdoors: bool = (not bool(world.underwater_active)) and (not in_interior)
	var cur_bname := biome_name(eye, false)
	if snow_node:
		var allow_snow: bool = outdoors and int(world.map_id) != int(world.MapId.DESERT) and cur_bname != "赤霞荒峡"
		var snow_int := ((0.92 if world.map_id == world.MapId.FROST else clampf((eye.y - 128.0) / 34.0, 0.0, 1.0)) if allow_snow else 0.0)
		snow_node.visible = snow_int > 0.02
		if snow_node.visible:
			snow_mat.set_shader_parameter("intensity", snow_int)
	if rain_node:
		var rain_int := (1.0 if (raining and outdoors) else 0.0)
		rain_node.visible = rain_int > 0.05
		if rain_node.visible:
			rain_mat.set_shader_parameter("intensity", rain_int)

	# 3B. Crimson Sun Badlands Dynamic Amber Sandstorm Gusts (intensifies during STORM instead of rain streaks!)
	if sand_node:
		var storm_sand := 0.35 if storm > 0.5 else 0.0
		sandstorm_level = clampf(0.58 + 0.42 * sin(time * 0.16 + 0.8) + storm_sand, 0.0, 1.0) if (world.map_id == world.MapId.DESERT and outdoors) else 0.0
		sand_node.visible = sandstorm_level > 0.05
		if sand_node.visible:
			sand_mat.set_shader_parameter("intensity", sandstorm_level)
	for rm in stunt_ramps:
		if float(rm.cd) > 0.0:
			rm.cd = maxf(0.0, float(rm.cd) - dt)

	# 4. 3D Branching Storm Lightning Bolt Flicker
	if bolt_flash > 0.0:
		bolt_flash = maxf(0.0, bolt_flash - dt * 3.8)
		var flick := 1.0 if (bolt_flash > 0.72 or (bolt_flash > 0.28 and bolt_flash < 0.48)) else 0.22
		bolt_root.visible = bolt_flash > 0.04 and storm > 0.5
		if bolt_mat:
			bolt_mat.emission_energy_multiplier = 9.5 * bolt_flash * flick

	# 5. Waterfall Plunge Mist Billow
	for i in mist_plumes.size():
		var mp: Node3D = mist_plumes[i]
		mp.rotation.y = time * (0.28 + float(i) * 0.05)

	# 6. Articulated Flapping Pacific Albatross Flocks!
	for b in seabirds:
		var ang: float = time * b.speed + b.phase
		var c: Vector3 = b.center
		var r: float = b.rad
		var bob: float = sin(time * 0.85 + b.phase * 2.0) * 5.2
		var pos := Vector3(c.x + cos(ang) * r, c.y + b.alt_off + bob, c.z + sin(ang) * r)
		var node: Node3D = b.node
		node.position = pos
		# Model forward is -Z -> tangent of circle (cos a, sin a) is (-sin a, cos a); negative Z banks INWARD into right turn!
		node.rotation.y = atan2(sin(ang), -cos(ang))
		node.rotation.z = -0.22 + sin(time * 0.7 + b.phase) * 0.08
		var glide_cycle := sin(time * 0.55 + b.phase)
		var flap := sin(time * b.flap_speed + b.phase * 3.0) * (0.48 if glide_cycle > -0.25 else 0.06)
		if b.wl: b.wl.rotation.z = -flap
		if b.wr: b.wr.rotation.z = flap

	# 7. Graceful Sika Stag Grazing, Stealth Taming & Hunting Respawn!
	for s in stags:
		var node: Node3D = s.node
		if not is_instance_valid(node): continue
		if not bool(s.get("alive", true)):
			var dt_rem := float(s.get("death_t", 0.0))
			if dt_rem > 0.0:
				dt_rem = maxf(0.0, dt_rem - dt)
				s["death_t"] = dt_rem
				var collapse := 1.0 - (dt_rem / 0.55)
				var ease_c := smoothstep(0.0, 1.0, collapse)
				node.rotation.z = lerpf(0.0, PI * 0.48, ease_c)
				node.position.y = float(s.pos.y) - 0.34 * ease_c
				node.scale = Vector3.ONE * lerpf(float(s.get("sc", 1.0)), float(s.get("sc", 1.0)) * 0.88, ease_c)
				if dt_rem <= 0.0:
					node.visible = false
			s.respawn_t = maxf(0.0, float(s.get("respawn_t", 0.0)) - dt)
			if float(s.respawn_t) <= 0.0:
				s.alive = true
				s.tamed = false
				s.mounted = false
				s["death_t"] = 0.0
				s.pos = s.home
				node.position = s.home
				node.rotation = Vector3(0.0, float(s.get("phase", 0.0)), 0.0)
				node.scale = Vector3.ONE * float(s.get("sc", 1.0))
				node.visible = true
			continue
		if bool(s.get("mounted", false)):
			continue
		var dist := eye.distance_to(s.pos)
		if dist > 215.0: continue
		var calm: bool = bool(s.get("tamed", false)) or player_stealth
		# Gentle graze cycle when calm; lifts head & turns attentively if player comes near!
		var wants_alert := 1.0 if (dist < 24.0 and not calm) else (0.35 if dist < 10.0 else 0.0)
		s.alert = lerpf(s.alert, wants_alert, minf(1.0, dt * 3.2))
		var graze: float = (0.5 + 0.5 * sin(time * 0.55 + float(s.phase))) * (1.0 - float(s.alert))
		# Smooth bounding escape when frightened OR if noisy standing player rushes close (<8.5m) — stealth approach stays calm for BotW taming!
		var ft := maxf(0.0, float(s.get("flee_t", 0.0)) - dt)
		s["flee_t"] = ft
		var move_spd := 0.0
		if ft > 0.0 or (dist < 8.5 and not calm):
			var away: Vector2 = Vector2(s.get("flee_vel", Vector2.ZERO)) if ft > 0.0 else Vector2(s.pos.x - eye.x, s.pos.z - eye.z).normalized() * 5.8
			if away.length_squared() < 0.04: away = Vector2.RIGHT * 5.8
			var cur_2d := Vector2(s.pos.x, s.pos.z)
			var target_2d: Vector2 = world.slide(cur_2d, away * dt, float(s.pos.y) + 0.4, 0.72)
			if target_2d.distance_to(Vector2(s.home.x, s.home.z)) < 32.0 and world.road_distance(target_2d) > 8.5 and world.slope(target_2d).y >= 0.62:
				var nh: float = world.height(target_2d)
				if nh > world.SEA + 2.0:
					move_spd = target_2d.distance_to(cur_2d) / maxf(0.005, dt)
					s.pos = Vector3(target_2d.x, nh - 0.04, target_2d.y)
					var target_yaw := atan2(-away.x, -away.y)
					node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 6.5))
		var want_hop := maxf(0.0, sin(float(s.get("gait", 0.0)))) * (0.22 if ft > 0.0 else 0.14) * clampf(move_spd / 2.2, 0.0, 1.0)
		var cur_hop := lerpf(float(s.get("hop_y", 0.0)), want_hop, minf(1.0, dt * 12.0))
		s["hop_y"] = cur_hop
		node.position = Vector3(s.pos.x, s.pos.y + cur_hop, s.pos.z)
		if move_spd < 0.2 and s.head:
			# Negative X dips neck smoothly DOWNWARD toward grass in Godot -Z forward space!
			s.head.rotation.x = lerpf(s.head.rotation.x, lerpf(0.06, -0.78, graze), minf(1.0, dt * 5.5))
			s.head.rotation.y = sin(time * 0.9 + s.phase) * 0.20 * (0.4 + 0.6 * s.alert)
		animate_stag_gait(s, dt, move_spd, false)

	# 8. Bioluminescent Pelagic & Ethereal Sky Manta Rays!
	var sky_wonder := clampf(aurora + rainbow * 0.85 + mist * 0.85 + dusk * 0.45, 0.0, 1.0)
	for m in mantas:
		var mn: Node3D = m.node
		if m.sky:
			mn.visible = sky_wonder > 0.15 and not world.underwater_active
			if not mn.visible: continue
		var ang: float = time * m.speed + m.phase
		var c: Vector3 = m.center
		var r: float = m.rad
		var pos := Vector3(c.x + cos(ang) * r, c.y + sin(time * 0.9 + m.phase) * (6.5 if m.sky else 1.2), c.z + sin(ang) * r)
		mn.position = pos
		mn.rotation.y = atan2(sin(ang), -cos(ang))
		# Negative Z banks INWARD into right-turning orbit (matching whale & aerodynamic banking!)
		mn.rotation.z = -0.18 + sin(time * 1.4 + m.phase) * 0.12
		mn.rotation.x = cos(time * 0.9 + m.phase) * 0.10
		# Graceful articulated hydrofoil pectoral wing-flapping & trailing whip-tail undulation!
		var m_flap := sin(time * (2.4 if m.sky else 3.1) + float(m.phase) * 2.0) * 0.34
		if m.get("wl"): (m.wl as Node3D).rotation.z = -m_flap
		if m.get("wr"): (m.wr as Node3D).rotation.z = m_flap
		if m.get("tail"): (m.tail as Node3D).rotation.x = sin(time * (2.4 if m.sky else 3.1) + float(m.phase) * 2.0 - 1.05) * 0.20

	# 9. Legendary Pacific Astral Tide-Whale (breaches turquoise bay -> ascends into sky in Mist/Rainbow/Aurora!)
	if whale_root:
		var wang := time * 0.042 + 0.65
		var sky_ascend := clampf(aurora + rainbow * 0.9 + mist * 0.9, 0.0, 1.0)
		var center_xz := Vector2(-285., -105.).lerp(Vector2(-340., -420.), sky_ascend)
		var rad := lerpf(155.0, 210.0, sky_ascend)
		var wx := center_xz.x + cos(wang) * rad
		var wz := center_xz.y + sin(wang) * rad
		# Smooth majestic surfacing breach arc in ocean -> serene soaring wave in clouds!
		var ocean_y: float = world.SEA - 2.6 + sin(time * 0.24) * 5.4
		var sky_y: float = 112.0 + sin(time * 0.32) * 24.0
		var wy := lerpf(ocean_y, sky_y, sky_ascend)
		var vy_slope := lerpf(cos(time * 0.24) * 0.34, cos(time * 0.32) * 0.18, sky_ascend)
		whale_root.position = Vector3(wx, wy, wz)
		whale_root.rotation.y = atan2(sin(wang), -cos(wang))
		whale_root.rotation.x = clampf(vy_slope, -0.36, 0.36)
		whale_root.rotation.z = -0.14 + sin(time * 0.4) * 0.08
		# Majestic vertical tail-fluke propulsion strokes & sweeping pectoral flipper glides!
		var w_stroke := sin(time * 1.15)
		if whale_fluke: whale_fluke.rotation.x = w_stroke * 0.34
		if whale_fin_l: whale_fin_l.rotation.z = -0.10 - w_stroke * 0.16
		if whale_fin_r: whale_fin_r.rotation.z = 0.10 + w_stroke * 0.16
		if whale_spray:
			whale_spray.visible = wy > world.SEA - 1.5

	# 10. Friendly Living NPCs turn gently to greet nearby player + Campfire warm night glow!
	var night_warmth := clampf(1.0 - day + dusk * 0.65, 0.0, 1.0)
	for i in camp_lights.size():
		var flk := 0.86 + 0.14 * sin(time * 7.8 + float(i) * 2.1) + 0.08 * cos(time * 13.4 + float(i))
		var e := night_warmth * 3.8 * flk
		camp_lights[i].visible = e > 0.03
		if camp_lights[i].visible:
			camp_lights[i].light_energy = e
	for npc in npcs:
		var d := eye.distance_to(npc.pos)
		if d > 165.0: continue
		var node: Node3D = npc.node
		var pt := maxf(0.0, float(npc.get("parry_t", 0.0)) - dt)
		npc["parry_t"] = pt
		var target_yaw: float = npc.base_yaw
		if d < 14.0:
			var to_p := Vector2(eye.x - npc.pos.x, eye.z - npc.pos.z)
			if to_p.length_squared() > 0.25:
				target_yaw = atan2(-to_p.x, -to_p.y)
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 4.5))
		# Tilt ONLY child mesh container so root ground shadow blob NEVER lifts off the deck!
		var mesh_nd: Node3D = npc.get("mesh_node", node) as Node3D
		if is_instance_valid(mesh_nd):
			mesh_nd.rotation.x = lerpf(mesh_nd.rotation.x, 0.18 * sin(clampf(pt / 0.85, 0.0, 1.0) * PI), minf(1.0, dt * 12.0))
		var ap: AnimationPlayer = npc.get("ap", null)
		var skel: Skeleton3D = npc.get("skel", null)
		if ap and d < 72.0:
			ap.advance(dt)
			if skel:
				var ar_i: int = int(npc.get("arm_r", -2))
				var er_i: int = int(npc.get("elb_r", -2))
				var al_i: int = int(npc.get("arm_l", -2))
				var el_i: int = int(npc.get("elb_l", -2))
				if ar_i == -2:
					ar_i = skel.find_bone("J_Bip_R_UpperArm")
					er_i = skel.find_bone("J_Bip_R_LowerArm")
					al_i = skel.find_bone("J_Bip_L_UpperArm")
					el_i = skel.find_bone("J_Bip_L_LowerArm")
					npc["arm_r"] = ar_i; npc["elb_r"] = er_i
					npc["arm_l"] = al_i; npc["elb_l"] = el_i
				if pt > 0.05:
					var pw := clampf(pt * 1.5, 0.0, 1.0)
					if ar_i >= 0: skel.set_bone_pose_rotation(ar_i, skel.get_bone_pose_rotation(ar_i).slerp(Quaternion.from_euler(Vector3(0.32, 0.85, -0.45)), pw * 0.9))
					if er_i >= 0: skel.set_bone_pose_rotation(er_i, skel.get_bone_pose_rotation(er_i).slerp(Quaternion.from_euler(Vector3(0.0, 1.48, 0.0)), pw * 0.9))
					if al_i >= 0: skel.set_bone_pose_rotation(al_i, skel.get_bone_pose_rotation(al_i).slerp(Quaternion.from_euler(Vector3(0.28, -0.78, 0.42)), pw * 0.9))
					if el_i >= 0: skel.set_bone_pose_rotation(el_i, skel.get_bone_pose_rotation(el_i).slerp(Quaternion.from_euler(Vector3(0.0, -1.42, 0.0)), pw * 0.9))
				elif d < 6.5:
					var wv := clampf((6.5 - d) / 2.2, 0.0, 1.0)
					var w_osc := sin(time * 7.2 + float(npc.get("phase", 0.0))) * 0.22
					if ar_i >= 0: skel.set_bone_pose_rotation(ar_i, skel.get_bone_pose_rotation(ar_i).slerp(Quaternion.from_euler(Vector3(0.32, 0.36, 0.70 + w_osc)), wv * 0.65))
					if er_i >= 0: skel.set_bone_pose_rotation(er_i, skel.get_bone_pose_rotation(er_i).slerp(Quaternion.from_euler(Vector3(0.0, 1.24 + w_osc * 0.4, 0.0)), wv * 0.65))
				var hb: int = int(npc.get("head_b", -1))
				if hb >= 0:
					var want_lk := Quaternion.IDENTITY
					if d < 14.0:
						var to_lk := (eye + Vector3.UP * 1.45) - (node.global_position + Vector3.UP * 1.48)
						if to_lk.length_squared() > 0.25:
							var loc_lk := node.global_basis.transposed() * to_lk.normalized()
							if loc_lk.z < 0.42:
								var lk_yaw := clampf(atan2(-loc_lk.x, -loc_lk.z), -0.52, 0.52)
								var lk_pitch := clampf(asin(clampf(loc_lk.y, -0.5, 0.55)), -0.28, 0.38)
								want_lk = Quaternion.from_euler(Vector3(lk_pitch, lk_yaw, 0.0))
					var cur_lk: Quaternion = npc.get("head_q", Quaternion.IDENTITY)
					cur_lk = cur_lk.slerp(want_lk, 1.0 - exp(-dt * 8.0))
					npc["head_q"] = cur_lk
					if absf(cur_lk.w) < 0.9999:
						skel.set_bone_pose_rotation(hb, skel.get_bone_pose_rotation(hb) * cur_lk)
