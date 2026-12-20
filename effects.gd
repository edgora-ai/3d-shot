extends Node3D

const Art = preload("res://art.gd")
const SPARK_CAPACITY = 512
const SKID_CAPACITY = 720
const PRINT_CAPACITY = 160
const CASING_CAPACITY = 120
const DECAL_CAPACITY = 120
const WAKE_CAPACITY = 320
const WAKE_SAMPLES = 16
var art := Art.new()
var particles: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var spark_mesh: ArrayMesh
var trail_materials := {}
var smoke_material: ShaderMaterial
var spray_materials := {}
var sparks := MultiMesh.new()
var spark_material := ShaderMaterial.new()
var spark_cursor := 0
var spark_clock := 0.
var spark_end := 0.
var skids := MultiMesh.new()
var skid_cursor := 0
var footprints := MultiMesh.new()
var print_cursor := 0
var casings := MultiMesh.new()
var casing_pool: Array[Dictionary] = []
var casing_cursor := 0
var decals := MultiMesh.new()
var decal_cursor := 0
var boat_wakes := MultiMesh.new()
var boat_wake_cursor := 0
var wake := ImmediateMesh.new()
var wing_path := PackedVector3Array()

func _ready():
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var vapor := StandardMaterial3D.new()
	vapor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vapor.vertex_color_use_as_albedo = true
	vapor.cull_mode = BaseMaterial3D.CULL_DISABLED
	art.mesh_node(self,wake,vapor).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.transform_format = MultiMesh.TRANSFORM_3D
	sparks.use_colors = true
	sparks.use_custom_data = true
	sparks.mesh = art.shapes.gem
	sparks.instance_count = SPARK_CAPACITY
	sparks.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = sparks
	spark_material.shader = preload("res://shaders/sparks.gdshader")
	batch.material_override = spark_material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.extra_cull_margin = 22.
	add_child(batch)
	# 1. Single-drawcall MultiMesh ring-buffer for surface-aware ribbed tire ruts & asphalt skid-marks!
	skids.transform_format = MultiMesh.TRANSFORM_3D
	skids.use_colors = true
	skids.mesh = PlaneMesh.new()
	(skids.mesh as PlaneMesh).size = Vector2(0.34, 1.48)
	skids.instance_count = SKID_CAPACITY
	skids.visible_instance_count = 0
	var skid_mat := ShaderMaterial.new()
	skid_mat.shader = Shader.new()
	skid_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 uv = UV;
	float edge_x = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x);
	float edge_y = smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.86, uv.y);
	// Realistic dual-channel tire tread grooves + angled sipes!
	float groove1 = 1.0 - 0.52 * exp(-pow((uv.x - 0.34) * 14.0, 2.0));
	float groove2 = 1.0 - 0.52 * exp(-pow((uv.x - 0.66) * 14.0, 2.0));
	float tread = 0.74 + 0.26 * sin(uv.y * 36.0 + abs(uv.x - 0.5) * 12.0);
	ALBEDO = COLOR.rgb * (0.85 + 0.15 * tread);
	ALPHA = COLOR.a * edge_x * edge_y * groove1 * groove2 * tread;
}"""
	var skid_batch := MultiMeshInstance3D.new()
	skid_batch.multimesh = skids
	skid_batch.material_override = skid_mat
	skid_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skid_batch.extra_cull_margin = 320.
	add_child(skid_batch)
	# 2. Single-drawcall MultiMesh ring-buffer for snow/sand/mud boot footprints!
	footprints.transform_format = MultiMesh.TRANSFORM_3D
	footprints.use_colors = true
	footprints.mesh = PlaneMesh.new()
	(footprints.mesh as PlaneMesh).size = Vector2(0.18, 0.34)
	footprints.instance_count = PRINT_CAPACITY
	footprints.visible_instance_count = 0
	var print_mat := ShaderMaterial.new()
	print_mat.shader = Shader.new()
	print_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 q = (UV - vec2(0.5)) * vec2(2.0, 2.0);
	float sole = 1.0 - smoothstep(0.55, 0.92, length(vec2(q.x * (1.0 + 0.25 * q.y), q.y)));
	float arch = 1.0 - 0.35 * exp(-pow((q.y - 0.08) * 5.0, 2.0));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * sole * arch;
}"""
	var print_batch := MultiMeshInstance3D.new()
	print_batch.multimesh = footprints
	print_batch.material_override = print_mat
	print_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_batch.extra_cull_margin = 160.
	add_child(print_batch)
	# 3. Single-drawcall MultiMesh physics pool for 3D spinning brass bullet shell casings!
	casings.transform_format = MultiMesh.TRANSFORM_3D
	casings.use_colors = true
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.025
	cm.height = 0.095
	cm.radial_segments = 8
	casings.mesh = cm
	casings.instance_count = CASING_CAPACITY
	casings.visible_instance_count = 0
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.metallic = 0.92
	cmat.roughness = 0.22
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.78, 0.32)
	cmat.emission_energy_multiplier = 0.35
	var casing_batch := MultiMeshInstance3D.new()
	casing_batch.multimesh = casings
	casing_batch.material_override = cmat
	casing_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	casing_batch.extra_cull_margin = 160.
	add_child(casing_batch)
	var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0., -999., 0.))
	for ci in CASING_CAPACITY:
		casings.set_instance_transform(ci, zero_xf)
		casing_pool.append({"active": false, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "rot": Vector3.ZERO, "rvel": Vector3.ZERO, "age": 0., "life": 7.5, "bounces": 0, "scale": Vector3.ONE})
	# 4. Single-drawcall MultiMesh ring-buffer for persistent bullet scorch / impact craters!
	decals.transform_format = MultiMesh.TRANSFORM_3D
	decals.use_colors = true
	decals.mesh = PlaneMesh.new()
	(decals.mesh as PlaneMesh).size = Vector2(0.42, 0.42)
	decals.instance_count = DECAL_CAPACITY
	decals.visible_instance_count = 0
	var decal_mat := ShaderMaterial.new()
	decal_mat.shader = Shader.new()
	decal_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = 1.0 - smoothstep(0.18, 0.44, r);
	float ring = smoothstep(0.28, 0.48, r) * (1.0 - smoothstep(0.56, 0.92, r));
	vec3 col = mix(COLOR.rgb * 0.28, COLOR.rgb, ring * 0.85);
	ALBEDO = col;
	ALPHA = clamp(core * 0.88 + ring * 0.46, 0.0, 0.92) * COLOR.a;
}"""
	var decal_batch := MultiMeshInstance3D.new()
	decal_batch.multimesh = decals
	decal_batch.material_override = decal_mat
	decal_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal_batch.extra_cull_margin = 180.
	add_child(decal_batch)
	# 5. Single-drawcall MultiMesh ring-buffer for continuous foaming V-shaped boat & ocean wakes!
	boat_wakes.transform_format = MultiMesh.TRANSFORM_3D
	boat_wakes.use_colors = true
	boat_wakes.mesh = PlaneMesh.new()
	(boat_wakes.mesh as PlaneMesh).size = Vector2(2.6, 3.8)
	boat_wakes.instance_count = WAKE_CAPACITY
	boat_wakes.visible_instance_count = 0
	var bw_mat := ShaderMaterial.new()
	bw_mat.shader = Shader.new()
	bw_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 uv = UV;
	float edge_y = smoothstep(0.0, 0.22, uv.y) * smoothstep(1.0, 0.72, uv.y);
	float v_left = exp(-pow((uv.x - (0.24 + uv.y * 0.14)) * 7.5, 2.0));
	float v_right = exp(-pow((uv.x - (0.76 - uv.y * 0.14)) * 7.5, 2.0));
	float core_foam = exp(-pow((uv.x - 0.5) * 4.5, 2.0)) * 0.48;
	float ripple = 0.72 + 0.28 * sin(uv.y * 26.0 + abs(uv.x - 0.5) * 18.0);
	float mask = clamp((v_left + v_right + core_foam) * edge_y * ripple, 0.0, 1.0);
	ALBEDO = mix(vec3(0.56, 0.96, 1.0), vec3(1.0, 1.0, 1.0), clamp(v_left + v_right, 0.0, 1.0));
	ALPHA = COLOR.a * mask;
}"""
	var bw_batch := MultiMeshInstance3D.new()
	bw_batch.multimesh = boat_wakes
	bw_batch.material_override = bw_mat
	bw_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bw_batch.extra_cull_margin = 420.
	add_child(bw_batch)
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	for i in 33:
		var t := i/32.
		var angle := lerpf(-2.08,2.08,t)
		var v := Vector3(sin(angle),0,-cos(angle))
		verts.append_array([v,v*(1.-.34*sin(PI*t))])
		uv.append_array([Vector2(t,0),Vector2(t,1)])
		if i==0: continue
		var j := i*2
		indices.append_array([j-2,j,j-1,j-1,j,j+1,j-2,j-1,j,j-1,j+1,j])
	spark_mesh = art.array_mesh(verts,indices,PackedVector3Array(),uv)

func trail(mesh: Mesh, at: Vector3, color: String) -> MeshInstance3D:
	var ribbon := mesh==spark_mesh
	var key := color+":arc" if ribbon else color
	if not trail_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/wind_trail.gdshader")
		mat.set_shader_parameter("tint",Color(color))
		mat.set_shader_parameter("ribbon",ribbon)
		trail_materials[key] = mat
	var n := art.mesh_node(self,mesh,trail_materials[key],at)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func motion(node: Node3D, life: float, velocity: Vector3, gravity := 0., grow := 0., spin := 0.):
	particles.append({"node":node,"life":life,"age":0.,"velocity":velocity,"gravity":gravity,"grow":grow,"spin":spin,"scale":node.scale})

func burst(at: Vector3, color: String, count := 18, force := 1.):
	var tint := Color(color).srgb_to_linear()
	var gold := Color("fff6bb").srgb_to_linear()
	for i in count:
		var dir := Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.39,1.24),rng.randf_range(-1.,1.)).normalized()
		var length := rng.randf_range(.075,.28)*minf(force,1.65)
		var life := rng.randf_range(.18,.56)
		var basis := art.from_y(dir).scaled_local(Vector3(.16,1.,.16)*length)
		sparks.set_instance_transform(spark_cursor,Transform3D(basis,at+dir*length*.5))
		sparks.set_instance_color(spark_cursor,gold if i%4==0 else tint)
		sparks.set_instance_custom_data(spark_cursor,Color(spark_clock,life,rng.randf_range(2.,8.2)*force,12.*force))
		spark_cursor = (spark_cursor+1)%SPARK_CAPACITY
		spark_end = maxf(spark_end,spark_clock+life)
	sparks.visible_instance_count = mini(SPARK_CAPACITY,sparks.visible_instance_count+count)
	if count>8:
		var flash := trail(art.shapes.orb,at,color)
		flash.scale = Vector3.ONE*.65*force
		motion(flash,.144,Vector3.ZERO)

func burst_dir(at: Vector3, normal: Vector3, color: String, count := 12, force := 1., spread := 0.72):
	# Physically causal directional impact sparks ricocheting cleanly off the hit surface!
	var n_dir := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	var tint := Color(color).srgb_to_linear()
	var gold := Color("fff6c4").srgb_to_linear()
	var f_cap := clampf(force, 0.45, 1.45)
	for i in count:
		var rand_v := Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.45,1.05),rng.randf_range(-1.,1.)).normalized()
		var dir := (n_dir + rand_v * spread).normalized()
		var length := rng.randf_range(.062,.21)*f_cap
		var life := rng.randf_range(.15,.44)
		var basis := art.from_y(dir).scaled_local(Vector3(.095,0.92,.095)*length)
		sparks.set_instance_transform(spark_cursor,Transform3D(basis,at+dir*length*.42))
		sparks.set_instance_color(spark_cursor,gold if i%3==0 else tint)
		sparks.set_instance_custom_data(spark_cursor,Color(spark_clock,life,rng.randf_range(3.2,9.8)*f_cap,13.*f_cap))
		spark_cursor = (spark_cursor+1)%SPARK_CAPACITY
		spark_end = maxf(spark_end,spark_clock+life)
	sparks.visible_instance_count = mini(SPARK_CAPACITY,sparks.visible_instance_count+count)

func pulse(at: Vector3, color: String, size: float, normal := Vector3.UP):
	var r := trail(art.shapes.ring,at,color)
	r.basis = art.from_y(normal).scaled_local(Vector3(.24*size,minf(.38*size,1.25),.24*size))
	motion(r,.30,normal*.37,0.,4.2)

func trace(a: Vector3, b: Vector3, color: String, width: float):
	if a.distance_squared_to(b)<.002: return
	var line := art.line(self,a,b,width,color,3.8,"hex")
	motion(line,.115,Vector3.ZERO)

func muzzle_flash(at: Vector3, dir: Vector3, color: String, size := 0.42):
	# Crisp 2-plane star muzzle flare at exact weapon barrel tip + directional sparks!
	var fwd := dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var flash := trail(art.shapes.orb, at + fwd * 0.12, "fff6d8")
	flash.scale = Vector3.ONE * size * 0.55
	motion(flash, 0.075, fwd * 1.4)
	var ring := trail(art.shapes.ring, at + fwd * 0.16, color)
	ring.basis = art.from_y(fwd).scaled_local(Vector3(size * 0.62, size * 0.25, size * 0.62))
	motion(ring, 0.11, fwd * 2.2, 0., 2.4)
	burst_dir(at, fwd, color, 5, size * 1.15, 0.55)

func rail_beam(a: Vector3, b: Vector3, color: String):
	# Signature AAA Rail Lance: razor white inner core + outer violet plasma beam + 4 supersonic shock-rings!
	if a.distance_squared_to(b) < 0.01: return
	var outer := art.line(self, a, b, 0.155, color, 3.8, "hex")
	motion(outer, 0.19, Vector3.ZERO)
	var core := art.line(self, a, b, 0.058, "ffffff", 5.2, "hex")
	motion(core, 0.13, Vector3.ZERO)
	var dir := a.direction_to(b)
	var dist := minf(a.distance_to(b), 48.0)
	for i in 4:
		var t := (float(i) + 0.6) / 4.2
		var p := a + dir * (dist * t)
		var ring := trail(art.shapes.ring, p, color if i % 2 == 0 else "fff4d6")
		ring.basis = art.from_y(dir).scaled_local(Vector3(0.45 + 0.18 * i, 0.22, 0.45 + 0.18 * i))
		motion(ring, 0.28, dir * 1.8, 0., 3.2)

func slash(at: Vector3, yaw: float, color: String, combo: int, reach: float):
	# 3-hit distinct martial blade arcs: Horizontal (0) -> Rising Diagonal (1) -> Crossed Golden-Cyan Finisher (2)!
	var n := trail(spark_mesh, at, color)
	if combo == 0:
		n.rotation = Vector3(0.08, yaw, 0.24)
		n.scale *= reach * 0.78
		motion(n, 0.24, Vector3.UP * 0.55, 0., 0.55, -2.4)
	elif combo == 1:
		n.rotation = Vector3(-0.32, yaw, -0.58)
		n.scale *= reach * 0.82
		motion(n, 0.25, Vector3.UP * 1.35, 0., 0.62, 2.65)
	else:
		# Heavy Finisher (1.6x): Double-layer crossed golden-cyan giant crescent + shock ring!
		n.rotation = Vector3(0.36, yaw, 0.48)
		n.scale *= reach * 0.96
		motion(n, 0.30, Vector3.UP * 0.72, 0., 0.85, -3.1)
		var cross := trail(spark_mesh, at + Vector3.UP * 0.12, "ffe082")
		cross.rotation = Vector3(-0.22, yaw + 0.15, -0.44)
		cross.scale *= reach * 0.84
		motion(cross, 0.28, Vector3.UP * 1.05, 0., 0.78, 2.8)
		pulse(at, color, reach * 1.35, Vector3.UP)
	# Sweeping luminous wind motes along the blade arc!
	var fwd := Vector3(-sin(yaw), 0.12, -cos(yaw))
	burst_dir(at + fwd * (reach * 0.45), fwd, color, 8 if combo < 2 else 14, 0.85 if combo < 2 else 1.25, 0.95)

func gauntlet_strike(at: Vector3, dir: Vector3, color: String, combo: int):
	# Directional kinetic shock-cone + crackling electric arcs for 惊雷拳!
	var fwd := dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var sz := 2.45 if combo == 2 else 1.75
	pulse(at + fwd * 0.55, color, sz, fwd)
	if combo == 2:
		pulse(at + fwd * 0.95, "ffe688", 3.15, fwd)
		pulse(at - Vector3.UP * 0.65, color, 4.2, Vector3.UP)
	burst_dir(at + fwd * 0.6, fwd, color, 14 if combo == 2 else 8, 1.25 if combo == 2 else 0.9, 0.68)

func hit_impact(at: Vector3, hit_dir: Vector3, color: String, power: float, weapon_id := 0, finisher := false, hero_hit := true):
	# Physically causal hit-confirm VFX: zero-allocation pooled directional sparks + cached-material impact cross-star!
	var bounce := (-hit_dir).normalized() if hit_dir.length_squared() > 0.001 else Vector3.UP
	var heavy := finisher or power >= 50.0 or weapon_id == 5
	burst_dir(at, bounce, color, (18 if heavy else 10) if hero_hit else 7, 1.32 if heavy else 0.92, 0.82)
	if not hero_hit: return
	# Crisp impact core flash + angled cross-slash flare using CACHED trail_materials (zero per-hit shader compiles!)
	var flash := trail(art.shapes.orb, at, "fff4c4" if heavy else color)
	flash.scale = Vector3.ONE * (0.46 if heavy else 0.30)
	motion(flash, 0.09, Vector3.ZERO, 0., 0.6)
	var slash_dir := bounce.cross(Vector3.UP)
	if slash_dir.length_squared() < 0.01: slash_dir = Vector3.RIGHT
	slash_dir = slash_dir.normalized()
	var span := 1.85 if heavy else 1.15
	var cross_col := "ffe484" if heavy else color
	var d1 := (slash_dir + Vector3.UP * 0.55).normalized()
	var l1 := trail(art.shapes.gem, at, cross_col)
	l1.basis = art.from_y(d1).scaled_local(Vector3(0.085 if heavy else 0.055, span, 0.085 if heavy else 0.055))
	motion(l1, 0.14, Vector3.ZERO)
	if heavy:
		var d2 := (slash_dir - Vector3.UP * 0.65).normalized()
		var l2 := trail(art.shapes.gem, at, "ffffff")
		l2.basis = art.from_y(d2).scaled_local(Vector3(0.068, span * 0.84, 0.068))
		motion(l2, 0.13, Vector3.ZERO)
		pulse(at, color, 2.9, bounce)

func ko_shatter(at: Vector3, color: String):
	# Crisp dramatic defeat shatter: bright flash core + dual concentric energy waves + radial sparks!
	burst(at, "ffb94e", 34, 1.85)
	pulse(at, color, 8.2, Vector3.UP)
	pulse(at + Vector3.UP * 0.35, "ffe496", 5.6, Vector3(0.35, 0.9, 0.2).normalized())
	var core := trail(art.shapes.orb, at, "fff8e0")
	core.scale = Vector3.ONE * 1.35
	motion(core, 0.18, Vector3.ZERO, 0., 1.1)

func perfect_evade(at: Vector3, dir: Vector3):
	# Ethereal sleek cyan-gold time-dilation shock rings + upward spiral motes on Perfect Dodge!
	pulse(at + Vector3.UP * 0.85, "4ceeff", 4.6, Vector3.UP)
	pulse(at + Vector3.UP * 0.92, "ffd868", 2.8, dir.normalized() if dir.length_squared() > 0.01 else Vector3.FORWARD)
	burst_dir(at + Vector3.UP * 0.85, Vector3.UP, "62f6ff", 22, 1.25, 1.2)

func poise_break(at: Vector3):
	# Razor-sharp golden-cyan stagger break shockwave + shattering radial sparks (keeps hero & enemy silhouette crisp!)
	pulse(at, "ffdc72", 5.8, Vector3.UP)
	pulse(at + Vector3.UP * 0.22, "54f4ff", 4.1, Vector3(0.45, 0.85, 0.25).normalized())
	burst(at, "ffe278", 24, 1.55)
	var core := trail(art.shapes.orb, at, "ffe898")
	core.scale = Vector3.ONE * 0.64
	motion(core, 0.12, Vector3.ZERO, 0., 0.85)

func tire_smoke(at: Vector3, vel: Vector3, intense := false):
	# Soft billowing volumetric tire smoke puffs with smooth radial Fresnel fade (zero hard ring outline!)
	if smoke_material == null:
		smoke_material = ShaderMaterial.new()
		smoke_material.shader = Shader.new()
		smoke_material.shader.code = """shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.92, 0.94, 0.96);
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float soft = pow(ndv, 2.2);
	ALBEDO = tint;
	ALPHA = soft * 0.34;
}"""
	var puff := art.mesh_node(self, art.shapes.orb, smoke_material, at)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.scale = Vector3.ONE * rng.randf_range(0.32, 0.56 if intense else 0.44)
	motion(puff, rng.randf_range(0.34, 0.58), vel + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.65, 1.45), rng.randf_range(-0.7, 0.7)), -0.45, 2.25)

func smoke(at: Vector3, col_hex := "d8f4ff", scale_v := 1.0):
	# Dense volumetric Fresnel smoke cloud for tactical smoke grenades, burning vehicles & blast plumes!
	var key := "smk_" + col_hex
	if not spray_materials.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = Shader.new()
		sm.shader.code = """shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.84, 0.94, 1.0);
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float soft = pow(ndv, 1.85);
	ALBEDO = tint;
	ALPHA = soft * 0.62;
}"""
		sm.set_shader_parameter("tint", Color(col_hex))
		spray_materials[key] = sm
	var puff := art.mesh_node(self, art.shapes.orb, spray_materials[key], at)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.scale = Vector3.ONE * rng.randf_range(1.15, 1.85) * scale_v
	motion(puff, rng.randf_range(1.35, 2.2), Vector3(rng.randf_range(-0.85, 0.85), rng.randf_range(0.8, 1.85), rng.randf_range(-0.85, 0.85)), -0.35, 1.95)

func skid_mark(at: Vector3, fwd: Vector3, up_n: Vector3, surface := 0, wide := 1.0):
	var up := up_n.normalized() if up_n.length_squared() > 0.01 else Vector3.UP
	var z_axis := (fwd - up * fwd.dot(up)).normalized()
	if z_axis.length_squared() < 0.01: z_axis = Vector3.FORWARD
	var x_axis := up.cross(z_axis).normalized()
	var xf := Transform3D(Basis(x_axis * wide, up, z_axis), at + up * 0.042)
	# Surface palette: 0=Asphalt Rubber, 1=Mud/Grass Earth Rut, 2=Sand/Desert Groove, 3=Recessed Glacier-Shadow Snow Track!
	var col: Color = [
		Color(0.04, 0.05, 0.07, 0.74),
		Color(0.15, 0.10, 0.05, 0.80),
		Color(0.32, 0.20, 0.08, 0.78),
		Color(0.14, 0.24, 0.38, 0.74),
	][clampi(surface, 0, 3)]
	skids.set_instance_transform(skid_cursor, xf)
	skids.set_instance_color(skid_cursor, col)
	skid_cursor = (skid_cursor + 1) % SKID_CAPACITY
	skids.visible_instance_count = mini(SKID_CAPACITY, skids.visible_instance_count + 1)

func footprint(at: Vector3, yaw: float, up_n: Vector3, surface := 2, left_foot := true):
	var up := up_n.normalized() if up_n.length_squared() > 0.01 else Vector3.UP
	var fwd := Vector3(-sin(yaw), 0., -cos(yaw))
	var z_axis := (fwd - up * fwd.dot(up)).normalized()
	if z_axis.length_squared() < 0.01: z_axis = Vector3.FORWARD
	var x_axis := up.cross(z_axis).normalized()
	var side_off := x_axis * (-0.14 if left_foot else 0.14)
	var xf := Transform3D(Basis(x_axis, up, z_axis), at + side_off + up * 0.032)
	var col := Color(0.14, 0.24, 0.38, 0.74) if surface == 3 else (Color(0.30, 0.18, 0.08, 0.70) if surface == 2 else Color(0.14, 0.09, 0.05, 0.62))
	footprints.set_instance_transform(print_cursor, xf)
	footprints.set_instance_color(print_cursor, col)
	print_cursor = (print_cursor + 1) % PRINT_CAPACITY
	footprints.visible_instance_count = mini(PRINT_CAPACITY, footprints.visible_instance_count + 1)

func surface_spray(at: Vector3, vel: Vector3, surface: int):
	# Surface-matched tire/foot spray puffs: Sand gold dust, Snow powder, Grass/Mud earth, or Turquoise water splash!
	if surface <= 0:
		tire_smoke(at, vel, false)
		return
	var col_key := str("spray_", surface)
	if not spray_materials.has(col_key):
		var sm := ShaderMaterial.new()
		sm.shader = Shader.new()
		sm.shader.code = """shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.85, 0.75, 0.55);
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = pow(ndv, 2.0) * 0.42;
}"""
		var tint: Color = [Color(0.92, 0.94, 0.96), Color(0.38, 0.30, 0.18), Color(0.86, 0.70, 0.44), Color(0.90, 0.96, 1.0), Color(0.62, 0.95, 1.0)][clampi(surface, 0, 4)]
		sm.set_shader_parameter("tint", tint)
		spray_materials[col_key] = sm
	var puff := art.mesh_node(self, art.shapes.orb, spray_materials[col_key], at)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.scale = Vector3.ONE * rng.randf_range(0.26, 0.48)
	motion(puff, rng.randf_range(0.32, 0.56), vel + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.9, 2.1), rng.randf_range(-0.9, 0.9)), 3.2 if surface != 4 else 5.5, 1.85)

func eject_casing(at: Vector3, right_dir: Vector3, inherit_vel := Vector3.ZERO, caliber := 0):
	# Real 3D spinning metallic brass/shotgun shell casing ejected from breech with ground bounce physics!
	var r := right_dir.normalized() if right_dir.length_squared() > 0.01 else Vector3.RIGHT
	var slot: Dictionary = casing_pool[casing_cursor]
	slot.active = true
	slot.pos = at + r * 0.18
	slot.vel = inherit_vel * 0.35 + r * rng.randf_range(2.2, 3.8) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(2.1, 3.4), rng.randf_range(-0.6, 0.6))
	slot.rot = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	slot.rvel = Vector3(rng.randf_range(-18., 18.), rng.randf_range(-16., 16.), rng.randf_range(-18., 18.))
	slot.age = 0.0
	slot.life = 7.5
	slot.bounces = 0
	slot.scale = Vector3(1.45, 1.35, 1.45) if caliber == 1 else (Vector3(1.65, 1.85, 1.65) if caliber == 2 else Vector3.ONE)
	var col := Color("ffcf58") if caliber == 0 else (Color("e8382c") if caliber == 1 else Color("7cf6ff"))
	casings.set_instance_color(casing_cursor, col)
	casings.set_instance_transform(casing_cursor, Transform3D(Basis.from_euler(slot.rot).scaled_local(slot.scale), slot.pos))
	casing_cursor = (casing_cursor + 1) % CASING_CAPACITY
	casings.visible_instance_count = mini(CASING_CAPACITY, maxi(casings.visible_instance_count, casing_cursor if casing_cursor > 0 else CASING_CAPACITY))

func bullet_impact(at: Vector3, normal: Vector3, surface := 0, sound_ref = null):
	# Persistent scorch crater + surface-specific physical splash / snow / sand / ricochet debris!
	var up := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	if surface == 4:
		# Water splash column + expanding turquoise ripple rings!
		pulse(at + Vector3.UP * 0.08, "88fbff", 3.6, Vector3.UP)
		pulse(at + Vector3.UP * 0.12, "ffffff", 2.2, Vector3.UP)
		burst_dir(at + Vector3.UP * 0.1, Vector3.UP, "9ef8ff", 14, 1.25, 0.55)
		surface_spray(at + Vector3.UP * 0.35, Vector3.UP * 2.4, 4)
		if sound_ref: sound_ref.play("splash", -13., rng.randf_range(0.90, 1.18))
		return
	var z_axis := Vector3.FORWARD.cross(up)
	if z_axis.length_squared() < 0.01: z_axis = Vector3.RIGHT.cross(up)
	z_axis = z_axis.normalized()
	var x_axis := up.cross(z_axis).normalized()
	var sc := rng.randf_range(0.75, 1.25)
	var xf := Transform3D(Basis(x_axis * sc, up, z_axis * sc), at + up * 0.035)
	var dcol: Color = [Color("3a3028"), Color("2e2214"), Color("5c4224"), Color("6c88a8")][clampi(surface, 0, 3)]
	decals.set_instance_transform(decal_cursor, xf)
	decals.set_instance_color(decal_cursor, Color(dcol.r, dcol.g, dcol.b, 0.85))
	decal_cursor = (decal_cursor + 1) % DECAL_CAPACITY
	decals.visible_instance_count = mini(DECAL_CAPACITY, decals.visible_instance_count + 1)
	if surface == 0:
		burst_dir(at + up * 0.06, up, "ffe28a", 8, 0.95, 0.72)
	else:
		surface_spray(at + up * 0.14, up * 1.4, surface)
		burst_dir(at + up * 0.06, up, "f0d49a" if surface == 2 else ("e6f4ff" if surface == 3 else "967c54"), 6, 0.75, 0.85)

func feathers(at: Vector3, count := 7):
	# Fluttering ivory/sky feathers shed when ground birds burst startled into flight!
	for i in count:
		var f := art.piece(self, "box", at + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.2, 1.4), rng.randf_range(-0.9, 0.9)), Vector3(0.06, 0.015, 0.20), "fff6e8" if i % 2 == 0 else "ccecff")
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		motion(f, rng.randf_range(1.4, 2.4), Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(0.8, 2.0), rng.randf_range(-1.4, 1.4)), 1.35, 0.0, rng.randf_range(-5.5, 5.5))

func foliage_shower(at: Vector3, kind := 0, count := 22):
	# Cascading biome-accurate leaves, crimson maples, pink sakura petals, or falling snow chunks when trees are hit!
	var pals := [
		["58cf5e", "8ae870", "b4f482"], # 0: Tropical / Pacific sunlit emerald leaves
		["ff4e2a", "ff8636", "ffd04c"], # 1: Crimson Autumn Maple valley
		["ffa6c8", "ffd6e8", "ff7eb0"], # 2: Pink Sakura blossom shower
		["f2faff", "d2eeff", "ffffff"], # 3: Alpine Frost snow chunks
		["e8ba70", "c89452", "f4d692"], # 4: Desert dry twigs & golden sand
	]
	var pal: Array = pals[clampi(kind, 0, pals.size() - 1)]
	for i in count:
		var col: String = pal[i % pal.size()]
		var off := Vector3(rng.randf_range(-2.8, 2.8), rng.randf_range(-2.6, 1.8), rng.randf_range(-2.8, 2.8))
		var sz := Vector3(0.24, 0.20, 0.24) if kind == 3 else Vector3(0.24, 0.024, 0.38)
		var leaf := art.piece(self, "orb" if kind == 3 else "box", at + off, sz, col, 0.38 if kind in [1, 2, 3] else 0.14)
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var grav := 4.4 if kind == 3 else 1.55
		var life := rng.randf_range(1.8, 3.0) if kind != 3 else rng.randf_range(1.0, 1.7)
		motion(leaf, life, Vector3(rng.randf_range(-2.4, 2.4), rng.randf_range(0.5, 2.2), rng.randf_range(-2.4, 2.4)), grav, 0.0, rng.randf_range(-7.0, 7.0))

func water_wake(pos: Vector3, forward: Vector3, width := 1.0, alpha := 0.72):
	# Persistent V-shaped foaming turquoise-white wake trail left by speedboats & hydro-skiffs!
	var fwd := Vector3(forward.x, 0.0, forward.z)
	if fwd.length_squared() < 0.001: fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var sc_w := clampf(width, 0.55, 2.6)
	var xf := Transform3D(Basis(right * sc_w, Vector3.UP, fwd * clampf(0.85 + sc_w * 0.35, 0.9, 2.2)), Vector3(pos.x, pos.y + 0.12, pos.z))
	boat_wakes.set_instance_transform(boat_wake_cursor, xf)
	boat_wakes.set_instance_color(boat_wake_cursor, Color(0.88, 0.98, 1.0, clampf(alpha, 0.0, 0.92)))
	boat_wake_cursor = (boat_wake_cursor + 1) % WAKE_CAPACITY
	boat_wakes.visible_instance_count = mini(WAKE_CAPACITY, boat_wakes.visible_instance_count + 1)

func backfire_flash(at: Vector3, back_dir: Vector3, blue := true):
	# Crisp Ferrari twin-diffuser exhaust flame pop on turbo gear shift / nitro ignition!
	var col := "58ecff" if blue else "ff9438"
	var flame := trail(art.shapes.gem, at, col)
	flame.basis = art.from_y(back_dir).scaled_local(Vector3(0.22, 0.92, 0.22))
	motion(flame, 0.11, back_dir * 3.5, 0., 0.5)
	burst_dir(at, back_dir, col, 6, 0.85, 0.45)

func crescent_wave(at: Vector3, yaw: float, color: String):
	# Tier II 流岚刀「居合残月」flying golden-cyan crescent wave!
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var arc := trail(spark_mesh, at, color)
	arc.rotation = Vector3(0.06, yaw, 0.08)
	arc.scale = Vector3(2.8, 1.4, 2.8)
	motion(arc, 0.42, fwd * 28.0, 0., 0.65, 0.0)
	var gold := trail(spark_mesh, at + Vector3.UP * 0.08, "ffe278")
	gold.rotation = Vector3(0.06, yaw, -0.06)
	gold.scale = Vector3(2.3, 1.1, 2.3)
	motion(gold, 0.36, fwd * 30.0, 0., 0.5, 0.0)

func interact_ripple(at: Vector3, color: String):
	pulse(at, color, 2.2, Vector3.UP)
	burst_dir(at + Vector3.UP * 0.3, Vector3.UP, color, 8, 0.65, 0.95)

func tempest(at: Vector3):
	var base := at-Vector3.UP*.53
	burst(at,"55f5ff",59,2.53)
	pulse(base,"86ffff",24.)
	pulse(base+Vector3.UP*1.1,"ffe098",16.)
	for i in 18:
		var dir := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/18.)
		var side := dir.cross(Vector3.UP)
		var a := base+dir*rng.randf_range(2.2,5.)
		var b := a+dir*.8+side*2.2+Vector3.UP*rng.randf_range(3.,8.9)
		var c := "ffe097" if i%3==0 else "46edff"
		var shard := art.line(self,a,b,.32,c,2.6,"gem")
		motion(shard,.67,dir*8.+side*5.+Vector3.UP*3.7,0.,0.,1.4)
	for i in 4:
		var ring := trail(spark_mesh,base+Vector3.UP*i*.56,"65f5ff" if i%2==0 else "ffca55")
		ring.rotation = Vector3(.14,i*1.73,.17)
		ring.scale = Vector3.ONE*(3.6+i*.56)
		motion(ring,.72,Vector3.UP*(4.+i),0.,.87,8.7)

func number(at: Vector3, value: int, color: String, heavy := false, prefix := ""):
	var jitter := Vector3(rng.randf_range(-0.38, 0.38), rng.randf_range(-0.08, 0.24), rng.randf_range(-0.38, 0.38))
	var txt := (prefix + str(value)) if not prefix.is_empty() else str(value)
	numbers.append({"at":at + jitter,"text":txt,"age":0.,"color":Color("ff5248") if prefix.begins_with("爆头") else (Color("ffe87a") if heavy else Color(color)),"heavy":heavy or not prefix.is_empty()})

func clear():
	clear_sparks()
	clear_wake()
	skids.visible_instance_count = 0
	skid_cursor = 0
	footprints.visible_instance_count = 0
	print_cursor = 0
	decals.visible_instance_count = 0
	decal_cursor = 0
	boat_wakes.visible_instance_count = 0
	boat_wake_cursor = 0
	casings.visible_instance_count = 0
	casing_cursor = 0
	var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0., -999., 0.))
	for ci in casing_pool.size():
		casing_pool[ci].active = false
		casings.set_instance_transform(ci, zero_xf)
	for p in particles: p.node.queue_free()
	particles.clear()
	numbers.clear()

func clear_sparks():
	sparks.visible_instance_count = 0
	spark_cursor = 0
	spark_clock = 0.
	spark_end = 0.
	spark_material.set_shader_parameter("clock",0.)

func clear_wake():
	if wing_path.is_empty(): return
	wing_path.clear()
	wake.clear_surfaces()

func glide_wake(runner: Node3D):
	if not runner or not runner.visible or runner.wingspan<.73:
		clear_wake()
		return
	var first: Vector3 = runner.wing_tip(0)
	if not wing_path.is_empty() and first.distance_squared_to(wing_path[-2])>4.: clear_wake()
	wing_path.append(first)
	wing_path.append(runner.wing_tip(1))
	if wing_path.size()>WAKE_SAMPLES*2: wing_path = wing_path.slice(2)
	if wing_path.size()<4: return
	wake.clear_surfaces()
	for side in 2:
		wake.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for index in range(wing_path.size()-2,-1,-2):
			var weight := 1.-(wing_path.size()-2-index)/float(WAKE_SAMPLES*2)
			var width := Vector3.UP*(.009+.022*weight)
			wake.surface_set_color(Color(.54,.97,1.,weight*weight*.73))
			wake.surface_add_vertex(wing_path[index+side]-width)
			wake.surface_add_vertex(wing_path[index+side]+width)
		wake.surface_end()

func tick(dt: float, glider: Node3D = null, world_ref = null, sound_ref = null):
	glide_wake(glider)
	if spark_end>0.:
		spark_clock += dt
		if spark_clock>=spark_end: clear_sparks()
		else: spark_material.set_shader_parameter("clock",spark_clock)
	# Real 3D ballistic bounce & settle physics for ejected brass bullet shell casings!
	if casings.visible_instance_count > 0:
		var any_active := false
		for ci in casing_pool.size():
			var c: Dictionary = casing_pool[ci]
			if not c.active: continue
			c.age = float(c.age) + dt
			if float(c.age) >= float(c.life):
				c.active = false
				casings.set_instance_transform(ci, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0., -999., 0.)))
				continue
			any_active = true
			var vel: Vector3 = c.vel
			var pos: Vector3 = c.pos
			var rot: Vector3 = c.rot
			var rvel: Vector3 = c.rvel
			if vel.length_squared() > 0.002 or int(c.bounces) < 3:
				vel.y -= 19.5 * dt
				pos += vel * dt
				rot += rvel * dt
				var floor_y := 0.0
				if world_ref:
					var xz := Vector2(pos.x, pos.z)
					floor_y = maxf(world_ref.height(xz), world_ref.deck_height(xz, pos.y + 1.0))
				if pos.y <= floor_y + 0.03:
					pos.y = floor_y + 0.03
					if int(c.bounces) == 0 and sound_ref:
						sound_ref.play("casing", -17., rng.randf_range(0.88, 1.22))
					c.bounces = int(c.bounces) + 1
					if absf(vel.y) > 0.75 and int(c.bounces) <= 3:
						vel.y = absf(vel.y) * 0.42
						vel.x *= 0.62
						vel.z *= 0.62
						rvel *= 0.55
					else:
						vel = Vector3.ZERO
						rvel = Vector3.ZERO
						rot.x = PI * 0.5
				c.pos = pos
				c.vel = vel
				c.rot = rot
				c.rvel = rvel
			var fade := 1.0 - smoothstep(float(c.life) - 1.2, float(c.life), float(c.age))
			casings.set_instance_transform(ci, Transform3D(Basis.from_euler(rot).scaled_local(Vector3(c.scale) * fade), pos))
		if not any_active:
			casings.visible_instance_count = 0
	for i in range(particles.size()-1,-1,-1):
		var p := particles[i]
		var n: Node3D = p.node
		p.age += dt
		var t: float = p.age/p.life
		if t>=1.:
			n.queue_free()
			particles.remove_at(i)
			continue
		p.velocity.y -= p.gravity*dt
		n.position += p.velocity*dt
		if p.spin!=0.: n.rotate_y(p.spin*dt)
		if p.grow>0.:
			var factor: float = 1.+p.grow*(1.-pow(1.-t,3.))
			n.scale = p.scale*Vector3(factor,1.-t,factor)
		else:
			n.scale = p.scale*Vector3(1.-t,1.-t*t,1.-t)
	for i in range(numbers.size()-1,-1,-1):
		var p := numbers[i]
		p.age += dt
		p.at.y += dt*1.65
		if p.age>.72: numbers.remove_at(i)
