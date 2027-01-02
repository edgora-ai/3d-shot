extends Node3D

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const MECH_GLB = preload("res://assets/enemies/mech_guard.glb")
const DRONE_GLB = preload("res://assets/enemies/drone_scout.glb")
const BOSS_GLB = preload("res://assets/enemies/boss_core.glb")
const SHIELD_GLB = preload("res://assets/props/aegis_shield_pro.glb")
const MORTAR_GLB = preload("res://assets/props/mortar_pack_pro.glb")
static var _enemy_mesh_cache := {}
static var _hit_overlay_mat: StandardMaterial3D
enum Role { GUARD, SCOUT, MEDIC, TITAN }
const ROLES = ["重卫","飞翼","织愈","垂星之主"]
const MEND_RANGE = 9.
var role := Role.GUARD
var side := 1
var skill := 0.
var shield := 0.
var halo: Node3D
var art: Art
var shell: Node3D
var gem: Node3D
var hands: Array[Node3D] = []
var home: Vector2
var site: int
var kind: int
var hp: float
var max_hp: float
var poise := 80.
var max_poise := 80.
var broken := 0.
var flash := 0.
var stagger := 0.
var cooldown := 0.
var windup := 0.
var windup_max := 0.49
var strike_anim := 0.
var clock := 0.
var kick := Vector2.ZERO
var hit_local := Vector2.ZERO
var locked := Vector2.ZERO
var flash_meshes: Array[MeshInstance3D] = []
static var _poise_overlay_mat: StandardMaterial3D
static var _telegraph_overlay_mat: StandardMaterial3D
var alert := false
var shadow: Node3D
var warning: Node3D
var ally := false
var legs: Array[Node3D] = []
var rotor: Node3D
var mech_anim: AnimationPlayer
var mech_skel: Skeleton3D
var mech_bones := {}
var mech_skel_xf := Transform3D.IDENTITY
var mech_shield_bone := -1
var gait := 0.
var stride := 0.
var detour := Vector2.ZERO
var reroute := 0.
var juke := 0.
# BotW Diverse Camp Enemy Archetypes + Nighttime Campfire Sleep + Ragdoll Collapse!
var variant := 0  # 0 = Standard, 1 = Shieldbearer (盾卫), 2 = Bomber (爆破手), 3 = Blink Stalker (疾风影刃)
var shield_node: Node3D = null
var shield_broken := false
var mortar_pack: Node3D = null
var blink_blades: Array[Node3D] = []
var sleeping := false
var ragdoll_t := 0.0
var ragdoll_vel := Vector3.ZERO
var ragdoll_ang := Vector3.ZERO
var last_hit_actual := 0.0
var last_shield_blocked := false
var last_shield_shattered := false

func archetype_name() -> String:
	if kind == 2: return "垂星巨像"
	if kind == 1: return "织愈辅助机" if role == Role.MEDIC else "巡航侦察机"
	match variant:
		1: return "霜盾重卫"
		2: return "雷鸣炮手"
		3: return "疾风影刃"
		_: return "守望机兵"

static func clear_caches():
	_enemy_mesh_cache.clear()
	_hit_overlay_mat = null
	_poise_overlay_mat = null
	_telegraph_overlay_mat = null

func build(shared: Art, idx: int, type: int, spawn: Vector2, ground: Vector3, friendly := false, medic := false):
	ally = friendly
	side = 0 if friendly else 1
	role = Role.MEDIC if medic else [Role.GUARD,Role.SCOUT,Role.TITAN][type]
	art = shared
	site = idx
	kind = type
	home = spawn
	position = ground
	max_hp = [96.,74.,760.][kind]
	hp = max_hp
	max_poise = [84.,62.,320.][kind]
	poise = max_poise
	broken = 0.
	clock = spawn.length()
	cooldown = 1.+fposmod(clock,1.3)
	if kind==2: scale = Vector3.ONE*2.05
	if not art: return
	var light := "60fcff" if ally else "ff4b3a"
	var model := str("sentinel/",kind,"/",role,"/",ally,"/",idx==-3)
	shell = art.node(self)

	# Mount genuine artist-modeled commercial sci-fi GLB!
	# kind==0 (GUARD): Real Animated Skeletal BrainStem Mech (shared cached mesh + 3 pooled materials, blob shadow!)
	if kind == 0:
		var mkey := "mech/" + str(ally)
		var inst := MECH_GLB.instantiate()
		inst.name = "ProMechRig"
		# BrainStem Anim_0 t=0.0 stands upright with level armored soles -> seat cleanly ON TOP of grass turf (ZERO sunken boots!)
		inst.rotation.y = PI
		inst.position.y = -0.50
		for n in inst.find_children("*","MeshInstance3D",true,false):
			var mi := n as MeshInstance3D
			if not mi or not mi.mesh: continue
			if not _enemy_mesh_cache.has(mkey):
				var src_m: Mesh = mi.mesh
				# 4-tier AAA Tactical PBR Material Assignment + SurfaceTool Merge (double-sided armor prevents thin-shell chest voids!)
				var mat_glow := StandardMaterial3D.new()
				mat_glow.albedo_color = Color("5ef5ff") if ally else Color("ff3b22")
				mat_glow.emission_enabled = true
				mat_glow.emission = mat_glow.albedo_color
				mat_glow.emission_energy_multiplier = 2.8
				mat_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
				var mat_titanium := StandardMaterial3D.new()
				mat_titanium.albedo_color = Color("b6d8f0") if ally else Color("a8b6c8")
				mat_titanium.metallic = 0.76; mat_titanium.roughness = 0.28
				mat_titanium.cull_mode = BaseMaterial3D.CULL_DISABLED
				var mat_armor := StandardMaterial3D.new()
				mat_armor.albedo_color = Color("3a6a92") if ally else Color("526276")
				mat_armor.metallic = 0.64; mat_armor.roughness = 0.34
				mat_armor.cull_mode = BaseMaterial3D.CULL_DISABLED
				var mat_dark := StandardMaterial3D.new()
				mat_dark.albedo_color = Color("263d54") if ally else Color("343f4e")
				mat_dark.metallic = 0.58; mat_dark.roughness = 0.40
				mat_dark.cull_mode = BaseMaterial3D.CULL_DISABLED
				var buckets := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
				var bucket_mats := [mat_glow, mat_titanium, mat_armor, mat_dark]
				var bucket_used := [false, false, false, false]
				for bi in 4: buckets[bi].begin(Mesh.PRIMITIVE_TRIANGLES)
				for s in src_m.get_surface_count():
					var m := src_m.surface_get_material(s)
					var bi := 3
					if m is StandardMaterial3D:
						var mname := m.resource_name.to_lower()
						if "eye" in mname or "radiator" in mname or "shockin" in mname or "headgrill" in mname or "intestinein" in mname:
							bi = 0
						elif "bayonet" in mname or "thigh" in mname or "flange" in mname or "fillet" in mname or "canister" in mname or "calf" in mname or "discin" in mname:
							bi = 1
						elif "headcase" in mname or "headhorn" in mname or "pipe" in mname or "component" in mname or "necksink" in mname or "armplate" in mname or "cover" in mname or "guard" in mname or "pad" in mname or "skeleton" in mname or "bracket" in mname or "bar" in mname or "hipsphere" in mname or "intestineout" in mname or "disc" in mname:
							bi = 2
					buckets[bi].append_from(src_m, s, Transform3D.IDENTITY)
					bucket_used[bi] = true
				var merged := ArrayMesh.new()
				for bi in 4:
					if bucket_used[bi]:
						var sidx := merged.get_surface_count()
						buckets[bi].commit(merged)
						merged.surface_set_material(sidx, bucket_mats[bi])
				_enemy_mesh_cache[mkey] = merged if merged.get_surface_count() > 0 else src_m.duplicate()
			mi.mesh = _enemy_mesh_cache[mkey]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if idx != -3: mi.visibility_range_end = 200.0
		shell.add_child(inst)
		var aps := inst.find_children("*","AnimationPlayer",true,false)
		if not aps.is_empty():
			mech_anim = aps[0] as AnimationPlayer
			mech_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var anims := mech_anim.get_animation_list()
			if not anims.is_empty():
				mech_anim.play(anims[0])
				# Lock onto upright standing combat-ready frame 0 (Anim_0 stands Z-up rest pose upright & lowers arms to waist!)
				mech_anim.seek(0.0, true)
				mech_anim.speed_scale = 0.0
		var sks := inst.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			mech_skel = sks[0] as Skeleton3D
			var sxf := Transform3D.IDENTITY
			var cur_n: Node = mech_skel
			while cur_n != null and cur_n != shell:
				if cur_n is Node3D: sxf = (cur_n as Node3D).transform * sxf
				cur_n = cur_n.get_parent()
			mech_skel_xf = sxf
			mech_shield_bone = mech_skel.find_bone("Node_15")
			if mech_shield_bone < 0: mech_shield_bone = mech_skel.find_bone("Node_14")
			# Capture Anim_0 t=0.0 upright combat poses AND skeleton-space global bases so procedural pitch/yaw rotates around TRUE model axes!
			for bk in ["Node_4", "Node_5", "Node_8", "Node_9", "Node_12", "Node_13", "Node_14", "Node_18", "Node_19", "Node_20"]:
				var bi := mech_skel.find_bone(bk)
				if bi >= 0:
					mech_bones[bk] = {
						"idx": bi,
						"base": mech_skel.get_bone_pose_rotation(bi),
						"gbasis": mech_skel.get_bone_global_pose(bi).basis.orthonormalized(),
					}
		# Mount BotW Camp Archetype Gear cleanly on front-left forearm (-Z) & rear back (+Z) now that Mech faces -Z forward!
		if not ally and idx >= -1:
			variant = int(absf(spawn.x + spawn.y)) % 4
			if variant == 1:
				var sh_inst := SHIELD_GLB.instantiate() as Node3D
				sh_inst.name = "AegisShield"
				sh_inst.position = Vector3(-0.34, 0.72, -0.14)
				sh_inst.rotation = Vector3(0.0, 0.16, 0.0)
				sh_inst.scale = Vector3.ONE * 0.42
				for sn in sh_inst.find_children("*", "MeshInstance3D", true, false):
					var smi := sn as MeshInstance3D
					if smi:
						smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						smi.visibility_range_end = 195.0
				# Luminous cyan energy buckler rim makes frontal shield immediately readable from 25m away!
				var sh_rim := art.piece(sh_inst, "ring", Vector3(0.0, 0.0, -0.06), Vector3(1.45, 0.16, 1.45), "5ef6ff", 2.8, Vector3(PI * 0.5, 0.0, 0.0))
				sh_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				shell.add_child(sh_inst)
				shield_node = sh_inst
			elif variant == 2:
				var mp_inst := MORTAR_GLB.instantiate() as Node3D
				mp_inst.name = "MortarPack"
				mp_inst.position = Vector3(0.0, 1.18, 0.30)
				mp_inst.scale = Vector3.ONE * 0.75
				for mn in mp_inst.find_children("*", "MeshInstance3D", true, false):
					var mmi := mn as MeshInstance3D
					if mmi:
						mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						mmi.visibility_range_end = 195.0
				shell.add_child(mp_inst)
				mortar_pack = mp_inst
			elif variant == 3:
				# 疾风影刃 (Blink Stalker): agile sleek silhouette + twin glowing crimson-violet wrist blades!
				max_hp = 82.0; hp = max_hp; max_poise = 64.0; poise = max_poise
				shell.scale = Vector3(0.90, 1.06, 0.90)
				for bs: float in [-1.0, 1.0]:
					var bnode := art.piece(shell, "gem", Vector3(bs * 0.44, 0.72, -0.34), Vector3(0.055, 0.54, 0.12), "ff3ea8", 3.4, Vector3(1.18, 0.0, bs * 0.14))
					bnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					blink_blades.append(bnode)
				var crest := art.piece(shell, "gem", Vector3(0.0, 1.38, -0.06), Vector3(0.11, 0.24, 0.26), "ff3ea8", 3.0, Vector3(-0.35, 0.0, 0.0))
				crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		# kind==1 (SCOUT/MEDIC: Khronos AAA PBR DamagedHelmet Drone) & kind==2 (TITAN: PrimaryIonDrive Core)
		var cache_key := str(kind,"/",ally,"/",role==Role.MEDIC)
		if not _enemy_mesh_cache.has(cache_key):
			var src_scene: PackedScene = DRONE_GLB if kind==1 else BOSS_GLB
			var inst := src_scene.instantiate()
			var found_mesh: Mesh = null
			for n in inst.find_children("*","MeshInstance3D",true,false):
				var mi := n as MeshInstance3D
				if mi and mi.mesh:
					found_mesh = mi.mesh.duplicate()
					for s in found_mesh.get_surface_count():
						var m := found_mesh.surface_get_material(s)
						if m is StandardMaterial3D:
							var sm: StandardMaterial3D = m.duplicate()
							if kind == 1:
								if ally: sm.albedo_color = Color(0.68, 0.90, 1.0)
								elif role == Role.MEDIC: sm.albedo_color = Color(0.75, 1.0, 0.88)
								if sm.emission_enabled:
									sm.emission = Color("4ef8ff") if ally else (Color("6dffb8") if role==Role.MEDIC else Color("ff5528"))
									sm.emission_energy_multiplier = 2.4
							else:
								# Radiant Ivory-Gold & Cobalt Celestial Titan armor instead of unreadable pitch-black silhouettes!
								var b_lum := sm.albedo_color.get_luminance()
								if b_lum < 0.22:
									sm.albedo_color = Color("2e486c")
								else:
									sm.albedo_color = sm.albedo_color.lerp(Color("f2e6cf"), 0.55)
								sm.metallic = clampf(sm.metallic, 0.35, 0.62)
								sm.roughness = clampf(sm.roughness, 0.26, 0.42)
								if s % 2 == 1:
									sm.emission_enabled = true
									sm.emission = Color("64f4ff") if s % 4 == 1 else Color("ffcb64")
									sm.emission_energy_multiplier = 2.4
							found_mesh.surface_set_material(s, sm)
					break
			inst.free()
			_enemy_mesh_cache[cache_key] = found_mesh
		var body_mi := MeshInstance3D.new()
		body_mi.name = "ProMechMesh"
		body_mi.mesh = _enemy_mesh_cache[cache_key]
		if kind == 2:
			body_mi.position = Vector3(0.0, 1.55, 0.0)
		shell.add_child(body_mi)
		if kind == 2:
			# Majestic Celestial Seraph Archon silhouette for Final Boss & Outer World Bosses (6 luminous wing blades/side + gilded crown + armored shoulder pauldrons + floating plasma core!)
			var archon_kit := art.node(shell, Vector3(0.0, 1.55, 0.0))
			archon_kit.name = "BossArchonKit"
			# Central floating celestial plasma chest core + sculpted ivory-gold diamond cuirass & tapered astral spire
			art.piece(archon_kit, "gem", Vector3(0.0, 0.14, -0.56), Vector3(0.42, 0.72, 0.30), light, 4.0)
			art.piece(archon_kit, "hex", Vector3(0.0, 0.56, -0.28), Vector3(1.08, 0.24, 0.52), "f4ead4", 0.45, Vector3(0.18, 0.0, 0.0))
			art.piece(archon_kit, "gem", Vector3(0.0, -0.46, 0.0), Vector3(0.62, 0.88, 0.58), "2d4c76", 0.35)
			art.piece(archon_kit, "ring", Vector3(0.0, -0.34, 0.0), Vector3(0.96, 0.14, 0.96), "ffd870", 2.4)
			# Radiant gilded Astral Halo Crown atop the Titan
			art.piece(archon_kit, "ring", Vector3(0.0, 1.26, 0.0), Vector3(1.32, 0.18, 1.32), "ffe078", 3.4)
			art.piece(archon_kit, "gem", Vector3(0.0, 1.54, 0.0), Vector3(0.30, 0.62, 0.30), light, 4.2)
			# Sculpted Twin Swept Pauldrons + 5-Feather Seraph Energy Wings on each flank!
			for s_flank: float in [-1.0, 1.0]:
				art.piece(archon_kit, "gem", Vector3(s_flank * 0.92, 0.54, -0.06), Vector3(0.54, 0.76, 0.52), "f4ead4", 0.35, Vector3(0.10, 0.0, -s_flank * 0.55))
				art.piece(archon_kit, "gem", Vector3(s_flank * 1.06, 0.72, -0.06), Vector3(0.24, 0.64, 0.28), "ffd468", 2.8, Vector3(0.12, 0.0, -s_flank * 0.68))
				for fi in 5:
					var ft := float(fi) / 4.0
					var fx_p := s_flank * (1.28 + ft * 1.38)
					var fy_p := 0.88 - ft * 0.74
					var fz_p := 0.36 + ft * 0.28
					var flen := lerpf(1.65, 0.88, ft)
					var fang := -s_flank * lerpf(0.36, 1.18, ft)
					var fcol := "ffe078" if fi % 2 == 0 else light
					art.piece(archon_kit, "gem", Vector3(fx_p, fy_p, fz_p), Vector3(0.18, flen, 0.08), fcol, 3.2, Vector3(0.16, 0.0, fang))
				# Floating armored greave fins below torso
				art.piece(archon_kit, "gem", Vector3(s_flank * 0.52, -1.02, -0.08), Vector3(0.26, 0.92, 0.34), "efe4cc", 0.25, Vector3(0.08, 0.0, s_flank * 0.12))
			art.fuse(archon_kit, model + "/archon_kit")

	# Keep clean tactical role indicators (medic cross, arena shield halo, hovering gyro-ring, weapon hand pivots & hit gem)
	if role==Role.MEDIC:
		for sign_side in [-1.,1.]:
			var panel := Vector3(sign_side*.76,1.88,0.)
			for axis in [Vector3(.26,.07,.08),Vector3(.07,.26,.08)]: art.piece(shell,"box",panel,axis,"7dffca",1.8)
	elif role==Role.GUARD and idx==-3:
		halo = art.node(self)
		for layer in 3: art.piece(halo,"ring",Vector3.UP*(.68+layer*.36),Vector3(2.,1.2,2.),light,1.5)
		art.fuse(halo,model+"/halo")
		halo.visible = false
	if kind!=0:
		# Sleek thin sci-fi gyro-stabilizer ring behind hovering drone / boss titan
		rotor = art.node(shell,Vector3(0,1.46,.32))
		var r_rad := 1.48 if kind==1 else 2.25
		art.piece(rotor,"ring",Vector3.ZERO,Vector3(r_rad,.26,r_rad),light,2.2,Vector3(PI*.5,0,0))
		art.piece(rotor,"ring",Vector3.ZERO,Vector3(r_rad*.78,.18,r_rad*.78),"d8b46c",1.1,Vector3(PI*.5,0,0))
		art.fuse(rotor,model+"/rotor")
	gem = art.piece(art.node(shell),"gem",Vector3(0,1.42,-.48),Vector3(.12,.18,.08),light,2.8)
	if kind == 0:
		gem.visible = false
	for s: float in [-1.,1.]:
		var hand := art.node(shell,Vector3(s*.58,1.18,-.22))
		hands.append(hand)
		# Hovering drones/boss display twin emitter pods; articulated BrainStem Mech (kind==0) uses its real skeletal arms (keeps hidden shared mesh for pool tests, 0 draws!)
		art.piece(hand,"ring",Vector3(0.,-.04,0.),Vector3(.22,.14,.22),"2b3440")
		art.piece(hand,"box",Vector3(0.,-.08,-.06),Vector3(.12,.14,.16),"3a5064" if ally else "42323a")
		art.piece(hand,"gem",Vector3(0.,-.14,-.14),Vector3(.10,.26,.12),light,2.4,Vector3(.38,0.,0.))
		art.piece(hand,"ring",Vector3(0.,-.10,-.04),Vector3(.18,.08,.18),light,1.8)
		art.fuse(hand,model+"/hand")
		if kind == 0:
			hand.visible = false
	shadow = art.blob(self,Vector2(1.75,1.55))
	shadow.position.y = .08
	warning = art.piece(self,"ring",Vector3.UP*.144,Vector3(4.9,1.,4.9),light,2.)
	warning.visible = false
	if not _hit_overlay_mat:
		_hit_overlay_mat = StandardMaterial3D.new()
		_hit_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hit_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_hit_overlay_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.72)
		_hit_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not _poise_overlay_mat:
		_poise_overlay_mat = StandardMaterial3D.new()
		_poise_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_poise_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_poise_overlay_mat.albedo_color = Color(1.0, 0.84, 0.28, 0.36)
		_poise_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not _telegraph_overlay_mat:
		_telegraph_overlay_mat = StandardMaterial3D.new()
		_telegraph_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_telegraph_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_telegraph_overlay_mat.albedo_color = Color(1.0, 0.36, 0.12, 0.44)
		_telegraph_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_meshes.clear()
	for n in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if idx != -3 and kind != 2 and mi.visibility_range_end <= 0.0:
				mi.visibility_range_end = 125.0
			if mi != gem: flash_meshes.append(mi)

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func center() -> Vector3:
	if site == -3: return position + Vector3.UP * 1.02 * scale.y
	if kind == 0: return position + Vector3.UP * 0.78 * scale.y
	if kind == 1: return position + Vector3.UP * 1.65 * scale.y
	return position + Vector3.UP * 2.25 * scale.y

func head_pos() -> Vector3:
	if site == -3: return position + Vector3.UP * 1.52 * scale.y
	if kind == 0: return position + Vector3.UP * 1.21 * scale.y
	if kind == 1: return position + Vector3.UP * 1.92 * scale.y
	return position + Vector3.UP * 3.00 * scale.y

func respawn(world: Island):
	position = world.point(home)
	rotation.y = PI if side==1 else 0.
	hp = max_hp
	poise = max_poise
	broken = 0.
	skill = 0.
	shield = 0.
	flash = 0.
	stagger = 0.
	windup = 0.
	strike_anim = 0.
	cooldown = .85
	kick = Vector2.ZERO
	locked = Vector2.ZERO
	alert = false
	sleeping = false
	ragdoll_t = 0.0
	shield_broken = false
	if is_instance_valid(shield_node):
		shield_node.visible = (variant == 1)
	if shell:
		shell.rotation = Vector3.ZERO
	stride = 0.
	gait = 0.
	juke = 0.
	reroute = 0.
	detour = home
	animate_shell(1./Engine.physics_ticks_per_second,0.)
	reset_physics_interpolation()

func hit(power: float, dir: Vector2, poise_dmg := 0.) -> bool:
	sleeping = false
	last_shield_blocked = false
	last_shield_shattered = false
	hit_local = dir.rotated(rotation.y)
	# Shieldbearer Frontal Energy Tower Shield: dir points player->foe, so frontal hit has hit_local.y > +0.15!
	if variant == 1 and not shield_broken and hit_local.y > 0.15:
		if poise_dmg >= 38.0 or power >= 75.0:
			shield_broken = true
			last_shield_shattered = true
			if is_instance_valid(shield_node): shield_node.visible = false
			stagger = maxf(stagger, 1.8)
		else:
			last_shield_blocked = true
			power *= 0.25
	if shield>0.: power *= .48
	if broken>0.: power *= 1.55
	last_hit_actual = power
	hp = maxf(0.,hp-power)
	flash = .145
	kick = dir*(2.1 if kind==2 else 8.)
	var broke_now := false
	if poise_dmg>0. and broken<=0. and hp>0.:
		poise = maxf(0.,poise-poise_dmg)
		if poise<=0.:
			broken = 2.65
			stagger = maxf(stagger,2.65)
			windup = 0.
			broke_now = true
	# Only heavy hits (>=44), poise breaks, or parries interrupt an active enemy attack windup (stops mindless light-hit stunlock!)
	if kind!=2 and power>=44.:
		stagger = maxf(stagger,.26)
		windup = 0.
	elif kind!=2 and power>20. and windup<=0.:
		stagger = maxf(stagger,.18)
	if (kind==1 or variant == 3) and juke<=0. and broken<=0.: juke = .52
	alert = hp>0.
	return broke_now

func special(dt: float, squad: Array, encounter) -> Variant:
	skill = maxf(0.,skill-dt)
	shield = maxf(0.,shield-dt)
	if skill>0. or stagger>0. or hp<=0.: return null
	if role==Role.GUARD and hp<max_hp*.75:
		shield = 1.6
		skill = 8.
		return self
	if role==Role.SCOUT and alert and windup<=0. and juke<=0.:
		juke = .32
		skill = 4.8
		return self
	if role!=Role.MEDIC: return null
	var patient = null
	var ratio := .86
	for mate in squad:
		if mate==self or mate.side!=side or mate.hp<=0. or mate.hp>=mate.max_hp*ratio: continue
		if center().distance_to(mate.center())>MEND_RANGE or not encounter.unobstructed(center(),mate.center()): continue
		ratio = mate.hp/mate.max_hp
		patient = mate
	if patient:
		patient.hp = minf(patient.max_hp,patient.hp+23.)
		skill = 5.6
	else: skill = .28
	return patient

func trigger_ragdoll(impulse: Vector3):
	ragdoll_t = 1.65
	ragdoll_vel = impulse + Vector3.UP * 5.2
	ragdoll_ang = Vector3(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0), randf_range(-9.0, 9.0))
	if warning: warning.visible = false
	if shadow: shadow.visible = false

func tick(dt: float, target: Vector2, world: Island, avoid := Vector2.ZERO, regroup := false, even := false, stealth_mult := 1.0, can_attack := true, has_los := true) -> String:
	clock += dt
	if ragdoll_t > 0.0:
		ragdoll_t = maxf(0.0, ragdoll_t - dt)
		visible = ragdoll_t > 0.02
		var prev_r := position
		var in_sea := position.y < Island.SEA - 0.12
		if in_sea:
			ragdoll_vel.y -= 6.5 * dt
			ragdoll_vel *= exp(-dt * 4.5)
		else:
			ragdoll_vel.y -= 22.0 * dt
		position += ragdoll_vel * dt
		var r_xz := flat()
		var hit_wall := false
		var push_n := Vector2.ZERO
		if world.blocked(r_xz, position.y + 0.45, 0.48):
			hit_wall = true
		var r_sl := r_xz
		if world.has_meta("interiors_ref"):
			var intr = world.get_meta("interiors_ref")
			if intr:
				var sl_i: Vector2 = intr.slide_player(r_sl, position.y, 0.48)
				if sl_i.distance_squared_to(r_sl) > 0.0001:
					push_n = (sl_i - r_sl).normalized(); r_sl = sl_i; hit_wall = true
		if world.has_meta("metropolis_ref"):
			var met = world.get_meta("metropolis_ref")
			if met:
				var sl_m: Vector2 = met.slide_body(r_sl, position.y, 0.48)
				if sl_m.distance_squared_to(r_sl) > 0.0001:
					push_n = (sl_m - r_sl).normalized(); r_sl = sl_m; hit_wall = true
		if world.has_meta("shrines_ref"):
			var shr = world.get_meta("shrines_ref")
			if shr:
				var sl_s: Vector2 = shr.slide_body(r_sl, position.y, 0.48)
				if sl_s.distance_squared_to(r_sl) > 0.0001:
					push_n = (sl_s - r_sl).normalized(); r_sl = sl_s; hit_wall = true
		if world.story and world.story.visible:
			var pr_r: Dictionary = world.story.resolve_prop_collision(r_sl, position.y, 0.48)
			if bool(pr_r.hit):
				push_n = (Vector2(pr_r.pos) - r_sl).normalized(); r_sl = Vector2(pr_r.pos); hit_wall = true
		if hit_wall:
			if push_n.length_squared() > 0.1:
				position.x = r_sl.x; position.z = r_sl.y
				var hv := Vector2(ragdoll_vel.x, ragdoll_vel.z)
				var vn := hv.dot(push_n)
				if vn < 0.0:
					hv -= push_n * (1.35 * vn)
					ragdoll_vel.x = hv.x; ragdoll_vel.z = hv.y
			else:
				position.x = prev_r.x; position.z = prev_r.z
				ragdoll_vel.x *= -0.35; ragdoll_vel.z *= -0.35
			r_xz = flat()
		var gy_r: float = maxf(world.footing(r_xz, 0.45), world.deck_height(r_xz, prev_r.y + 0.8))
		if world.has_meta("interiors_ref"):
			var intr_f = world.get_meta("interiors_ref")
			if intr_f: gy_r = maxf(gy_r, float(intr_f.floor_height(r_xz, prev_r.y + 0.8)))
		if world.has_meta("shrines_ref"):
			var shr_f = world.get_meta("shrines_ref")
			if shr_f: gy_r = maxf(gy_r, float(shr_f.floor_height(r_xz, prev_r.y + 0.8)))
		if world.has_meta("metropolis_ref"):
			var met_f = world.get_meta("metropolis_ref")
			if met_f: gy_r = maxf(gy_r, float(met_f.deck_height(r_xz, prev_r.y + 0.8)))
		if world.story and world.story.visible:
			gy_r = maxf(gy_r, float(world.story.pier_floor_height(r_xz, prev_r.y + 0.8)))
		var rag_rad := 0.62 * scale.y
		if position.y <= gy_r + rag_rad:
			position.y = gy_r + rag_rad
			if absf(ragdoll_vel.y) < 1.2:
				ragdoll_vel.y = 0.0
				ragdoll_ang *= 0.45
			else:
				ragdoll_vel.y = absf(ragdoll_vel.y) * 0.30
			ragdoll_vel.x *= 0.65; ragdoll_vel.z *= 0.65
			ragdoll_ang *= 0.68
		if shell:
			shell.rotation += ragdoll_ang * dt
		if ragdoll_t <= 0.02:
			queue_free()
		return ""
	var p := flat()
	var dist := p.distance_to(target)
	visible = hp>0. and dist<190.
	if not visible: return ""
	var action := ""
	var dir := p.direction_to(target)
	var step := Vector2.ZERO
	var arena := world.arena
	var boss_ph: int = int(get_meta("boss_phase")) if (kind == 2 and has_meta("boss_phase")) else 1
	var tempo: float = (arena.TEMPOS[arena.difficulty] if arena.visible and (not ally or even) else 1.) * (1.0 + float(maxi(0, boss_ph - 1)) * 0.18)
	cooldown = maxf(0.,cooldown-dt*tempo)
	stagger = maxf(0.,stagger-dt)
	if broken>0.:
		broken = maxf(0.,broken-dt)
		if broken<=0.: poise = max_poise
	elif poise<max_poise and alert and flash<=0.:
		poise = minf(max_poise,poise+dt*5.5)
	flash = maxf(0.,flash-dt)
	juke = maxf(0.,juke-dt)
	reroute -= dt
	# BotW Nighttime Campfire Sleep Schedule (20:30..05:15): unalerted open-world camp guards doze off (never sleeping in torrential rain!)
	var night_hour: bool = world.hour >= 20.5 or world.hour < 5.2
	var raining_s: bool = world.is_raining() if world.has_method("is_raining") else (world.weather == Island.Weather.STORM and world.map_id == Island.MapId.PACIFIC)
	sleeping = (not arena.visible) and (not ally) and site >= 0 and kind < 2 and (not alert) and night_hour and (not raining_s)
	var sleep_mult := 0.28 if sleeping else 1.0
	var detect_r := (14. if site==-2 else 27.+kind*5.) * clampf(stealth_mult, 0.25, 1.0) * sleep_mult
	var is_br_rival := has_meta("royale_name")
	var br_fleeing := false
	if is_br_rival:
		var br_rad: float = float(get_meta("br_zone_radius")) if has_meta("br_zone_radius") else 9999.0
		var br_ctr: Vector2 = Vector2(get_meta("br_zone_center")) if has_meta("br_zone_center") else home
		br_fleeing = p.distance_to(br_ctr) > br_rad * 0.94
	if dist<detect_r and (has_los or dist < 5.5) and (not br_fleeing or dist < 10.0):
		alert = hp>0.
		if alert: sleeping = false
	var leash_r := 95.0 if kind == 2 else 54.0
	if site != -3 and (dist>leash_r or target.distance_to(home)>(115.0 if kind == 2 else 70.)): alert = false
	elif br_fleeing and alert and dist > 14.0:
		alert = false
	var approach := target
	if arena.visible:
		alert = true
		sleeping = false
		approach = arena.approach(target)
		if reroute<=0. or p.distance_to(detour)<.25:
			detour = arena.route(p,approach)
			reroute = .23
	if not alert:
		if sleeping:
			step = Vector2.ZERO
			windup = 0.
		elif br_fleeing:
			# Sprint directly inward to safe zone instead of patrolling at 3 m/s!
			var to_safe_b := home - p
			step = to_safe_b.normalized() * minf(6.2, to_safe_b.length()) if to_safe_b.length_squared() > 0.25 else Vector2.ZERO
			dir = step.normalized() if step.length_squared() > 0.01 else dir
			windup = 0.
		else:
			var patrol := home+Vector2.from_angle(clock*.56)*2.7
			step = p.direction_to(patrol)*minf(3.,p.distance_to(patrol))
			dir = step.normalized()
			windup = 0.
	elif stagger<=0.:
		if regroup:
			windup = 0.
			dir = p.direction_to(detour)
			if p.distance_to(approach)>.42: step = dir*6.3
		elif windup>0.:
			windup = maxf(0.,windup-dt*tempo)
			if windup<=0.:
				if kind==2:
					var cyc := int(get_meta("boss_cycle")) if has_meta("boss_cycle") else 0
					set_meta("boss_cycle", cyc + 1)
					if boss_ph >= 3 and cyc % 3 == 2: action = "boss_bolt_rain"
					elif boss_ph >= 2 and cyc % 3 == 1: action = "boss_leap"
					elif cyc % 2 == 1: action = "boss_fan"
					else: action = "nova"
				elif variant == 2 and dist > 4.8: action = "bomb"
				elif kind==1 or (is_br_rival and dist >= 3.2): action = "bolt"
				else: action = "bash"
				strike_anim = 1.0
				cooldown = ([1.62, 2.25, 1.85][kind]) if is_br_rival else ([1.26,2.34,1.85][kind])
		elif arena.visible and not arena.line_clear(p,approach):
			dir = p.direction_to(detour)
			step = dir*4.8
		elif juke>0. and (arena.visible or kind == 1 or variant == 3):
			var jh := int(absf(home.x * 13.0 + home.y * 7.0))
			step = dir.orthogonal()*signf(sin(clock*1.4 + float(jh % 7)))*(7.8 if variant == 3 else 5.5) + (dir * 2.4 if variant == 3 else Vector2.ZERO)
		elif variant == 2 and dist < 7.5 and windup <= 0.:
			# Bomber kites back to maintain mortar standoff distance instead of walking into melee!
			step = -dir * 4.4 + dir.orthogonal() * sin(clock * 1.6) * 2.2
		elif can_attack and (dist<(2.85 if variant == 3 else 2.38) or (has_los and ((kind>0 and dist<(36. if kind == 2 else 25.)) or (is_br_rival and dist >= 3.2 and dist < 28.0) or (variant == 2 and dist >= 6.8 and dist < 21.0)))) and cooldown<=0.:
			windup_max = .78 if (kind!=0 or variant == 2) else (.38 if variant == 3 else .49)
			windup = windup_max
			locked = target
			if variant == 3 and dist > 2.2:
				kick += dir * 6.5
		elif not can_attack and kind == 0 and variant != 2 and dist < 6.8:
			# Token director holding guard in tactical flanking orbit!
			var orbit_s := 1.0 if (int(absf(home.x * 13.0 + home.y * 7.0)) % 2 == 0) else -1.0
			step = dir.orthogonal() * orbit_s * (4.4 if variant == 3 else 3.1) + (dir * (dist - 5.4) * 1.2)
		elif variant == 2 and dist <= 16.5:
			var bh := int(absf(home.x * 13.0 + home.y * 7.0))
			step = dir.orthogonal() * sin(clock * 1.3 + float(bh % 5)) * 3.0
		elif dist>(11. if (kind>0 or variant == 2 or is_br_rival) else 1.74): step = dir*(5.35 if variant == 3 else (3.71+kind*.53))
		elif kind==1 or is_br_rival: step = dir.orthogonal()*sin(clock)*2.85
	var next := world.slide(p,(step*lerpf(1.,tempo,.5)+kick+avoid)*dt,position.y+.35,.48)
	var int_ref = world.get_meta("interiors_ref") if world.has_meta("interiors_ref") else null
	var shr_ref = world.get_meta("shrines_ref") if world.has_meta("shrines_ref") else null
	var met_ref = world.get_meta("metropolis_ref") if world.has_meta("metropolis_ref") else null
	var eco_ref = world.get_meta("ecology_ref") if world.has_meta("ecology_ref") else null
	if not arena.visible:
		if world.tree_blocked(next, position.y + 0.35, 0.48): next = p
		if not is_br_rival:
			if int_ref:
				next = int_ref.slide_player(next, position.y + 0.35, 0.48)
				if not ally and int_ref.has_method("in_zone_kind") and (int_ref.in_zone_kind(Vector3(next.x, position.y + 0.5, next.y), "cafe") or int_ref.in_zone_kind(Vector3(next.x, position.y + 0.5, next.y), "garage") or int_ref.in_zone_kind(Vector3(next.x, position.y + 0.5, next.y), "safehouse")):
					next = p
			if world.story:
				var sc_p: Dictionary = world.story.resolve_prop_collision(next, position.y + 0.35, 0.48)
				if bool(sc_p.hit): next = Vector2(sc_p.pos)
			if eco_ref: next = Vector2(eco_ref.camp_deck_slide(next, position.y + 0.35, 0.48).pos)
			if shr_ref: next = shr_ref.slide_body(next, position.y + 0.35, 0.48)
			if met_ref: next = met_ref.slide_body(next, position.y + 0.35, 0.48)
	var ny_s: float = maxf(world.footing(next, 0.48), world.deck_height(next, position.y + 0.55))
	if not arena.visible and not is_br_rival:
		if int_ref: ny_s = maxf(ny_s, int_ref.floor_height(next, position.y + 0.55))
		if shr_ref: ny_s = maxf(ny_s, shr_ref.floor_height(next, position.y + 0.55))
		if met_ref: ny_s = maxf(ny_s, met_ref.deck_height(next, position.y + 0.55))
		if eco_ref: ny_s = maxf(ny_s, eco_ref.camp_deck_height(next, position.y + 0.55))
		if world.story and world.story.visible: ny_s = maxf(ny_s, world.story.pier_floor_height(next, position.y + 0.55))
	# Prevent climbing shear cliffs (>1.1m step on steep slope) and drop smoothly under gravity off ledges!
	# BR Humanoid Rivals ALWAYS obey ground cliff blocking & gravity even when kind == 1!
	var is_ground_body := (kind != 1) or is_br_rival
	if is_ground_body and ny_s > position.y + 1.15 and world.slope(next).y < 0.58:
		next = p
		ny_s = position.y
	if bool(get_meta("leaping", false)):
		animate_shell(dt, 0.0)
		return ""
	if ny_s > Island.SEA - 0.5:
		var out_y := ny_s if ((not is_ground_body) or ny_s >= position.y - 0.45) else maxf(ny_s, position.y - 16.0 * dt)
		position = Vector3(next.x, out_y, next.y)
	kick = kick.move_toward(Vector2.ZERO,dt*29.)
	if dir.length_squared()>.01: rotation.y = lerp_angle(rotation.y,atan2(-dir.x,-dir.y),1.-exp(-dt*8.))
	var fwd2 := Vector2(-sin(rotation.y), -cos(rotation.y))
	var moved_signed := (flat() - p).dot(fwd2)
	animate_shell(dt, moved_signed)
	return action

func animate_shell(dt: float, moved: float):
	if not shell: return
	if is_instance_valid(halo): halo.visible = shield>0.
	gait += moved*3.9
	stride = lerpf(stride,clampf(absf(moved)/(maxf(dt, 0.001)*3.7),0.,1.),1.-exp(-dt*13.))
	strike_anim = maxf(0., strike_anim - dt * 2.8)
	var slam := sin(clampf(strike_anim, 0.0, 1.0) * PI)
	var w_prog := (1.0 - clampf(windup / maxf(windup_max, 0.1), 0.0, 1.0)) if windup > 0.0 else 0.0
	var coil := sin(w_prog * PI) if windup > 0.0 else 0.0
	var hit_recoil := clampf(flash / 0.145, 0.0, 1.0)
	var stag_w := clampf(stagger * 1.4, 0.0, 1.0)
	if kind == 0:
		# Procedural gait-synced locomotion & grounded combat stance: contralateral arm-leg swing, swing-phase knee flexion, RIGHT arm strike!
		if is_instance_valid(mech_skel) and not mech_bones.is_empty() and (alert or stride > 0.05 or windup > 0.0 or strike_anim > 0.01):
			var leg_sw := sin(gait) * 0.34 * stride
			var knee_a := maxf(0.0, cos(gait)) * 0.38 * stride
			var knee_b := maxf(0.0, -cos(gait)) * 0.38 * stride
			var arm_sw := -sin(gait) * 0.22 * stride
			var set_mb := func(bk: String, pitch_m: float, yaw_m := 0.0):
				if mech_bones.has(bk):
					var d: Dictionary = mech_bones[bk]
					var gb: Basis = d.gbasis
					var q_rot := Quaternion.IDENTITY
					if absf(pitch_m) > 0.0005:
						var ax_x := (gb.transposed() * Vector3.RIGHT).normalized()
						q_rot = q_rot * Quaternion(ax_x, -pitch_m)
					if absf(yaw_m) > 0.0005:
						var ax_y := (gb.transposed() * Vector3.UP).normalized()
						q_rot = q_rot * Quaternion(ax_y, yaw_m)
					mech_skel.set_bone_pose_rotation(int(d.idx), Quaternion(d.base) * q_rot)
			# Node_4/5 = Left leg, Node_8/9 = Right leg, Node_13 = Left (shield) arm, Node_18 = Right (strike) arm!
			set_mb.call("Node_4", leg_sw)
			set_mb.call("Node_5", -knee_a)
			set_mb.call("Node_8", -leg_sw)
			set_mb.call("Node_9", -knee_b)
			var l_shield_arm := (-0.28 + coil * 0.10 - slam * 0.14) if (variant == 1 and not shield_broken) else (arm_sw * 0.6)
			var r_strike_arm := -arm_sw - coil * 0.62 + slam * 0.95
			set_mb.call("Node_13", l_shield_arm)
			set_mb.call("Node_18", r_strike_arm)
			set_mb.call("Node_20", -0.28 if sleeping else (sin(clock * 2.1) * 0.04), sin(clock * 1.4) * (0.12 if not alert else 0.04))
		shell.position.x = sin(clock * 95.0) * 0.042 * hit_recoil
		shell.position.y = (absf(sin(gait)) * 0.035 * stride - 0.08 * coil - 0.10 * stag_w + 0.03 * slam) - (0.16 if sleeping else 0.0)
		shell.position.z = 0.08 * coil - 0.26 * slam + 0.08 * hit_recoil
		shell.rotation.x = (-0.05 * stride + 0.16 * coil - 0.26 * slam + 0.20 * stag_w + hit_local.y * hit_recoil * 0.38) - (0.20 if sleeping else 0.0)
		shell.rotation.z = -hit_local.x * hit_recoil * 0.40 + (sin(clock * 14.0) * 0.04 * stag_w)
		# Pin AegisShield flush onto live Left Hand/Forearm bone (Node_15) so ZERO 25cm floating gap!
		if shield_node and is_instance_valid(shield_node) and shield_node.visible:
			var brace := 1.0 if (alert and windup <= 0.0 and stag_w < 0.2) else 0.0
			if is_instance_valid(mech_skel) and mech_shield_bone >= 0:
				var hand_l_shell: Vector3 = (mech_skel_xf * mech_skel.get_bone_global_pose(mech_shield_bone)).origin
				shield_node.position = hand_l_shell + Vector3(-0.04 + 0.04 * brace, 0.02, -0.09 - 0.05 * brace)
			else:
				shield_node.position = Vector3(-0.34 + 0.05 * brace, 0.70 - 0.03 * coil, -0.14 - 0.06 * brace)
			shield_node.rotation = Vector3(-0.05 * brace + 0.12 * stag_w, 0.16 - 0.12 * brace + 0.18 * coil - 0.16 * slam, -0.10 * stag_w)
		if mortar_pack and is_instance_valid(mortar_pack):
			var recoil_k := slam * 0.20
			mortar_pack.position = Vector3(0.0, 1.18 - recoil_k * 0.28 + 0.02 * sin(clock * 4.5) * coil, 0.30 + recoil_k * 0.18)
			mortar_pack.rotation = Vector3(-0.14 * coil + 0.24 * slam, 0.0, 0.0)
	else:
		# Hovering Scout / Boss Core: smooth anti-gravity bob, coil-back telegraph, forward surge on fire!
		shell.position.x = sin(clock * 95.0) * 0.035 * hit_recoil
		shell.position.y = 0.04 * sin(clock * 3.2) + (0.27 if kind == 1 else 0.05) + coil * 0.10 - 0.16 * stag_w
		shell.position.z = 0.14 * coil - 0.24 * slam
		shell.rotation.x = -0.10 * stride + 0.26 * coil - 0.34 * slam - 0.28 * stag_w + hit_local.y * hit_recoil * 0.38
		shell.rotation.z = -hit_local.x * hit_recoil * 0.42 + sin(clock * 1.5) * 0.07
	for i in legs.size(): legs[i].rotation.x = stride*.71*sin(gait+i*PI)
	if rotor: rotor.rotation.z += dt*(1.4+windup*7.5+slam*8.0)
	var target_ov: Material = null
	if flash > 0.045: target_ov = _hit_overlay_mat
	elif broken > 0.: target_ov = _poise_overlay_mat
	elif not ally and windup > 0. and windup <= 0.36 and int(clock * 20.0) % 2 == 0: target_ov = _telegraph_overlay_mat
	for mi in flash_meshes:
		if is_instance_valid(mi) and mi.material_overlay != target_ov:
			mi.material_overlay = target_ov
	if is_instance_valid(gem) and gem.visible:
		gem.scale = Vector3(.19,.304,.124)*(1.+w_prog*1.35+flash*5.5)
	if kind != 0:
		for i in hands.size():
			if is_instance_valid(hands[i]):
				hands[i].position.z = -.17+.19*sin(clock*3.+i*PI)-coil*.38-slam*.28
				hands[i].rotation.x = .39+coil*2.2-slam*1.2+.25*sin(clock*4.+i*PI)
	warning.visible = windup > 0.0 and not has_meta("royale_name")
	if warning.visible:
		# Contracting logical attack telegraph ring: tightens inward as strike approaches, lifts & pulses crisp inside Counter-Parry window (windup <= 0.36)!
		var in_parry_win := not ally and windup <= 0.36
		var pulse_wave := 0.12 * sin(clock * 42.0) if in_parry_win else 0.04 * sin(clock * 18.0)
		var ring_sc := lerpf(1.42, 0.78, w_prog) * (1.0 + pulse_wave)
		warning.position.y = 0.144 + (0.14 * w_prog if in_parry_win else 0.0)
		warning.scale = Vector3(4.9 * ring_sc, 1.0 + w_prog * (2.2 if in_parry_win else 1.2), 4.9 * ring_sc)
		warning.rotation.y += dt * (2.8 + w_prog * (9.5 if in_parry_win else 6.0))
