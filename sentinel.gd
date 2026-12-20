extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
const MECH_GLB = preload("res://assets/enemies/mech_guard.glb")
const DRONE_GLB = preload("res://assets/enemies/drone_scout.glb")
const BOSS_GLB = preload("res://assets/enemies/boss_core.glb")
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
var gait := 0.
var stride := 0.
var detour := Vector2.ZERO
var reroute := 0.
var juke := 0.

func build(shared: Art, idx: int, type: int, spawn: Vector2, ground: Vector3, friendly := false, medic := false):
	ally = friendly
	side = 0 if friendly else 1
	role = Role.MEDIC if medic else [Role.GUARD,Role.SCOUT,Role.TITAN][type]
	art = shared
	site = idx
	kind = type
	home = spawn
	position = ground
	max_hp = [96.,74.,540.][kind]
	hp = max_hp
	max_poise = [84.,62.,220.][kind]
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
		for n in inst.find_children("*","MeshInstance3D",true,false):
			var mi := n as MeshInstance3D
			if not mi or not mi.mesh: continue
			if not _enemy_mesh_cache.has(mkey):
				var cached_m: Mesh = mi.mesh.duplicate()
				var mat_glow := StandardMaterial3D.new()
				mat_glow.albedo_color = Color("5ef5ff") if ally else Color("ff5c38")
				mat_glow.emission_enabled = true
				mat_glow.emission = mat_glow.albedo_color
				mat_glow.emission_energy_multiplier = 2.6
				var mat_dark := StandardMaterial3D.new()
				mat_dark.albedo_color = Color("2c4c68") if ally else Color("282e38")
				mat_dark.metallic = 0.72; mat_dark.roughness = 0.34
				var mat_mid := StandardMaterial3D.new()
				mat_mid.albedo_color = (Color("2c4c68") if ally else Color("282e38")).lerp(Color("48525e"), 0.52)
				mat_mid.metallic = 0.72; mat_mid.roughness = 0.34
				for s in cached_m.get_surface_count():
					var m := cached_m.surface_get_material(s)
					if m is StandardMaterial3D:
						var lum := (m as StandardMaterial3D).albedo_color.get_luminance()
						cached_m.surface_set_material(s, mat_glow if lum > 0.72 else (mat_mid if lum > 0.35 else mat_dark))
				_enemy_mesh_cache[mkey] = cached_m
			mi.mesh = _enemy_mesh_cache[mkey]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if idx != -3: mi.visibility_range_end = 220.0
		shell.add_child(inst)
		var aps := inst.find_children("*","AnimationPlayer",true,false)
		if not aps.is_empty():
			mech_anim = aps[0] as AnimationPlayer
			var anims := mech_anim.get_animation_list()
			if not anims.is_empty():
				var anim := mech_anim.get_animation(anims[0])
				if anim: anim.loop_mode = Animation.LOOP_LINEAR
				mech_anim.play(anims[0])
				mech_anim.seek(fposmod(clock * 0.7, anim.length if anim else 1.0), true)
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
								sm.metallic = maxf(sm.metallic, 0.65)
								sm.roughness = clampf(sm.roughness, 0.22, 0.55)
							found_mesh.surface_set_material(s, sm)
					break
			inst.free()
			_enemy_mesh_cache[cache_key] = found_mesh
		var body_mi := MeshInstance3D.new()
		body_mi.name = "ProMechMesh"
		body_mi.mesh = _enemy_mesh_cache[cache_key]
		shell.add_child(body_mi)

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
	for s: float in [-1.,1.]:
		var hand := art.node(shell,Vector3(s*.58,1.18,-.22))
		hands.append(hand)
		# Sleek tactical wrist cuff + armored guard + twin energy emitter nodes (fuses BOTH body & glow per team/role!)
		art.piece(hand,"ring",Vector3(0.,-.04,0.),Vector3(.22,.14,.22),"2b3440")
		art.piece(hand,"box",Vector3(0.,-.08,-.06),Vector3(.12,.14,.16),"3a5064" if ally else "42323a")
		art.piece(hand,"gem",Vector3(0.,-.14,-.14),Vector3(.10,.26,.12),light,2.4,Vector3(.38,0.,0.))
		art.piece(hand,"ring",Vector3(0.,-.10,-.04),Vector3(.18,.08,.18),light,1.8)
		art.fuse(hand,model+"/hand")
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
		_telegraph_overlay_mat.albedo_color = Color(1.0, 0.34, 0.14, 0.42)
		_telegraph_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_meshes.clear()
	for n in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if idx != -3 and kind != 2 and mi.visibility_range_end <= 0.0:
				mi.visibility_range_end = 220.0
			if mi != gem: flash_meshes.append(mi)

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func center() -> Vector3:
	return position+Vector3.UP*1.24*scale.y

func head_pos() -> Vector3:
	return position+Vector3.UP*1.68*scale.y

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
	cooldown = .85
	kick = Vector2.ZERO
	locked = Vector2.ZERO
	alert = false
	stride = 0.
	gait = 0.
	juke = 0.
	reroute = 0.
	detour = home
	animate_shell(1./Engine.physics_ticks_per_second,0.)
	reset_physics_interpolation()

func hit(power: float, dir: Vector2, poise_dmg := 0.) -> bool:
	if shield>0.: power *= .48
	if broken>0.: power *= 1.55
	hp = maxf(0.,hp-power)
	flash = .145
	kick = dir*(2.1 if kind==2 else 8.)
	hit_local = dir.rotated(rotation.y)
	var broke_now := false
	if poise_dmg>0. and broken<=0. and hp>0.:
		poise = maxf(0.,poise-poise_dmg)
		if poise<=0.:
			broken = 2.65
			stagger = maxf(stagger,2.65)
			windup = 0.
			broke_now = true
	if kind!=2 and power>20.:
		stagger = maxf(stagger,.24)
		windup = 0.
	if kind==1 and juke<=0. and broken<=0.: juke = .46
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

func tick(dt: float, target: Vector2, world: Island, avoid := Vector2.ZERO, regroup := false, even := false) -> String:
	clock += dt
	var p := flat()
	var dist := p.distance_to(target)
	visible = hp>0. and dist<190.
	if not visible: return ""
	var action := ""
	var dir := p.direction_to(target)
	var step := Vector2.ZERO
	var arena := world.arena
	var tempo: float = arena.TEMPOS[arena.difficulty] if arena.visible and (not ally or even) else 1.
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
	if dist<(14. if site==-2 else 27.+kind*5.): alert = hp>0.
	if dist>54. or target.distance_to(home)>70.: alert = false
	var approach := target
	if arena.visible:
		alert = true
		approach = arena.approach(target)
		if reroute<=0. or p.distance_to(detour)<.25:
			detour = arena.route(p,approach)
			reroute = .23
	if not alert:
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
				if kind==2: action = "nova"
				elif kind==1: action = "bolt"
				else: action = "bash"
				cooldown = [1.26,2.34,1.85][kind]
		elif arena.visible and not arena.line_clear(p,approach):
			dir = p.direction_to(detour)
			step = dir*4.8
		elif arena.visible and juke>0.:
			step = dir.orthogonal()*signf(sin(clock*.64))*5.5
		elif (dist<2.38 or (kind>0 and dist<25.)) and cooldown<=0.:
			windup_max = .78 if kind!=0 else .49
			windup = windup_max
			locked = target
		elif dist>(11. if kind>0 else 1.74): step = dir*(3.71+kind*.53)
		elif kind==1: step = dir.orthogonal()*sin(clock)*2.55
	var next := world.slide(p,(step*lerpf(1.,tempo,.5)+kick+avoid)*dt,position.y+.35,.48)
	if world.height(next)>Island.SEA-.5: position = Vector3(next.x,world.footing(next,.48),next.y)
	kick = kick.move_toward(Vector2.ZERO,dt*29.)
	if dir.length_squared()>.01: rotation.y = lerp_angle(rotation.y,atan2(-dir.x,-dir.y),1.-exp(-dt*8.))
	var moved := flat().distance_to(p)
	animate_shell(dt,moved)
	return action

func animate_shell(dt: float, moved: float):
	if not shell: return
	if halo: halo.visible = shield>0.
	gait += moved*3.9
	stride = lerpf(stride,clampf(moved/(dt*3.7),0.,1.),1.-exp(-dt*13.))
	if kind == 0:
		# Drive real BrainStem articulated skeletal walk speed from actual patrol velocity!
		if mech_anim: mech_anim.speed_scale = lerpf(0.28, 1.45, stride)
		shell.rotation.x = -.08*stride - windup*.18
	else:
		# Smooth anti-gravity drone hover bob & pitch toward target
		shell.position.y = sin(clock*2.4)*.14
		shell.rotation.x = -.12*stride - windup*.18
		shell.rotation.z = sin(clock*1.5)*.08
	for i in legs.size(): legs[i].rotation.x = stride*.71*sin(gait+i*PI)
	if rotor: rotor.rotation.z += dt*(1.4+windup*7.5)
	var w_prog := (1.0 - clampf(windup / maxf(windup_max, 0.1), 0.0, 1.0)) if windup > 0.0 else 0.0
	var coil := sin(w_prog * PI) if windup > 0.0 else 0.0
	var hit_recoil := clampf(flash / 0.145, 0.0, 1.0)
	shell.position.y = .04*sin(clock*3.56)+(.27 if kind==1 else .05)+stride*.046*absf(sin(gait)) + coil * 0.10
	# Physically causal pitch & roll: coil back during windup, recoil away from exact strike direction when hit!
	shell.rotation.x = -.10*stride - .28*coil - .34*stagger + hit_local.y * hit_recoil * 0.38
	shell.rotation.z = -hit_local.x * hit_recoil * 0.42 + sin(clock*1.5) * (0.07 if kind != 0 else 0.0)
	var target_ov: Material = null
	if flash > 0.045: target_ov = _hit_overlay_mat
	elif broken > 0.: target_ov = _poise_overlay_mat
	elif not ally and windup > 0. and windup <= 0.36: target_ov = _telegraph_overlay_mat
	for mi in flash_meshes:
		if is_instance_valid(mi) and mi.material_overlay != target_ov:
			mi.material_overlay = target_ov
	gem.scale = Vector3(.19,.304,.124)*(1.+w_prog*1.35+flash*5.5)
	for i in 2:
		hands[i].position.z = -.17+.19*sin(clock*3.+i*PI)-coil*.38
		hands[i].rotation.x = .39+coil*2.2+.25*sin(clock*4.+i*PI)
	warning.visible = windup>0.
	if warning.visible:
		# Contracting logical attack telegraph ring: tightens inward as strike approaches, pulses crisp in final dodge window!
		var ring_sc := lerpf(1.36, 0.82, w_prog) * (1.0 + 0.09 * sin(clock * 38.0) * float(windup < 0.18))
		warning.scale = Vector3(4.9 * ring_sc, 1.0 + w_prog * 1.4, 4.9 * ring_sc)
		warning.rotation.y += dt * (2.5 + w_prog * 7.0)
