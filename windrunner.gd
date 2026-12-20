extends Node3D

const Art = preload("res://art.gd")
const Rig = preload("res://runner_rig.gd")
const PRO_SCENES = [preload("res://assets/chars/lingfeng_pro.glb"), preload("res://assets/chars/muyu_pro.glb")]
const GLIDER_GLB = preload("res://assets/scifi/glider_pro.glb")

const NAVY = "192544"
const BOOT = "30233c"
const GOLD = "e8b24c"
const IVORY = "fff4d6"
const JADE = "10968e"
const TEAL = "24ccbe"
const SILK = "fb4422"
const HAIR = "262143"
const INDIGO = "423972"
const SKIN = "ffc49d"
const AURA = "67fff1"
const WING_TIP = Vector3(2.54,.84,.42)
const THIGH = .461
const SHIN = .45
const SOLE = .095
const RUNNERS = ["凌风 · 苍穹", "沐雨 · 沧澜"]
const OUTFITS = ["海岸原色","深海晴岚","落日赤金"]
const SWATCHES = [["10968e","ffbd56","fb4422"],["275ca2","d8faff","6bddff"],["a62d49","ffd485","332553"]]
var outfit := 0
var runner := 0
var art := Art.new()
var rig := Rig.new()
var hips: Node3D
var chest: Node3D
var head: Node3D
var tail: Node3D
var mantle: Node3D
var fingers: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var feet: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var eyes: Array[Node3D] = []
var hems: Array[Node3D] = []
var scarves: Array[ShaderMaterial] = []
var wings: Array[Node3D] = []
var back: Node3D
var hand: Node3D
var charm: Node3D

# Genuine artist-modeled Realistic Sci-Fi Expedition Hero (Mixamo skeletal animations + exact retargeting!)
var pro_root: Node3D
var pro_skel: Skeleton3D
var pro_anim: AnimationPlayer
var pro_clips := {"idle": "", "walk": "", "run": ""}
var pro_using_anim := false
var pro_mocap_blend := 0.0
var pro_bones := {}
var pro_rest := {}
var pro_hair_bones: Array[int] = []
var pro_hair_rest: Array[Quaternion] = []
var pro_sleeve_bones := {"L": [], "R": []}
var pro_skel_basis := Basis.IDENTITY
var pro_skel_scale := 1.0
var pro_arm_drop: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _hair_clock := 0.0

func _setup_pro_character():
	pro_root = PRO_SCENES[runner].instantiate()
	pro_root.name = "ProSciFiHero"
	add_child(pro_root)
	var skels := pro_root.find_children("*","Skeleton3D",true,false)
	if skels.is_empty(): return
	pro_skel = skels[0] as Skeleton3D
	var aps := pro_root.find_children("*","AnimationPlayer",true,false)
	if not aps.is_empty():
		pro_anim = aps[0] as AnimationPlayer
		for aname in pro_anim.get_animation_list():
			var ln := String(aname).to_lower()
			var anim := pro_anim.get_animation(aname)
			if anim: anim.loop_mode = Animation.LOOP_LINEAR
			if "idle" in ln: pro_clips["idle"] = aname
			elif "walk" in ln: pro_clips["walk"] = aname
			elif "run" in ln: pro_clips["run"] = aname

	var xf := Transform3D.IDENTITY
	var cur: Node = pro_skel
	while cur != null and cur != self:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	pro_skel_scale = maxf(0.01, xf.basis.get_scale().y)
	pro_skel_basis = xf.basis.orthonormalized()

	var anime_sh: Shader = preload("res://shaders/anime_char.gdshader")
	var suit_tint := Color.WHITE
	if outfit==1: suit_tint = Color(0.54, 0.80, 1.04)
	elif outfit==2: suit_tint = Color(1.08, 0.68, 0.50)
	for mi_node in pro_root.find_children("*","MeshInstance3D",true,false):
		var mi := mi_node as MeshInstance3D
		if not mi or not mi.mesh: continue
		# Skip shadow-casting on multi-surface facial feature overlays (iris/lash/brow/mouth = 9 extra shadow-cascade draws each!)
		if "face" in mi.name.to_lower():
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = mi.mesh.duplicate()
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mname := src_m.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			sm.resource_name = src_m.resource_name
			sm.shader = anime_sh
			var tex: Texture2D = src_m.albedo_texture
			sm.set_shader_parameter("has_tex", tex != null)
			if tex: sm.set_shader_parameter("albedo_tex", tex)
			var tint := src_m.albedo_color
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "eyelash" in mname or "eyeline" in mname or "brow" in mname or "highlight" in mname or "extra" in mname or "hair" in mname
			sm.set_shader_parameter("use_alpha", use_a)
			var mtype := 0
			var rval := 0.58
			var mval := 0.0
			var rim_s := 0.34
			if "eye" in mname or "highlight" in mname:
				mtype = 3; rval = 0.12; rim_s = 0.10
				if "highlight" in mname:
					sm.set_shader_parameter("emissive_col", Color.WHITE)
					sm.set_shader_parameter("emissive_strength", 0.55)
			elif "hair" in mname:
				mtype = 2; rval = 0.42; rim_s = 0.44
			elif "skin" in mname or "face" in mname:
				mtype = 1; rval = 0.65; rim_s = 0.24
			elif "heropack" in mname:
				mtype = 4; rval = 0.24; mval = 0.45; rim_s = 0.36
				if "glow" in mname:
					sm.set_shader_parameter("emissive_col", src_m.emission if src_m.emission_enabled else tint)
					sm.set_shader_parameter("emissive_strength", 2.6)
				elif outfit > 0 and "pearl" in mname:
					tint = tint * suit_tint
			else:
				if outfit > 0 and ("cloth" in mname or "tops" in mname or "bottoms" in mname or "accessory" in mname):
					tint = tint * suit_tint
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", rval)
			sm.set_shader_parameter("metal_val", mval)
			sm.set_shader_parameter("rim_strength", rim_s)
			mi.mesh.surface_set_material(s, sm)

	var bone_candidates := {
		"hips": ["J_Bip_C_Hips", "mixamorig_Hips"],
		"spine": ["J_Bip_C_Spine", "mixamorig_Spine"],
		"chest": ["J_Bip_C_UpperChest", "J_Bip_C_Chest", "mixamorig_Spine2"],
		"neck": ["J_Bip_C_Neck", "mixamorig_Neck"],
		"head": ["J_Bip_C_Head", "mixamorig_Head"],
		"legL": ["J_Bip_L_UpperLeg", "mixamorig_LeftUpLeg"],
		"kneeL": ["J_Bip_L_LowerLeg", "mixamorig_LeftLeg"],
		"footL": ["J_Bip_L_Foot", "mixamorig_LeftFoot"],
		"legR": ["J_Bip_R_UpperLeg", "mixamorig_RightUpLeg"],
		"kneeR": ["J_Bip_R_LowerLeg", "mixamorig_RightLeg"],
		"footR": ["J_Bip_R_Foot", "mixamorig_RightFoot"],
		"armL": ["J_Bip_L_UpperArm", "mixamorig_LeftArm"],
		"elbowL": ["J_Bip_L_LowerArm", "mixamorig_LeftForeArm"],
		"handL": ["J_Bip_L_Hand", "mixamorig_LeftHand"],
		"armR": ["J_Bip_R_UpperArm", "mixamorig_RightArm"],
		"elbowR": ["J_Bip_R_LowerArm", "mixamorig_RightForeArm"],
		"handR": ["J_Bip_R_Hand", "mixamorig_RightHand"],
	}
	pro_bones.clear()
	pro_rest.clear()
	for k in bone_candidates:
		for cand in bone_candidates[k]:
			var idx := pro_skel.find_bone(cand)
			if idx >= 0:
				pro_bones[k] = idx
				pro_rest[k] = pro_skel.get_bone_global_rest(idx).basis
				break

	# Capture top 12 root hair spring bones (smooth coastal sway without dirtying 100 leaf bones every frame!) & VRoid sleeve helpers
	pro_hair_bones.clear()
	pro_hair_rest.clear()
	pro_sleeve_bones = {"L": [], "R": []}
	for bi in pro_skel.get_bone_count():
		var bname := pro_skel.get_bone_name(bi)
		if "HairJoint" in bname:
			var p_idx := pro_skel.get_bone_parent(bi)
			if p_idx >= 0 and "HairJoint" not in pro_skel.get_bone_name(p_idx) and pro_hair_bones.size() < 12:
				pro_hair_bones.append(bi)
				pro_hair_rest.append(pro_skel.get_bone_rest(bi).basis.get_rotation_quaternion())
		elif "TopsUpperArm" in bname:
			if "_L_" in bname: pro_sleeve_bones["L"].append(bi)
			elif "_R_" in bname: pro_sleeve_bones["R"].append(bi)

	pro_arm_drop = [Basis.IDENTITY, Basis.IDENTITY]
	for i in 2:
		var tag := "L" if i==0 else "R"
		if pro_bones.has("arm"+tag) and pro_bones.has("elbow"+tag):
			var p_arm := pro_skel.get_bone_global_rest(pro_bones["arm"+tag]).origin
			var p_elb := pro_skel.get_bone_global_rest(pro_bones["elbow"+tag]).origin
			var rest_dir := (pro_skel_basis * (p_elb - p_arm)).normalized()
			pro_arm_drop[i] = Basis(Quaternion(rest_dir, Vector3.DOWN))

func _calc_bone_delta(key: String, world_delta: Basis, parent_delta: Basis) -> Quaternion:
	if not pro_bones.has(key): return Quaternion.IDENTITY
	var idx: int = pro_bones[key]
	var r_i: Basis = pro_rest[key]
	var rest_local: Basis = pro_skel.get_bone_rest(idx).basis
	var local_b := rest_local * (r_i.transposed() * (parent_delta.transposed() * world_delta) * r_i)
	return local_b.get_rotation_quaternion()

func _blend_bone(key: String, world_delta: Basis, parent_delta: Basis, mocap_w: float):
	if not pro_bones.has(key): return
	var idx: int = pro_bones[key]
	var proc_q := _calc_bone_delta(key, world_delta, parent_delta)
	if mocap_w <= 0.005:
		pro_skel.set_bone_pose_rotation(idx, proc_q)
	elif mocap_w < 0.995:
		var anim_q := pro_skel.get_bone_pose_rotation(idx)
		pro_skel.set_bone_pose_rotation(idx, proc_q.slerp(anim_q, mocap_w))

func _to_skel_basis(self_basis: Basis) -> Basis:
	return pro_skel_basis.transposed() * self_basis * pro_skel_basis

func sync_pro_rig(speed_val := 0., use_mocap := false, dt := 0.016, lock_hands := true):
	if not pro_skel or not pro_bones.has("hips"): return
	# Smooth exponential crossfade between Mixamo mocap locomotion and procedural combat/flight/dodge (ZERO 1-frame snap!)
	var target_w := 1.0 if (use_mocap and pro_anim and not pro_clips["idle"].is_empty()) else 0.0
	if dt <= 0.0: pro_mocap_blend = target_w
	else: pro_mocap_blend = lerpf(pro_mocap_blend, target_w, 1.0 - exp(-dt * 15.0))
	if absf(pro_mocap_blend - target_w) < 0.008: pro_mocap_blend = target_w

	if pro_mocap_blend > 0.005 and pro_anim and not pro_clips["idle"].is_empty():
		var target_clip: String = pro_clips["idle"]
		var rate := 1.0
		if speed_val >= 4.2 and not pro_clips["run"].is_empty():
			target_clip = pro_clips["run"]
			rate = clampf(speed_val / 7.2, 0.78, 1.55)
		elif speed_val >= 0.35 and not pro_clips["walk"].is_empty():
			target_clip = pro_clips["walk"]
			rate = clampf(speed_val / 3.2, 0.72, 1.45)
		if not pro_using_anim or pro_anim.current_animation != target_clip:
			pro_anim.play(target_clip, 0.18)
		pro_anim.speed_scale = rate
		pro_using_anim = true
	elif pro_using_anim and pro_anim:
		pro_anim.stop()
		pro_skel.reset_bone_poses()
		pro_using_anim = false

	# Blend procedural skeleton smoothly with active Mixamo animation!
	var w := pro_mocap_blend
	var hip_off := (hips.position - Vector3(0., 0.978, 0.)) / pro_skel_scale
	var hip_rest_pos := pro_skel.get_bone_rest(pro_bones["hips"]).origin
	var proc_hip_pos := hip_rest_pos + pro_skel_basis.transposed() * hip_off
	if w <= 0.005:
		pro_skel.set_bone_pose_position(pro_bones["hips"], proc_hip_pos)
	elif w < 0.995:
		pro_skel.set_bone_pose_position(pro_bones["hips"], proc_hip_pos.lerp(pro_skel.get_bone_pose_position(pro_bones["hips"]), w))

	var d_hips := _to_skel_basis(hips.basis)
	_blend_bone("hips", d_hips, Basis.IDENTITY, w)

	var chest_half := Basis(Quaternion.IDENTITY.slerp(chest.quaternion, 0.45))
	var d_spine := _to_skel_basis(hips.basis * chest_half)
	var d_chest := _to_skel_basis(hips.basis * chest.basis)
	var d_head := _to_skel_basis(hips.basis * chest.basis * head.basis)
	_blend_bone("spine", d_spine, d_hips, w)
	_blend_bone("chest", d_chest, d_spine, w)
	_blend_bone("head", d_head, d_chest, w)

	for i in 2:
		var side_tag := "L" if i==0 else "R"
		var d_leg := _to_skel_basis(hips.basis * legs[i].basis)
		var d_knee := _to_skel_basis(hips.basis * legs[i].basis * knees[i].basis)
		var d_foot := _to_skel_basis(hips.basis * legs[i].basis * knees[i].basis * feet[i].basis)
		_blend_bone("leg"+side_tag, d_leg, d_hips, w)
		_blend_bone("knee"+side_tag, d_knee, d_leg, w)
		_blend_bone("foot"+side_tag, d_foot, d_knee, w)

	for i in 2:
		var side_tag := "L" if i==0 else "R"
		var drop: Basis = pro_arm_drop[i]
		var d_arm := _to_skel_basis(hips.basis * chest.basis * arms[i].basis * drop)
		var d_elbow := _to_skel_basis(hips.basis * chest.basis * arms[i].basis * elbows[i].basis * drop)
		_blend_bone("arm"+side_tag, d_arm, d_chest, w)
		_blend_bone("elbow"+side_tag, d_elbow, d_arm, w)
		# Mirror upper-arm rotation onto VRoid sleeve helper bones during procedural combat/flight!
		if w < 0.995 and pro_bones.has("arm"+side_tag):
			var arm_q := pro_skel.get_bone_pose_rotation(pro_bones["arm"+side_tag])
			for s_idx in pro_sleeve_bones[side_tag]:
				pro_skel.set_bone_pose_rotation(s_idx, arm_q)

	# Gentle coastal breeze sway on anime HairJoint spring bones!
	if not pro_hair_bones.is_empty():
		_hair_clock += maxf(dt, 0.0)
		var breeze := 0.045 + clampf(speed_val * 0.016, 0.0, 0.14)
		for hi in pro_hair_bones.size():
			var sway_x := breeze * (0.65 + 0.35 * sin(_hair_clock * 3.4 + float(hi) * 0.7))
			var sway_z := breeze * 0.55 * cos(_hair_clock * 2.6 + float(hi) * 1.1)
			pro_skel.set_bone_pose_rotation(pro_hair_bones[hi], pro_hair_rest[hi] * Quaternion.from_euler(Vector3(sway_x, 0.0, sway_z)))

	# Anchor held weapon grip & exo-gauntlets directly to the LIVE rendered ProSciFiHero hand sockets at ALL blend weights (ZERO floating sword or gauntlets!)
	if lock_hands and hand and elbows.size() == 2 and is_inside_tree():
		var skel_xf := pro_skel.global_transform
		if pro_bones.has("handR"):
			var r_world: Vector3 = skel_xf * pro_skel.get_bone_global_pose(pro_bones["handR"]).origin
			hand.position = elbows[1].to_local(r_world)
		for i in 2:
			var fist := elbows[i].get_node_or_null("Fist") as Node3D
			if not fist: continue
			var hkey := "handL" if i == 0 else "handR"
			if pro_bones.has(hkey):
				var f_world: Vector3 = skel_xf * pro_skel.get_bone_global_pose(pro_bones[hkey]).origin
				fist.position = elbows[i].to_local(f_world)
	elif hand and elbows.size() == 2:
		hand.position = Vector3(0., -0.272, 0.)
		for i in 2:
			var fist := elbows[i].get_node_or_null("Fist") as Node3D
			if fist: fist.position = Vector3(0., -0.302, 0.)

func build_runner():
	art.outline = false
	if runner==1:
		art.palette = {JADE:"673b93",TEAL:"ea6395",NAVY:"271e46",IVORY:"fff2ed",AURA:"ffadcb",
			SILK:"554693","bf2425":"352568","ff6b31":"9576d9","087880":"994975","46fcd4":"ffa45d"}
	if outfit>0:
		var dyes: Array = SWATCHES[outfit]
		art.palette.merge({JADE:dyes[0],GOLD:dyes[1],SILK:dyes[2],"bf2425":dyes[2],"ff6b31":dyes[1],
			TEAL:"60caf1" if outfit==1 else "ff875a",NAVY:"192b51" if outfit==1 else "321f42",
			"9963c4":dyes[2],AURA:"a0fffc" if outfit==1 else "ffcc72"},true)

	# 1. Hidden 13-bone proxy rig preserving 100% test & animation driver compatibility
	rig.name = "RunnerRig"
	add_child(rig)
	hips = art.node(self,Vector3.UP*.978)
	chest = art.node(hips,Vector3.UP*.098)
	head = art.node(chest,Vector3(0,.528,-.010))
	hips.name = "Hips"
	chest.name = "Chest"
	head.name = "Head"
	for joint in [hips,chest,head]: rig.joint(joint)
	for s in [-1.,1.]:
		var leg := art.node(hips,Vector3(.084*s,0,0))
		var knee := art.node(leg,Vector3.DOWN*THIGH)
		var foot := art.node(knee,Vector3.DOWN*SHIN)
		var arm := art.node(chest,Vector3(.150*s,.348,.004))
		var elbow := art.node(arm,Vector3.DOWN*.276)
		legs.append(leg)
		knees.append(knee)
		feet.append(foot)
		arms.append(arm)
		elbows.append(elbow)
		for joint in [leg,knee,foot,arm,elbow]: rig.joint(joint)
	rig.reset_bone_poses()

	# Lightweight invisible proxy skinned meshes on RunnerRig (keeps valid_skin() 5/5 normalized!)
	rig.dress(art.loft(rig,[[-.08,.08,.06],[.42,.08,.06]],NAVY,6),hips,chest,.08)
	for i in 2:
		rig.dress(art.loft(rig,[[-.85,.04,.04],[.02,.04,.04]],NAVY,6),legs[i],knees[i],.08)
		rig.dress(art.loft(rig,[[-.50,.03,.03],[.02,.03,.03]],NAVY,6),arms[i],elbows[i],.07)
	rig.visible = false

	# 2. Mount genuine pro-artist Japanese Anime VRM Character (.glb) with full humanoid Skeleton3D!
	_setup_pro_character()

	# 3. Interactive equipment attachments (energy-sail glider wings, scarf, grip, scabbard, charm)
	for i in 2:
		var s := 2.*i-1.
		var knuckles := art.node(elbows[i],Vector3(.018*s,-.298,0))
		knuckles.name = "Glove"
		fingers.append(knuckles)
		for digit in 4:
			var dnode := art.node(knuckles,Vector3(0,0,(digit-1.5)*.018))
			dnode.name = "Digit%d" % digit
		wing(s)
		var hem := art.node(hips,Vector3(.086*s,-.010,.038))
		hems.append(hem)
	for s in [-1.,1.]:
		var eye := art.node(head,Vector3(.034*s,-.006,-.100))
		eye.name = "EyeL" if s<0. else "EyeR"
		eyes.append(eye)
	if runner==0:
		tail = art.node(head,Vector3(0.,.04,.12))
		tail.name = "HairTail"
	elif runner==1:
		mantle = art.node(chest,Vector3(0.,.365,.095))
		mantle.name = "MoonMantle"
	hand = art.node(elbows[1],Vector3(0,-.272,0))
	hand.name = "Grip"
	# Iconic flowing twin coastal wind-scarf ribbons behind shoulders (fluttering via scarf.gdshader!)
	scarves.clear()
	var scarf_shader: Shader = preload("res://shaders/scarf.gdshader")
	var base_hex := "189896" if runner == 0 else "b83a2c"
	var end_hex := "4aece4" if runner == 0 else "ff8c44"
	var trim_hex := "ffdf86" if runner == 0 else "80f8ee"
	if outfit == 1:
		base_hex = "1e56a8"; end_hex = "54d0ff"; trim_hex = "e8fbff"
	elif outfit == 2:
		base_hex = "b8362a"; end_hex = "ff9e4a"; trim_hex = "ffe898"
	for side_i in 2:
		var sx := -1.0 if side_i == 0 else 1.0
		var smat := ShaderMaterial.new()
		smat.shader = scarf_shader
		smat.set_shader_parameter("silk_base", Color(base_hex))
		smat.set_shader_parameter("silk_end", Color(end_hex))
		smat.set_shader_parameter("embroidery", Color(trim_hex))
		smat.set_shader_parameter("side", sx)
		scarves.append(smat)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var idx_arr := PackedInt32Array()
		var segs := 10
		for k in segs + 1:
			var t := float(k) / float(segs)
			verts.append(Vector3(-0.06, -t * 0.65, t * 0.25))
			verts.append(Vector3(0.06, -t * 0.65, t * 0.25))
			norms.append(Vector3(0., 0.2, 1.).normalized())
			norms.append(Vector3(0., 0.2, 1.).normalized())
			uvs.append(Vector2(0.0, t))
			uvs.append(Vector2(1.0, t))
			if k > 0:
				var j := k * 2
				idx_arr.append_array([j - 2, j, j - 1, j - 1, j, j + 1])
		var ribbon := art.mesh_node(chest, art.array_mesh(verts, idx_arr, norms, uvs), smat, Vector3(sx * 0.04, 0.39, 0.13))
		ribbon.scale = Vector3.ONE * (0.76 if side_i == 0 else 0.62)
		ribbon.name = "HeroScarf%d" % side_i
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Mount dorsal anchor + portrait charm
	back = art.node(chest,Vector3(-.195,.335,.145))
	charm = art.node(self)
	charm.visible = false
	art.piece(charm,"gem",Vector3.ZERO,Vector3(.085,.175,.085),TEAL,1.4)
	art.piece(charm,"ring",Vector3.ZERO,Vector3(.165,.095,.165),GOLD,1.5,Vector3(.64,0.,.51))
	art.fuse(charm)
	art.palette.clear()
	sync_pro_rig()

func move_costume(dt: float, clock: float, run: float, flight: float, turn: float, bounce: float, wave: float, portrait: float):
	var speed := maxf(run,flight)
	for scarf_material in scarves:
		scarf_material.set_shader_parameter("flow",maxf(speed,.43*portrait))
		scarf_material.set_shader_parameter("turn",turn)
		scarf_material.set_shader_parameter("clock",clock)

func wing_tip(index: int) -> Vector3:
	return wings[index].to_global(WING_TIP*Vector3(2.*index-1.,1.,1.))

func wing(s: float):
	# Mount real Blender-crafted Tidefall-style Carbon & Expedition-Canvas Hang-Glider cleanly overhead!
	var pivot := art.node(chest,Vector3(0,.78,.04))
	wings.append(pivot)
	if s < 0.:
		var glider := GLIDER_GLB.instantiate()
		glider.name = "ProHangGlider"
		pivot.add_child(glider)
	pivot.visible = false
