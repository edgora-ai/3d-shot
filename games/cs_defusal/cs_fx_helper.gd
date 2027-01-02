class_name CSFXHelper
extends RefCounted
## Layer 3 Tactical CS 5v5 VFX & Dynamic Prop Factory.
## Owns cached volumetric smoke meshes/materials, color-keyed tracer pools,
## live timed 3P star-spike muzzle flashes, distinct grenade canisters, and C4 LEDs.

const C4_GLB = preload("res://assets/props/c4_charge_pro.glb")
const GRENADE_GLB = preload("res://assets/props/frag_grenade_pro.glb")
const SMOKE_SHADER = preload("res://shaders/tactical_smoke.gdshader")
const BULLET_HOLE_SHADER = preload("res://shaders/cs_bullet_hole.gdshader")

static var _smoke_mats: Array[ShaderMaterial] = []
static var _unit_sphere: SphereMesh
static var _unit_tracer: BoxMesh
static var _tracer_mats: Dictionary = {}
static var _flash_core_mat: StandardMaterial3D
static var _flash_spike_mat: StandardMaterial3D
static var _flash_fwd_cone: CylinderMesh
static var _flash_fin_cone: CylinderMesh
static var _flash_core_cone: CylinderMesh
static var _led_mat: StandardMaterial3D
static var _led_mesh: SphereMesh
static var _nade_mats: Dictionary = {}
static var _decal_mesh: PlaneMesh
static var _decal_mat: ShaderMaterial
static var _puff_mat: StandardMaterial3D
static var _fire_mat_core: StandardMaterial3D
static var _fire_mat_outer: StandardMaterial3D
static var _fire_mesh: CylinderMesh


static func clear_caches() -> void:
	_smoke_mats.clear()
	_unit_sphere = null
	_unit_tracer = null
	_tracer_mats.clear()
	_flash_core_mat = null
	_flash_spike_mat = null
	_flash_fwd_cone = null
	_flash_fin_cone = null
	_flash_core_cone = null
	_led_mat = null
	_led_mesh = null
	_nade_mats.clear()
	_decal_mesh = null
	_decal_mat = null
	_puff_mat = null
	_fire_mat_core = null
	_fire_mat_outer = null
	_fire_mesh = null


static func spawn_smoke_volume(parent: Node3D, pos: Vector3) -> Node3D:
	## Optimized 6-puff volumetric smoke (cached unit SphereMesh + cached ShaderMaterials).
	if _smoke_mats.is_empty():
		for si in 4:
			var smat := ShaderMaterial.new()
			smat.shader = SMOKE_SHADER
			smat.set_shader_parameter("smoke_lit", Color(0.92, 0.94, 0.95))
			smat.set_shader_parameter("smoke_shadow", Color(0.54, 0.60, 0.66))
			smat.set_shader_parameter("density", 0.88)
			smat.set_shader_parameter("seed_offset", float(si) * 3.7)
			_smoke_mats.append(smat)
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 1.0
		_unit_sphere.height = 1.85
		_unit_sphere.radial_segments = 18
		_unit_sphere.rings = 10
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var puffs := [
		[Vector3(0.0, 1.50, 0.0), 2.35],
		[Vector3(1.55, 1.15, 0.95), 2.05],
		[Vector3(-1.55, 1.18, 0.88), 2.00],
		[Vector3(1.38, 1.20, -1.08), 1.98],
		[Vector3(-1.42, 1.14, -1.02), 2.02],
		[Vector3(0.10, 2.48, -0.12), 1.92],
	]
	for idx in puffs.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _unit_sphere
		mi.material_override = _smoke_mats[idx % _smoke_mats.size()]
		mi.position = puffs[idx][0]
		mi.scale = Vector3.ONE * float(puffs[idx][1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


static func spawn_tracer(parent: Node3D, a: Vector3, b: Vector3, col: Color, tracers_out: Array[Dictionary]) -> void:
	var key := col.to_html(false)
	var mat: StandardMaterial3D = _tracer_mats.get(key, null)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col
		_tracer_mats[key] = mat
	if _unit_tracer == null:
		_unit_tracer = BoxMesh.new()
		_unit_tracer.size = Vector3(0.022, 0.022, 1.0)
	var length := a.distance_to(b)
	if length < 0.25 or not is_instance_valid(parent):
		return
	var dir := (b - a).normalized()
	var seg_len := minf(length * 0.55, 3.2)
	var seg_a := a + dir * minf(0.28, length * 0.15)
	var seg_b := seg_a + dir * seg_len
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_tracer
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = seg_a.lerp(seg_b, 0.5)
	mi.look_at(seg_b, Vector3.UP)
	mi.scale = Vector3(0.85, 0.85, seg_len)
	tracers_out.append({"node": mi, "t": 0.075, "dur": 0.075, "a": seg_a, "b": b, "dir": dir, "seg_len": seg_len, "move": length > 4.0})


static func spawn_muzzle_flash(parent: Node3D, muzzle_w: Vector3, fwd: Vector3, is_ct: bool, tracers_out: Array[Dictionary], dur := 0.065) -> void:
	## Live gameplay tapered multi-lobe star-spike 3P muzzle flash + distance-faded bounce light!
	if not is_instance_valid(parent):
		return
	if _flash_core_mat == null:
		_flash_core_mat = StandardMaterial3D.new()
		_flash_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_core_mat.albedo_color = Color(1.0, 0.96, 0.72, 0.96)
		_flash_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if _flash_spike_mat == null:
		_flash_spike_mat = StandardMaterial3D.new()
		_flash_spike_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_spike_mat.albedo_color = Color(1.0, 0.58, 0.12, 0.88)
		_flash_spike_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_spike_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_spike_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _flash_fwd_cone == null:
		_flash_fwd_cone = CylinderMesh.new()
		_flash_fwd_cone.top_radius = 0.002; _flash_fwd_cone.bottom_radius = 0.052; _flash_fwd_cone.height = 0.34; _flash_fwd_cone.radial_segments = 8
	if _flash_fin_cone == null:
		_flash_fin_cone = CylinderMesh.new()
		_flash_fin_cone.top_radius = 0.002; _flash_fin_cone.bottom_radius = 0.030; _flash_fin_cone.height = 0.22; _flash_fin_cone.radial_segments = 6
	if _flash_core_cone == null:
		_flash_core_cone = CylinderMesh.new()
		_flash_core_cone.top_radius = 0.002; _flash_core_cone.bottom_radius = 0.025; _flash_core_cone.height = 0.16; _flash_core_cone.radial_segments = 8
	var root := Node3D.new()
	parent.add_child(root)
	var dir := fwd.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	root.global_position = muzzle_w + dir * 0.02
	root.look_at(root.global_position + dir, Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT)
	var cmi := MeshInstance3D.new()
	cmi.mesh = _flash_fwd_cone; cmi.material_override = _flash_spike_mat
	cmi.rotation_degrees = Vector3(-90.0, 0.0, 0.0); cmi.position = Vector3(0.0, 0.0, -0.17)
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cmi)
	for fi in 4:
		var fmi := MeshInstance3D.new()
		fmi.mesh = _flash_fin_cone; fmi.material_override = _flash_spike_mat
		var ang := float(fi) * PI * 0.5 + 0.38
		fmi.position = Vector3(cos(ang) * 0.08, sin(ang) * 0.08, -0.05)
		fmi.rotation = Vector3(0.0, 0.0, ang - PI * 0.5)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fmi)
	var kmi := MeshInstance3D.new()
	kmi.mesh = _flash_core_cone; kmi.material_override = _flash_core_mat
	kmi.rotation_degrees = Vector3(-90.0, 0.0, 0.0); kmi.position = Vector3(0.0, 0.0, -0.08)
	kmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(kmi)
	var flash_light := OmniLight3D.new()
	flash_light.light_color = Color("7de4ff") if is_ct else Color("ffaa42")
	flash_light.light_energy = 2.6
	flash_light.omni_range = 3.2
	flash_light.distance_fade_enabled = true
	flash_light.distance_fade_begin = 28.0
	flash_light.distance_fade_length = 12.0
	root.add_child(flash_light)
	tracers_out.append({"node": root, "t": dur})


static func spawn_thrown_nade(parent: Node3D, kind: String, pos: Vector3) -> Node3D:
	var gn := GRENADE_GLB.instantiate() as Node3D
	gn.position = pos
	gn.scale = Vector3.ONE * 1.15
	if not _nade_mats.has(kind):
		var m := StandardMaterial3D.new()
		m.metallic = 0.28; m.roughness = 0.42
		if kind == "flash":
			m.albedo_color = Color("dce8f2")
		elif kind == "smoke":
			m.albedo_color = Color("4a6e7c")
		elif kind == "molo":
			m.albedo_color = Color("d85a1c")
			m.emission_enabled = true
			m.emission = Color("ff7a22")
			m.emission_energy_multiplier = 0.65
		else:
			m.albedo_color = Color("3c4b34")
		_nade_mats[kind] = m
	var tint_mat: StandardMaterial3D = _nade_mats[kind]
	for mn in gn.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D and ("olive" in sm.resource_name.to_lower() or "body" in sm.resource_name.to_lower() or s == 0):
				mi.set_surface_override_material(s, tint_mat)
	parent.add_child(gn)
	return gn


static func spawn_planted_c4(parent: Node3D, world_pos: Vector3) -> Dictionary:
	var c4 := C4_GLB.instantiate() as Node3D
	c4.position = world_pos + Vector3.UP * 0.004
	c4.scale = Vector3.ONE * 1.25
	parent.add_child(c4)
	if _led_mat == null:
		_led_mat = StandardMaterial3D.new()
		_led_mat.albedo_color = Color("ff1e16")
		_led_mat.emission_enabled = true
		_led_mat.emission = Color("ff281c")
		_led_mat.emission_energy_multiplier = 8.5
	if _led_mesh == null:
		_led_mesh = SphereMesh.new()
		_led_mesh.radius = 0.008; _led_mesh.height = 0.016
		_led_mesh.radial_segments = 12; _led_mesh.rings = 8
	var led_sock := CoreSocketContract.find_socket(c4, "Socket_LED")
	var led := MeshInstance3D.new()
	led.mesh = _led_mesh
	led.material_override = _led_mat
	led.position = led_sock.position if is_instance_valid(led_sock) else Vector3(0.044, 0.098, -0.042)
	var led_light := OmniLight3D.new()
	led_light.light_color = Color("ff2418")
	led_light.light_energy = 1.15
	led_light.omni_range = 0.75
	led_light.distance_fade_enabled = true
	led_light.distance_fade_begin = 26.0
	led_light.distance_fade_length = 12.0
	led.add_child(led_light)
	c4.add_child(led)
	return {"node": c4, "led": led}


static func spawn_bullet_decal(parent: Node3D, world_pos: Vector3, normal: Vector3, pool: Array[Node3D]) -> void:
	## Circular procedural scorched bullet crater + cracked dust halo (zero flat square artifacts!)
	if not is_instance_valid(parent):
		return
	if _decal_mesh == null:
		_decal_mesh = PlaneMesh.new()
		_decal_mesh.size = Vector2(0.145, 0.145)
		_decal_mesh.orientation = PlaneMesh.FACE_Z
	if _decal_mat == null:
		_decal_mat = ShaderMaterial.new()
		_decal_mat.shader = BULLET_HOLE_SHADER
	var mi: MeshInstance3D
	if pool.size() >= 48:
		mi = pool.pop_front() as MeshInstance3D
		if not is_instance_valid(mi):
			mi = MeshInstance3D.new()
			mi.mesh = _decal_mesh
			mi.material_override = _decal_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
	else:
		mi = MeshInstance3D.new()
		mi.mesh = _decal_mesh
		mi.material_override = _decal_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	var n := normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector3.UP
	var up_ref := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var x_ax := up_ref.cross(n).normalized()
	var y_ax := n.cross(x_ax).normalized()
	mi.global_transform = Transform3D(Basis(x_ax, y_ax, n), world_pos + n * 0.014)
	pool.append(mi)


static func spawn_muzzle_smoke(parent: Node3D, pos: Vector3, fwd: Vector3, tracers_out: Array[Dictionary]) -> void:
	## Brief translucent gunpowder barrel smoke puff adding tactile recoil weight to every rifle shot!
	if not is_instance_valid(parent):
		return
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 1.0; _unit_sphere.height = 1.85; _unit_sphere.radial_segments = 14; _unit_sphere.rings = 8
	if _puff_mat == null:
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.albedo_color = Color(0.86, 0.84, 0.80, 0.24)
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.roughness = 0.96
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_sphere
	mi.material_override = _puff_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + fwd * 0.08
	mi.scale = Vector3.ONE * 0.08
	parent.add_child(mi)
	tracers_out.append({"node": mi, "t": 0.16, "dur": 0.16, "smoke_puff": true, "vel": fwd * 1.4 + Vector3.UP * 0.65})


static func spawn_fire_pool(parent: Node3D, pos: Vector3, radius := 3.4) -> Node3D:
	## Area-denial Molotov / Incendiary fire pool with layered glowing embers & warm dynamic flicker light!
	if not is_instance_valid(parent):
		return Node3D.new()
	if _fire_mat_core == null:
		_fire_mat_core = StandardMaterial3D.new()
		_fire_mat_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fire_mat_core.albedo_color = Color(1.0, 0.72, 0.18, 0.86)
		_fire_mat_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fire_mat_core.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if _fire_mat_outer == null:
		_fire_mat_outer = StandardMaterial3D.new()
		_fire_mat_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fire_mat_outer.albedo_color = Color(0.96, 0.28, 0.06, 0.72)
		_fire_mat_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fire_mat_outer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if _fire_mesh == null:
		_fire_mesh = CylinderMesh.new()
		_fire_mesh.top_radius = 0.08; _fire_mesh.bottom_radius = 0.65; _fire_mesh.height = 0.78; _fire_mesh.radial_segments = 10
	var root := Node3D.new()
	root.position = pos + Vector3.UP * 0.04
	parent.add_child(root)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = radius; dm.bottom_radius = radius * 1.04; dm.height = 0.05; dm.radial_segments = 18
	disc.mesh = dm
	disc.material_override = _fire_mat_outer
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var offsets := [
		Vector3(0.0, 0.36, 0.0), Vector3(1.15, 0.30, 0.65), Vector3(-1.10, 0.32, 0.72),
		Vector3(0.92, 0.28, -1.05), Vector3(-0.98, 0.30, -0.92), Vector3(0.0, 0.28, 1.55), Vector3(0.15, 0.26, -1.48),
	]
	for i in offsets.size():
		var fl := MeshInstance3D.new()
		fl.mesh = _fire_mesh
		fl.material_override = _fire_mat_core if (i % 2 == 0) else _fire_mat_outer
		fl.position = offsets[i] * (radius / 3.4)
		fl.scale = Vector3(1.25 if i == 0 else 0.92, 1.15 if i == 0 else 0.85, 1.25 if i == 0 else 0.92)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fl)
	var fl_light := OmniLight3D.new()
	fl_light.position = Vector3(0.0, 0.9, 0.0)
	fl_light.light_color = Color("ff7828")
	fl_light.light_energy = 2.8
	fl_light.omni_range = radius * 2.6
	fl_light.shadow_enabled = false
	fl_light.distance_fade_enabled = true
	fl_light.distance_fade_begin = 28.0
	fl_light.distance_fade_length = 12.0
	root.add_child(fl_light)
	return root


static func prewarm_mobile_shaders(cam: Camera3D) -> Node3D:
	## Forces Android GLES3 driver to compile & cache smoke, decal, tracer & fire GLSL shaders
	## behind the opaque warmup veil so the first real gunshot/grenade has ZERO compile hitch!
	if not is_instance_valid(cam):
		return null
	var rig := Node3D.new()
	rig.name = "CSMobileShaderPrewarm"
	rig.position = Vector3(0.0, 0.0, -2.0)
	rig.scale = Vector3.ONE * 0.002
	rig.set_meta("ttl", 4)
	cam.add_child(rig)
	spawn_smoke_volume(rig, Vector3.ZERO)
	if _decal_mesh == null:
		_decal_mesh = PlaneMesh.new(); _decal_mesh.size = Vector2(0.14, 0.14)
	if _decal_mat == null:
		_decal_mat = ShaderMaterial.new(); _decal_mat.shader = BULLET_HOLE_SHADER
	var dmi := MeshInstance3D.new()
	dmi.mesh = _decal_mesh; dmi.material_override = _decal_mat; dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(dmi)
	var dummy_t: Array[Dictionary] = []
	spawn_tracer(rig, Vector3(-0.5, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), Color("ffe894"), dummy_t)
	spawn_fire_pool(rig, Vector3.ZERO, 1.0)
	return rig
