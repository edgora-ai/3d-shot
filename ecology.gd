extends Node3D

const Art = preload("res://art.gd")
const SEABIRD_SCENE = preload("res://assets/wildlife/seabird_pro.glb")
const STAG_SCENE = preload("res://assets/wildlife/stag_deer.glb")
const MANTA_SCENE = preload("res://assets/wildlife/manta_ray.glb")
const WHALE_SCENE = preload("res://assets/wildlife/whale_sky.glb")
const NPC_SCENES = [
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]

const GODRAY_SHADER = preload("res://shaders/godray.gdshader")
const SNOW_SHADER = preload("res://shaders/snow.gdshader")
const RIVER_SHADER = preload("res://shaders/river.gdshader")
const FALLS_SHADER = preload("res://shaders/falls.gdshader")
const CRITTERS_SHADER = preload("res://shaders/critters.gdshader")

var world: Node3D
var art: Art
var time := 0.0

# Atmospheric & Weather VFX
var snow_node: MultiMeshInstance3D
var snow_mat: ShaderMaterial
var sand_node: MultiMeshInstance3D
var sand_mat: ShaderMaterial
var sandstorm_level := 0.0
var sand_wind_dir := Vector2(0.84, -0.54).normalized()
var stunt_ramps: Array[Dictionary] = []
var critters_node: MultiMeshInstance3D
var critters_mat: ShaderMaterial
var godray_mat: ShaderMaterial
var river_mat: ShaderMaterial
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
var whale_spray: MeshInstance3D

# Friendly Living Island NPCs & Campfire Lights
var npcs: Array[Dictionary] = []
var camp_lights: Array[OmniLight3D] = []
var camp_spots: Array[Vector3] = []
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
	# Distance-cull small ecology accents without touching waterfalls, rivers, landmarks or Sky Whale!
	for mi_n in find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi: continue
		if mi.visibility_range_end <= 0.0:
			var aabb_sz := mi.get_aabb().size.length()
			if aabb_sz < 16.0:
				mi.visibility_range_end = 260.0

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

func frighten_stags(origin: Vector3, radius: float):
	for s in stags:
		var sp: Vector3 = s.pos
		if sp.distance_to(origin) < radius:
			s.alert = 1.0
			var away := Vector2(sp.x - origin.x, sp.z - origin.z)
			if away.length_squared() < 0.1: away = Vector2.RIGHT
			away = away.normalized()
			var cand := Vector2(sp.x, sp.z) + away * 5.5
			var nh: float = world.height(cand)
			if nh > world.SEA + 1.5 and world.road_distance(cand) > 9.0:
				s.pos = Vector3(cand.x, nh - 0.05, cand.y)
				(s.node as Node3D).position = s.pos
				(s.node as Node3D).rotation.y = atan2(-away.x, -away.y)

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
# 1. Monumental Biome Landmarks (Glacial Ice Spires, Red-Rock Arches, Coastal Blossoms)
# ----------------------------------------------------------------------
func _build_biome_landmarks():
	var rng := RandomNumberGenerator.new()
	rng.seed = 70711
	# A. Frost Crown Alpine Snow Peaks: Dramatic Glacial Ice & Frosted Basalt Spires!
	var snow_spots := [
		Vector2(-1042., -1058.), Vector2(-934., -956.), Vector2(-1145., -920.),
		Vector2(-1078., -842.), Vector2(-958., -752.), Vector2(-1008., -1135.),
		Vector2(-872., -884.), Vector2(-1182., -1024.), Vector2(-912., -1068.),
		Vector2(-1096., -744.), Vector2(-888., -786.), Vector2(-996., -696.),
	]
	for p in snow_spots:
		if world.road_distance(p) < 22. or p.distance_to(Vector2(-820., -780.)) < 34.: continue
		var h: float = world.height(p)
		if h < 148.: continue
		var sc := rng.randf_range(1.6, 3.0)
		art.stamp_glb("snow_crag", Vector3(p.x, h - 1.5, p.y), Vector3(sc, sc * rng.randf_range(0.95, 1.40), sc), Vector3(0., rng.randf() * TAU, 0.), 2600., false)

	# B. Barren Red-Rock Canyon (赤霞台): Monumental Stratified Sandstone Natural Arches (deep bedrock roots!)
	var arch_spots := [
		[Vector2(1235., 1068.), 1.55, 0.45],
		[Vector2(1176., 826.), 1.35, -0.72],
		[Vector2(968., 1148.), 1.50, 1.15],
		[Vector2(1318., 958.), 1.25, 0.18],
		[Vector2(1118., 1122.), 1.40, -1.05],
		[Vector2(1010., 848.), 1.20, 0.85],
		[Vector2(1284., 840.), 1.30, 1.50],
	]
	for cfg in arch_spots:
		var p: Vector2 = cfg[0]
		if world.road_distance(p) < 24.: continue
		var h: float = world.height(p)
		var sc: float = cfg[1]
		art.stamp_glb("mesa_arch", Vector3(p.x, h - 2.6, p.y), Vector3.ONE * sc, Vector3(0., float(cfg[2]), 0.), 2400., false)

	# C. Dreamy Coastal Sakura Blossom Groves (only on Map 0 Pacific Archipelago!)
	if world.map_id != world.MapId.PACIFIC: return
	var blossom_spots := [
		[Vector2(-24., 590.), 11.2], [Vector2(-38., 548.), 12.6], [Vector2(30., 566.), 11.8],
		[Vector2(-56., 492.), 13.4], [Vector2(44., 456.), 12.2], [Vector2(-18., 440.), 11.5],
		[Vector2(-460., -414.), 16.5], [Vector2(-408., -418.), 15.8], [Vector2(-516., -390.), 15.2],
		[Vector2(-818., 300.), 13.5], [Vector2(-872., 284.), 12.8],
		[Vector2(664., -336.), 12.2], [Vector2(702., -368.), 11.6], [Vector2(742., -442.), 11.4],
		[Vector2(818., -518.), 11.8], [Vector2(652., -476.), 12.0],
	]
	for bcfg in blossom_spots:
		var p: Vector2 = bcfg[0]
		if world.road_distance(p) < 11.5: continue
		var h: float = world.height(p)
		if h < world.SEA + 1.5: continue
		var sz: float = bcfg[1]
		art.stamp_glb("blossom", Vector3(p.x, h - 0.32, p.y), Vector3(sz * 1.15, sz, sz * 1.15), Vector3(0., rng.randf() * TAU, 0.), 1800., p.distance_to(world.START) < 140.)

# ----------------------------------------------------------------------
# 2. Multi-Tier Cascading Waterfalls + Sparkling Highland Mountain Rivers
# ----------------------------------------------------------------------
func _build_waterfalls_and_rivers():
	var falls_mat := ShaderMaterial.new()
	falls_mat.shader = FALLS_SHADER
	var mist_mat := ShaderMaterial.new()
	mist_mat.shader = Shader.new()
	mist_mat.shader.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.7);
	float swirl = 0.68 + 0.32 * sin(TIME * 2.1 + VERTEX.x * 0.4 + VERTEX.y * 0.6);
	ALBEDO = vec3(0.84, 0.96, 1.0);
	ALPHA = fres * swirl * 0.34;
}"""

	# 3 Iconic Scenic Waterfalls positioned cleanly protruding in front of steep coastal cliffs!
	# [top_xz, bottom_xz, width, curve_out, updraft_radius]
	var cascades := [
		# 1. 苍澜大瀑布 (Grand Azure Bay Twin Waterfalls — arcing cleanly out over the bay cliff from crest to lagoon!)
		[Vector2(-384., -392.), Vector2(-346., -306.), 26.0, 38.0, 68.0],
		[Vector2(-446., -388.), Vector2(-402., -302.), 30.0, 42.0, 74.0],
		[Vector2(-516., -362.), Vector2(-468., -282.), 18.0, 30.0, 52.0],
		# 2. 霜冠冰川飞瀑 (Frost Crown Glacial Icefall cascading down snow ridge!)
		[Vector2(-986., -786.), Vector2(-936., -724.), 16.0, 24.0, 52.0],
		# 3. 丹枫溪瀑 (Crimson Maple Valley Hillside Cascade feeding the maple gorge!)
		[Vector2(-824., 392.), Vector2(-816., 320.), 14.0, 18.0, 44.0],
	]
	for cf in cascades:
		var top_p: Vector2 = cf[0]
		var bot_p: Vector2 = cf[1]
		var w: float = cf[2]
		var curve: float = cf[3]
		var top_y: float = world.height(top_p) + 4.5
		var bot_y: float = maxf(world.SEA, world.height(bot_p)) - 1.2
		var drop: float = maxf(18.0, top_y - bot_y)
		var dir2 := (bot_p - top_p).normalized()
		var yaw := atan2(dir2.x, dir2.y)

		var wf_mesh: ArrayMesh = art.make_waterfall_mesh(w, drop, curve)
		var wf_node := art.mesh_node(self, wf_mesh, falls_mat, Vector3(top_p.x, top_y, top_p.y))
		wf_node.rotation.y = yaw
		wf_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Secondary inner backlit veil for multi-layered water volume!
		var veil := art.mesh_node(wf_node, art.make_waterfall_mesh(w * 0.62, drop * 0.98, curve * 1.16), falls_mat, Vector3(0., -0.5, 0.8))
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Back & flank EVERY waterfall with bold wet basalt photogrammetry cliffs protruding cleanly out of the hillside!
		var right2 := Vector2(-dir2.y, dir2.x)
		var back_xz := top_p + dir2 * (curve * 0.14)
		var back_h := lerpf(bot_y, top_y, 0.44)
		art.stamp_glb("rock_face", Vector3(back_xz.x, back_h, back_xz.y), Vector3(w * 0.56, drop * 0.52, w * 0.42), Vector3(0.0, yaw, 0.0), 3600.0, false)
		for fside: float in [-1.0, 1.0]:
			var bank_xz := top_p + right2 * (fside * w * 0.54) + dir2 * (curve * 0.44)
			var bank_y := lerpf(bot_y, top_y, 0.36)
			art.stamp_glb("coastal_cliff_b" if fside < 0.0 else "rock_face_b", Vector3(bank_xz.x, bank_y, bank_xz.y), Vector3(w * 0.36, drop * 0.44, w * 0.34), Vector3(0.0, yaw + fside * 0.45, 0.0), 3600.0, false)
			var foot_xz := bot_p + right2 * (fside * w * 0.52)
			art.stamp_glb("boulder", Vector3(foot_xz.x, bot_y + 1.8, foot_xz.y), Vector3.ONE * (w * 0.22), Vector3(0.0, yaw + fside, 0.0), 2600.0, false)

		# Churning plunge-pool mist plume at base!
		var plunge := Vector3(top_p.x + dir2.x * curve * 1.25, bot_y + 3.2, top_p.y + dir2.y * curve * 1.25)
		var mist := art.mesh_node(self, art.shapes.orb, mist_mat, plunge)
		mist.scale = Vector3(w * 1.65, w * 0.72, w * 1.65)
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_plumes.append(mist)
		waterfall_spots.append({"base": plunge, "top_y": top_y, "radius": float(cf[4])})

	# Winding Sparkling Emerald Stream strictly inside Crimson Maple Gorge (x = -1080 -> -720, fading smoothly into bay!)
	river_mat = ShaderMaterial.new()
	river_mat.shader = RIVER_SHADER
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs := 48
	var dist_acc := 0.0
	var prev_c := Vector2.ZERO
	for i in segs + 1:
		var t := float(i) / float(segs)
		var x := lerpf(-1080.0, -720.0, t)
		var z := 160.0 + sin(x * 0.0075) * 76.0 - x * 0.07
		var c := Vector2(x, z)
		if i > 0: dist_acc += c.distance_to(prev_c)
		prev_c = c
		var xn := lerpf(-1080.0, -720.0, minf(1.0, t + 0.02))
		var zn := 160.0 + sin(xn * 0.0075) * 76.0 - xn * 0.07
		var fwd := (Vector2(xn, zn) - c).normalized()
		if i == segs: fwd = Vector2(1.0, 0.2).normalized()
		var right := Vector2(-fwd.y, fwd.x)
		var half_w := lerpf(13.0, 19.0, t)
		var y_r: float = float(world.SEA) + 0.09
		var p_l := c - right * half_w
		var p_r := c + right * half_w
		verts.append(Vector3(p_l.x, y_r, p_l.y))
		verts.append(Vector3(p_r.x, y_r, p_r.y))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, dist_acc))
		uvs.append(Vector2(1.0, dist_acc))
		if i > 0:
			var k := i * 2
			indices.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	var river_mesh: ArrayMesh = art.array_mesh(verts, indices, normals, uvs)
	var river_node := art.mesh_node(self, river_mesh, river_mat)
	river_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ----------------------------------------------------------------------
# 3. Volumetric Painterly Sun-Shafts / God-Rays (景光)
# ----------------------------------------------------------------------
func _build_godrays():
	godray_mat = ShaderMaterial.new()
	godray_mat.shader = GODRAY_SHADER
	# Giant tapered shafts slanting softly over the bay, Grand Waterfall, Overlook & Maple Valley!
	var shafts := [
		[Vector3(-420., 84., -360.), Vector3(28., 155., 28.), Vector3(0.32, 0.25, -0.22)],
		[Vector3(-190., 76., 240.),  Vector3(24., 138., 24.), Vector3(0.30, 0.20, -0.24)],
		[Vector3(-64., 102., 480.),  Vector3(20., 120., 20.), Vector3(0.28, 0.22, -0.20)],
		[Vector3(-820., 74., 320.),  Vector3(24., 130., 24.), Vector3(0.32, 0.20, -0.24)],
		[Vector3(-960., 265., -820.),Vector3(34., 185., 34.), Vector3(0.34, 0.18, -0.26)],
		[Vector3(1140., 165., 960.), Vector3(32., 165., 32.), Vector3(0.30, 0.24, -0.22)],
	]
	var beam_mesh := art.make_sunbeam_mesh()
	for s in shafts:
		var ray := art.mesh_node(self, beam_mesh, godray_mat, s[0])
		ray.scale = s[1]
		ray.rotation = s[2]
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		godray_nodes.append(ray)

# ----------------------------------------------------------------------
# 4. 3D Branching Storm Lightning Bolt Mesh
# ----------------------------------------------------------------------
func _build_lightning_bolt():
	bolt_root = art.node(self)
	bolt_root.visible = false
	bolt_mat = StandardMaterial3D.new()
	bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt_mat.albedo_color = Color(0.88, 0.96, 1.0)
	bolt_mat.emission_enabled = true
	bolt_mat.emission = Color(0.75, 0.92, 1.0)
	bolt_mat.emission_energy_multiplier = 8.5
	bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var pts := [
		Vector3(0, 420, 0), Vector3(16, 355, -10), Vector3(-12, 290, 14),
		Vector3(22, 225, -8), Vector3(-8, 160, 12), Vector3(14, 98, -6),
		Vector3(-6, 46, 5), Vector3(0, 0, 0),
	]
	var branches := [
		[pts[1], Vector3(58, 298, -28), Vector3(84, 245, -40)],
		[pts[3], Vector3(-48, 168, -26), Vector3(-76, 118, -32)],
		[pts[4], Vector3(44, 112, 34), Vector3(64, 68, 46)],
	]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg := art.mesh_node(bolt_root, art.shapes.tube, bolt_mat, (a + b) * 0.5)
		seg.basis = art.from_y(b - a).scaled_local(Vector3(1.85, a.distance_to(b), 1.85))
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for br in branches:
		for i in br.size() - 1:
			var a: Vector3 = br[i]
			var b: Vector3 = br[i + 1]
			var seg := art.mesh_node(bolt_root, art.shapes.tube, bolt_mat, (a + b) * 0.5)
			seg.basis = art.from_y(b - a).scaled_local(Vector3(0.95, a.distance_to(b), 0.95))
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ----------------------------------------------------------------------
# 5. Alpine Snowfall & Daytime Butterflies -> Nighttime Fireflies
# ----------------------------------------------------------------------
func _build_snow_and_critters():
	var rng := RandomNumberGenerator.new()
	rng.seed = 42991
	# Alpine Snowfall MultiMesh (active above y > 130m!)
	snow_node = MultiMeshInstance3D.new()
	snow_mat = ShaderMaterial.new()
	snow_mat.shader = SNOW_SHADER
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = art.shapes.gem
	sm.instance_count = 420
	for i in sm.instance_count:
		sm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * 32., rng.randf() * 18., rng.randf() * 32.)))
	snow_node.multimesh = sm
	snow_node.material_override = snow_mat
	snow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	snow_node.visible = false
	add_child(snow_node)

	# Dual-Phase Butterflies (Day) -> Glowing Fireflies (Dusk/Night)!
	critters_node = MultiMeshInstance3D.new()
	critters_mat = ShaderMaterial.new()
	critters_mat.shader = CRITTERS_SHADER
	critters_mat.set_shader_parameter("atlas", world.atlas)
	critters_mat.set_shader_parameter("atlas_half", world.HALF + world.STEP * 0.5)
	critters_mat.set_shader_parameter("atlas_span", world.SPAN + world.STEP)
	critters_mat.set_shader_parameter("map_id", world.map_id)
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.mesh = art.make_butterfly_mesh()
	cm.instance_count = 260
	for i in cm.instance_count:
		cm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * 44., rng.randf() * 10., rng.randf() * 44.)))
	critters_node.multimesh = cm
	critters_node.material_override = critters_mat
	critters_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	critters_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	add_child(critters_node)

# ----------------------------------------------------------------------
# 5B. Crimson Sun Badlands Dynamic Amber Sandstorm + Canyon Stunt Jump Ramps!
# ----------------------------------------------------------------------
func _build_sandstorm_and_ramps():
	stunt_ramps.clear()
	# Single-drawcall GPU MultiMesh Feathered Amber Desert Sandstorm Dust Wisps (ZERO opaque chalk bars!)
	sand_node = MultiMeshInstance3D.new()
	sand_mat = ShaderMaterial.new()
	sand_mat.shader = Shader.new()
	sand_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float intensity = 0.0;
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 p = base;
	p.x += TIME * 28.0;
	p.z -= TIME * 18.0;
	p.y += sin(TIME * 2.2 + base.x * 0.4) * 1.6;
	vec3 rel = mod(p - cam + vec3(28.0, 10.0, 28.0), vec3(56.0, 20.0, 56.0)) - vec3(28.0, 10.0, 28.0);
	vec3 world_pos = cam + rel + (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}
void fragment() {
	// Elliptical soft Gaussian wind-wisp fade from center to invisible tips (ZERO hard rectangle edges!)
	float fx = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	float fy = sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	float wisp = pow(fx, 1.6) * pow(fy, 2.2);
	ALBEDO = vec3(0.95, 0.72, 0.40);
	ALPHA = wisp * intensity * 0.18;
}"""
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	var qm := QuadMesh.new()
	qm.size = Vector2(3.6, 0.24)
	sm.mesh = qm
	sm.instance_count = 260
	var s_rng := RandomNumberGenerator.new()
	s_rng.seed = 77312
	var wind_basis := Basis.from_euler(Vector3(0.0, atan2(sand_wind_dir.y, sand_wind_dir.x), 0.0))
	for i in sm.instance_count:
		sm.set_instance_transform(i, Transform3D(wind_basis, Vector3(s_rng.randf() * 48., s_rng.randf() * 18., s_rng.randf() * 48.)))
	sand_node.multimesh = sm
	sand_node.material_override = sand_mat
	sand_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sand_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	sand_node.visible = false
	add_child(sand_node)

	# Sculpted Canyon & Coastal Stunt Jump Ramps (glowing chevron decks launching Ferrari 40m airborne!)
	var ramp_cfgs := [
		{"name": "赤阳峡谷飞跃台", "pos": world.START + Vector2(21.5, -52.0), "yaw": 0.22, "up": 17.5},
		{"name": "炽沙断崖跳台", "pos": Vector2(1045.0, 912.0), "yaw": 0.65, "up": 19.0},
		{"name": "绿洲飞沙跳台", "pos": Vector2(-815.0, 315.0), "yaw": -0.45, "up": 17.0},
		{"name": "天际跨海飞跃台", "pos": Vector2(1748.0, 174.0), "yaw": 1.52, "up": 18.0},
	]
	if world.map_id != world.MapId.DESERT:
		ramp_cfgs = [ramp_cfgs[0], ramp_cfgs[3]]
		ramp_cfgs[0].name = "风铃弯道特技跳台"
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_texture = preload("res://assets/terrain/asphalt_diff.jpg")
	ramp_mat.albedo_color = Color("b6744c") if world.map_id == world.MapId.DESERT else Color("4a5664")
	ramp_mat.roughness = 0.72
	ramp_mat.metallic = 0.18
	ramp_mat.uv1_scale = Vector3(2.0, 3.0, 1.0)
	for cfg in ramp_cfgs:
		var p2: Vector2 = cfg.pos
		var gh: float = world.height(p2)
		if gh < world.SEA + 1.0: continue
		var yaw_v: float = float(cfg.yaw)
		var r_node := art.node(self, Vector3(p2.x, gh, p2.y))
		r_node.rotation.y = yaw_v
		var chev_col := "ffae38" if world.map_id == world.MapId.DESERT else "54f6ff"
		# Textured photogrammetry asphalt launch deck + weathered warm concrete retaining piers + brushed-steel truss rails & boulders (ZERO black-box wedge!)
		var deck := art.piece(r_node, "box", Vector3(0., 1.25, 0.), Vector3(5.6, 0.34, 12.6), "4e5864", 0., Vector3(0.24, 0., 0.))
		deck.material_override = ramp_mat
		var pier_l := art.piece(r_node, "box", Vector3(-2.15, 0.82, -3.6), Vector3(0.72, 2.3, 4.4), "7c8288")
		var pier_r := art.piece(r_node, "box", Vector3( 2.15, 0.82, -3.6), Vector3(0.72, 2.3, 4.4), "7c8288")
		var cross_b := art.piece(r_node, "box", Vector3(0.0, 1.05, -4.6), Vector3(4.6, 0.38, 0.42), "525c68")
		for p in [deck, pier_l, pier_r, cross_b]:
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sx: float in [-2.85, 2.85]:
			var rail := art.piece(r_node, "box", Vector3(sx, 1.56, 0.), Vector3(0.20, 0.42, 12.6), "687482", 0., Vector3(0.24, 0., 0.))
			var neon_s := art.piece(r_node, "box", Vector3(sx, 1.80, 0.), Vector3(0.09, 0.08, 12.4), chev_col, 2.6, Vector3(0.24, 0., 0.))
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			neon_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			art.stamp_glb("boulder", Vector3(p2.x + cos(yaw_v) * sx * 1.48, gh - 0.35, p2.y - sin(yaw_v) * sx * 1.48), Vector3.ONE * 1.55, Vector3(0., yaw_v + sx, 0.), 420., false)
			art.stamp_glb("shrub_a", Vector3(p2.x + cos(yaw_v) * sx * 1.72, gh - 0.10, p2.y - sin(yaw_v) * sx * 1.72), Vector3.ONE * 1.25, Vector3(0., yaw_v, 0.), 320., false)
		for ci in 3:
			var cz := 3.6 - float(ci) * 3.4
			var cy := 0.82 + float(ci) * 0.82
			var ch := art.piece(r_node, "box", Vector3(0., cy, cz), Vector3(4.0, 0.06, 0.34), chev_col, 2.8, Vector3(0.24, 0., 0.))
			ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		art.fuse(r_node)
		stunt_ramps.append({
			"name": String(cfg.name),
			"pos": Vector3(p2.x, gh, p2.y),
			"xz": p2,
			"fwd": Vector2.UP.rotated(-yaw_v),
			"up": float(cfg.up),
			"cd": 0.0,
		})

func sandstorm_tailwind() -> Vector2:
	if world.map_id != world.MapId.DESERT or sandstorm_level < 0.25:
		return Vector2.ZERO
	return sand_wind_dir * (16.5 * sandstorm_level)

# ----------------------------------------------------------------------
# 6. High-Poly Living Wildlife: Seabirds, Sika Stags, Manta Rays, Astral Tide-Whale!
# ----------------------------------------------------------------------
func _set_vis_range(node: Node, dist: float, no_shadow := true):
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi: continue
		mi.visibility_range_end = dist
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
			_set_vis_range(b, 950., true)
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
		Vector2(-28., 558.), Vector2(-36., 546.), Vector2(-52., 516.), # Windbell Overlook sunlit meadow!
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
		_set_vis_range(s, 220., false)
		add_child(s)
		var hn := s.find_child("HeadNeck", true, false) as Node3D
		stags.append({
			"node": s, "head": hn, "home": home, "pos": home,
			"yaw": s.rotation.y, "phase": rng.randf() * TAU, "sc": sc,
			"alert": 0.0,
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
			"center": Vector3(-340., 138., -440.) if sky_mode else Vector3(world.REEF_CENTER.x, -4.4 - float(i) * 0.9, world.REEF_CENTER.y),
			"rad": (118. + float(i - 4) * 38.) if sky_mode else (18. + float(i) * 11.),
			"speed": 0.14 if sky_mode else (0.22 + float(i) * 0.03),
			"phase": float(i) * 1.45,
		})

	# D. Legendary Pacific Astral Tide-Whale (cruises central turquoise bay & ascends into clouds in Mist/Rainbow/Aurora!)
	whale_root = WHALE_SCENE.instantiate()
	whale_root.scale = Vector3.ONE * 1.35
	_set_vis_range(whale_root, 2600., true)
	add_child(whale_root)
	var spray_mat := ShaderMaterial.new()
	spray_mat.shader = Shader.new()
	spray_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
void fragment() {
	float f = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.8);
	ALBEDO = vec3(0.55, 0.94, 1.0);
	ALPHA = f * 0.34;
}"""
	whale_spray = art.mesh_node(whale_root, art.shapes.orb, spray_mat, Vector3(0., 0.8, 4.2))
	whale_spray.scale = Vector3(5.5, 2.2, 11.5)
	whale_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ----------------------------------------------------------------------
# 7. Living Friendly Island NPCs & Cozy Scenic Overlook Camps (人物与营地)
# ----------------------------------------------------------------------
func _tint_npc(root_node: Node, primary: Color, accent: Color, glow: Color):
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.mesh = mi.mesh.duplicate()
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var sm: StandardMaterial3D = m.duplicate()
			var sn := sm.resource_name.to_lower()
			if "visor" in sn or "glow" in sn or "emiss" in sn:
				sm.albedo_color = glow
				sm.emission_enabled = true
				sm.emission = glow
				sm.emission_energy_multiplier = 1.8
			elif "pack" in sn or "trim" in sn or "accent" in sn:
				sm.albedo_color = accent
			else:
				sm.albedo_color = primary
			mi.mesh.surface_set_material(s, sm)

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
		[Vector2(666., -338.), -120.0, 0, true, Color("48627a"), Color("e8b854"), Color("64f0ff"), "海港建筑师 · 镜明", [
			"天黑后镜海城的雨夜霓虹与海面倒影，是整座群岛最美的风景。",
			"开着赤隼按 F 展开 VTOL 涵道飞翼，可以从镜海主塔间穿云掠过！",
			"按 F5 切换不同天象，按 T 拨动昼夜，整座群岛会展现截然不同的光影。"
		]],
		[Vector2(-382., -320.), 140.0, 1, false, Color("3c828c"), Color("d8edf2"), Color("66ffe8"), "海洋生物学家 · 汐音", [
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
		var p: Vector2 = cfg[0]
		var yaw: float = deg_to_rad(float(cfg[1]))
		var h: float = world.height(p)
		if h < world.SEA + 1.0: continue
		var base := Vector3(p.x, h, p.y)
		var deck_y := 0.0
		if cfg[3]:
			art.stamp_glb("camp_deck", base - Vector3.UP * 0.08, Vector3.ONE, Vector3(0., yaw, 0.), 360., false)
			deck_y = 0.24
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
			add_child(cl)
			camp_lights.append(cl)
		var npc_node: Node3D = NPC_SCENES[int(cfg[2])].instantiate()
		_tint_npc(npc_node, cfg[4], cfg[5], cfg[6])
		var stand_off := Basis.from_euler(Vector3(0., yaw, 0.)) * Vector3(0.45, deck_y, 0.25) if cfg[3] else Vector3.ZERO
		var npc_pos := base + stand_off
		npc_node.position = npc_pos
		npc_node.rotation.y = yaw
		_set_vis_range(npc_node, 95., true)
		var n_shad := art.blob(npc_node, Vector2(0.95, 0.95))
		n_shad.position.y = 0.045
		n_shad.visibility_range_end = 95.0
		add_child(npc_node)
		# Play smooth built-in Mixamo Idle skeletal animation!
		var aps := npc_node.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap := aps[0] as AnimationPlayer
			for aname in ap.get_animation_list():
				if String(aname).to_lower() == "idle":
					var anim := ap.get_animation(aname)
					if anim: anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(aname)
					ap.advance(float(idx) * 0.73)
					break
		npcs.append({
			"node": npc_node, "pos": npc_pos, "base_yaw": yaw,
			"title": String(cfg[7]), "lines": cfg[8], "cursor": 0,
		})

# ----------------------------------------------------------------------
# Real-Time Living Animation Loop (called from Island.tick)
# ----------------------------------------------------------------------
func tick(dt: float, eye: Vector3):
	if not visible: return
	time += dt
	var day: float = world.light_level
	var dusk: float = world.twilight
	var dawn: float = world.dawn_level
	var storm: float = 1.0 if world.weather == world.Weather.STORM else 0.0
	var mist: float = 1.0 if world.weather == world.Weather.MIST else 0.0
	var rainbow: float = 1.0 if world.weather == world.Weather.RAINBOW else 0.0
	var aurora: float = 1.0 if world.weather == world.Weather.AURORA else 0.0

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
		critters_node.visible = not world.underwater_active

	# 3. High-Altitude Alpine Snowfall (auto-activates on Frost Crown Peaks AND everywhere across Map 2 Frostspire Fjords!)
	if snow_node:
		var snow_int := (0.92 if world.map_id == world.MapId.FROST else clampf((eye.y - 128.0) / 34.0, 0.0, 1.0)) * (1.0 if not world.underwater_active else 0.0)
		snow_node.visible = snow_int > 0.02
		if snow_node.visible:
			snow_mat.set_shader_parameter("intensity", snow_int)

	# 3B. Crimson Sun Badlands Dynamic Amber Sandstorm Gusts!
	if sand_node:
		sandstorm_level = (0.58 + 0.42 * sin(time * 0.16 + 0.8)) if (world.map_id == world.MapId.DESERT and not world.underwater_active) else 0.0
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
		# Model forward is -Z -> tangent of circle (cos a, sin a) is (-sin a, cos a) -> atan2(-tx, -tz)
		node.rotation.y = atan2(sin(ang), -cos(ang))
		node.rotation.z = 0.22 + sin(time * 0.7 + b.phase) * 0.08
		var glide_cycle := sin(time * 0.55 + b.phase)
		var flap := sin(time * b.flap_speed + b.phase * 3.0) * (0.48 if glide_cycle > -0.25 else 0.06)
		if b.wl: b.wl.rotation.z = -flap
		if b.wr: b.wr.rotation.z = flap

	# 7. Graceful Sika Stag Grazing & Alertness
	for s in stags:
		var node: Node3D = s.node
		var dist := eye.distance_to(s.pos)
		if dist > 215.0: continue
		# Gentle graze cycle when calm; lifts head & turns attentively if player comes near!
		var wants_alert := 1.0 if dist < 24.0 else 0.0
		s.alert = lerpf(s.alert, wants_alert, minf(1.0, dt * 3.2))
		var graze: float = (0.5 + 0.5 * sin(time * 0.55 + float(s.phase))) * (1.0 - float(s.alert))
		if s.head:
			# Positive X dips head smoothly downward toward grass!
			s.head.rotation.x = lerpf(-0.08, 0.72, graze)
			s.head.rotation.y = sin(time * 0.9 + s.phase) * 0.18 * (0.4 + 0.6 * s.alert)
		# If player runs very close (<8m), stag gracefully trots a few meters sideways without leaving meadow
		if dist < 8.5:
			var away := Vector2(s.pos.x - eye.x, s.pos.z - eye.z).normalized()
			var target_2d := Vector2(s.pos.x, s.pos.z) + away * dt * 4.2
			if target_2d.distance_to(Vector2(s.home.x, s.home.z)) < 24.0 and world.road_distance(target_2d) > 9.5:
				var nh: float = world.height(target_2d)
				if nh > world.SEA + 2.0:
					s.pos = Vector3(target_2d.x, nh - 0.05, target_2d.y)
					node.position = s.pos
					var target_yaw := atan2(-away.x, -away.y)
					node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 5.0))
					node.position.y += absf(sin(time * 11.0 + s.phase)) * 0.22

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
		mn.rotation.z = 0.18 + sin(time * 1.4 + m.phase) * 0.12
		mn.rotation.x = cos(time * 0.9 + m.phase) * 0.10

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
		if whale_spray:
			whale_spray.visible = wy > world.SEA - 1.5

	# 10. Friendly Living NPCs turn gently to greet nearby player + Campfire warm night glow!
	var night_warmth := clampf(1.0 - day + dusk * 0.65, 0.0, 1.0)
	for i in camp_lights.size():
		var flk := 0.86 + 0.14 * sin(time * 7.8 + float(i) * 2.1) + 0.08 * cos(time * 13.4 + float(i))
		camp_lights[i].light_energy = night_warmth * 3.8 * flk
	for npc in npcs:
		var d := eye.distance_to(npc.pos)
		if d > 165.0: continue
		var node: Node3D = npc.node
		var target_yaw: float = npc.base_yaw
		if d < 14.0:
			var to_p := Vector2(eye.x - npc.pos.x, eye.z - npc.pos.z)
			if to_p.length_squared() > 0.25:
				target_yaw = atan2(to_p.x, to_p.y)
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 3.5))
