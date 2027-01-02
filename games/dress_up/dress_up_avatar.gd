class_name DressUpAvatar
extends Node3D

## Layer 3 Cute Children's Dress-Up Character Controller
## Reuses Layer 1 CoreSocketContract, CoreSocketArmIK, and CoreGeometryInvariants
## plus shared shaders/anime_char*.gdshader with zero hardcoded socket offsets.

const ANIME_SHADER := preload("res://games/dress_up/shaders/dressup_char.gdshader")
const ANIME_OPAQUE_SHADER := preload("res://games/dress_up/shaders/dressup_char_opaque.gdshader")
const DRESS_FABRIC_SHADER := preload("res://games/dress_up/shaders/dress_fabric.gdshader")
const DRESS_WING_SHADER := preload("res://games/dress_up/shaders/dress_wing.gdshader")

static var _outfit_mat_cache := {}
static var _acc_mat_cache := {}
static var _scene_cache := {}

var selection := {}
var catalog: DressUpCatalog = null

var char_root: Node3D = null
var skel: Skeleton3D = null
var anim_player: AnimationPlayer = null
var clips := {"idle": "", "walk": "", "run": "", "dance": "", "d_left": "", "d_down": "", "d_up": "", "d_right": ""}

var _face_mesh: MeshInstance3D = null
var _blink_idx := -1
var _smile_idx := -1
var _smile_open_idx := -1
var _joy_eye_idx := -1
var _wink_l_idx := -1
var _wink_r_idx := -1
var _bright_eye_idx := -1
var _brow_fun_idx := -1
var _sing_o_idx := -1
var _blink_timer := 2.4
var _smile_boost := 0.0
var _wink_t := 0.0
var _wink_side := 0
var _joy_t := 0.0
var mood_preset := 0 # 0=甜笑, 1=wink😉, 2=星星眼^_^, 3=欢唱🎵

var _head_attach: BoneAttachment3D = null
var _head_socket_node: Node3D = null
var _back_attach: BoneAttachment3D = null
var _back_socket_node: Node3D = null
var _hand_attach: BoneAttachment3D = null
var _hand_socket_node: Node3D = null

var _cur_hair_acc: Node3D = null
var _cur_wing: Node3D = null
var _cur_prop: Node3D = null
var _loaded_char_idx := -1

var _bones := {}
var _arm_ik_r := {}
var _fingers_r: Array = []
var _fingers_l: Array = []
var _hair_bones: Array[Dictionary] = []
var _skirt_bones: Array[Dictionary] = []

var _clock := 0.0
var _hair_lag := Vector2.ZERO
var _cur_anim := ""
var _using_anim := false
var _twirl_t := 0.0
var _wave_t := 0.0
var _bounce_t := 0.0
var _nod_t := 0.0
var _dancing := false
var _dance_t := 0.0
var dance_bpm := 120.0
var _rhythm_move := -1
var _rhythm_pulse := 0.0
var _rhythm_clip_t := 0.0
var _rhythm_combo := 0


static func clear_caches() -> void:
	_outfit_mat_cache.clear()
	_acc_mat_cache.clear()
	_scene_cache.clear()


func _exit_tree() -> void:
	clear_caches()


static func _load_scene_cached(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var ps := load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps


static func _make_fabric_mat(cache_key: String, col: Color, opts: Dictionary) -> ShaderMaterial:
	var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var key := "%s%s" % [cache_key, "_gl" if is_compat else ""]
	if _outfit_mat_cache.has(key):
		return _outfit_mat_cache[key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = DRESS_FABRIC_SHADER
	var base := col.darkened(0.08 if is_compat else 0.02)
	var shadow := base.darkened(0.40).lerp(Color("6c325e"), 0.34)
	var sheen := base.lightened(0.54).lerp(Color("fff6fb"), 0.38)
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("shadow_tint", opts.get("shadow_tint", shadow))
	m.set_shader_parameter("sheen_color", opts.get("sheen_color", sheen))
	m.set_shader_parameter("shimmer_color", opts.get("shimmer_color", Color("fff4d4")))
	m.set_shader_parameter("fabric_metallic", float(opts.get("metallic", 0.04)))
	m.set_shader_parameter("fabric_roughness", float(opts.get("roughness", 0.44)) + (0.06 if is_compat else 0.0))
	m.set_shader_parameter("sheen_strength", float(opts.get("sheen", 0.48)))
	m.set_shader_parameter("weave_scale", float(opts.get("weave_scale", 115.0)))
	m.set_shader_parameter("weave_depth", float(opts.get("weave_depth", 0.14)))
	m.set_shader_parameter("sparkle_density", float(opts.get("sparkle", 0.28)))
	m.set_shader_parameter("clearcoat_amount", float(opts.get("clearcoat", 0.20)))
	m.set_shader_parameter("pattern_strength", float(opts.get("pattern", 0.26)))
	m.set_shader_parameter("pattern_id", int(opts.get("pattern_id", 0)))
	m.set_shader_parameter("compat_scale", 0.72 if is_compat else 1.0)
	_outfit_mat_cache[key] = m
	return m


static func _get_outfit_mat(palette: Dictionary, role: String, outfit_idx := 0) -> ShaderMaterial:
	var pid := String(palette.get("id", "strawberry"))
	var pat_id := outfit_idx % 5
	var is_hoodie := (outfit_idx == 3)
	match role:
		"DressPrimary":
			var pcol := Color(String(palette.get("primary", "ff8db8")))
			return _make_fabric_mat("%s_%d_DressPrimary" % [pid, pat_id], pcol, {
				"roughness": 0.74 if is_hoodie else 0.42, "metallic": 0.0 if is_hoodie else 0.05,
				"sheen": 0.44 if is_hoodie else 0.58, "weave_scale": 142.0 if is_hoodie else 118.0,
				"weave_depth": 0.22 if is_hoodie else 0.16, "sparkle": 0.08 if is_hoodie else 0.34,
				"clearcoat": 0.0 if is_hoodie else 0.18, "pattern": 0.16 if is_hoodie else 0.38, "pattern_id": pat_id
			})
		"DressSecondary":
			var scol := Color(String(palette.get("secondary", "fff3f8")))
			return _make_fabric_mat("%s_%d_DressSecondary" % [pid, pat_id], scol, {
				"roughness": 0.50, "metallic": 0.03, "sheen": 0.48, "weave_scale": 152.0,
				"weave_depth": 0.12, "sparkle": 0.38, "clearcoat": 0.10, "pattern": 0.42, "pattern_id": (pat_id + 4) % 5,
				"shadow_tint": scol.darkened(0.24).lerp(Color("9d77a8"), 0.28)
			})
		"DressRibbon":
			var rcol := Color(String(palette.get("ribbon", "ff4f8b")))
			return _make_fabric_mat("%s_DressRibbon" % pid, rcol, {
				"roughness": 0.24, "metallic": 0.12, "sheen": 0.74, "weave_scale": 168.0,
				"weave_depth": 0.07, "sparkle": 0.24, "clearcoat": 0.58, "pattern": 0.12
			})
		"DressTrim":
			var tcol := Color(String(palette.get("trim", "ffd97d")))
			return _make_fabric_mat("%s_DressTrim" % pid, tcol, {
				"roughness": 0.22, "metallic": 0.68, "sheen": 0.46, "weave_scale": 195.0,
				"weave_depth": 0.10, "sparkle": 0.76, "clearcoat": 0.52, "pattern": 0.44
			})
		"ShoesMain":
			var shcol := Color(String(palette.get("shoes", "ff6fa5")))
			return _make_fabric_mat("%s_ShoesMain" % pid, shcol, {
				"roughness": 0.20, "metallic": 0.10, "sheen": 0.42, "weave_scale": 210.0,
				"weave_depth": 0.03, "sparkle": 0.20, "clearcoat": 0.74, "pattern": 0.05
			})
		"ShoesBow":
			var bcol := Color(String(palette.get("socks", "fff8fb")))
			return _make_fabric_mat("%s_ShoesBow" % pid, bcol, {
				"roughness": 0.60, "metallic": 0.0, "sheen": 0.30, "weave_scale": 160.0,
				"weave_depth": 0.18, "sparkle": 0.06, "clearcoat": 0.0, "pattern": 0.16,
				"shadow_tint": bcol.darkened(0.22).lerp(Color("a28db8"), 0.24)
			})
		_:
			return _make_fabric_mat("%s_%s" % [pid, role], Color(String(palette.get("primary", "ff8db8"))), {})


func apply_selection(cat: DressUpCatalog, sel: Dictionary) -> void:
	catalog = cat
	var old_char := int(selection.get("char_idx", -1))
	selection = sel.duplicate(true)
	var new_char := clampi(int(selection.get("char_idx", 0)), 0, maxi(0, cat.characters.size() - 1))
	if char_root == null or new_char != old_char or _loaded_char_idx != new_char:
		_rebuild_character(new_char)
	_apply_hairstyle()
	_apply_outfit_and_palette()
	_apply_hair_and_eye_colors()
	_mount_hair_accessory()
	_mount_back_wing()
	_mount_hand_prop()
	_blink_timer = maxf(_blink_timer, 1.4)


func trigger_happy_bounce() -> void:
	_bounce_t = 0.48
	_smile_boost = 1.8
	_blink_timer = maxf(_blink_timer, 1.0)


func trigger_head_nod() -> void:
	_nod_t = 0.52
	_bounce_t = 0.34
	_smile_boost = 1.8
	_blink_timer = maxf(_blink_timer, 1.0)


func trigger_twirl() -> void:
	_twirl_t = 0.72
	_smile_boost = 1.8


func trigger_wave() -> void:
	_wave_t = 1.45
	_smile_boost = 2.2


func trigger_giggle_pose() -> void:
	_nod_t = 0.65
	_bounce_t = 0.52
	_wave_t = 1.25
	_smile_boost = 3.0
	_blink_timer = maxf(_blink_timer, 1.2)


func set_dancing(on: bool) -> void:
	if _dancing == on:
		return
	_dancing = on
	_dance_t = 0.0
	_rhythm_clip_t = 0.0
	if on:
		_smile_boost = 2.6
		_blink_timer = maxf(_blink_timer, 1.4)
	else:
		_rhythm_pulse = 0.0


func trigger_rhythm_move(lane: int, big := false, combo_n := 0) -> void:
	_rhythm_move = clampi(lane, 0, 3)
	_rhythm_pulse = 1.0
	_rhythm_combo = combo_n
	_rhythm_clip_t = 1.60 if (lane == 3 or big) else 1.08
	_bounce_t = 0.24 if not big else 0.36
	_smile_boost = 2.8
	if big or lane == 3:
		_joy_t = 0.78
	else:
		_wink_t = 0.36
		_wink_side = lane % 2


func set_mood_preset(idx: int) -> void:
	mood_preset = posmod(idx, 4)
	if mood_preset == 1:
		_wink_t = 2.6
		_wink_side = 0
	elif mood_preset == 2:
		_joy_t = 2.6
	_smile_boost = 3.2


func clear_poses() -> void:
	_twirl_t = 0.0
	_wave_t = 0.0
	_nod_t = 0.0
	_dancing = false


func _rebuild_character(char_idx: int) -> void:
	if is_instance_valid(char_root):
		remove_child(char_root)
		char_root.queue_free()
	char_root = null
	skel = null
	anim_player = null
	_head_attach = null
	_head_socket_node = null
	_back_attach = null
	_back_socket_node = null
	_hand_attach = null
	_hand_socket_node = null
	_cur_hair_acc = null
	_cur_wing = null
	_cur_prop = null
	_face_mesh = null
	_blink_idx = -1
	_smile_idx = -1
	_bones.clear()
	_hair_bones.clear()
	_skirt_bones.clear()
	_cur_anim = ""
	_using_anim = false

	var c_cfg: Dictionary = catalog.characters[char_idx]
	var ps := _load_scene_cached(String(c_cfg.get("glb", "")))
	if ps == null:
		return
	char_root = ps.instantiate() as Node3D
	var c_scale := float(c_cfg.get("scale", 1.0))
	char_root.scale = Vector3.ONE * c_scale
	add_child(char_root)
	_loaded_char_idx = char_idx

	var skels := char_root.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		skel = skels[0] as Skeleton3D

	var aps := char_root.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		anim_player = aps[0] as AnimationPlayer
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in anim_player.get_animation_list():
			var ln := String(aname).to_lower()
			var anim := anim_player.get_animation(aname)
			if anim:
				anim.loop_mode = Animation.LOOP_NONE if ("dancemove" in ln) else Animation.LOOP_LINEAR
			if "idle" in ln: clips["idle"] = aname
			elif "walk" in ln: clips["walk"] = aname
			elif "run" in ln: clips["run"] = aname
			elif "dancegroove" in ln: clips["dance"] = aname
			elif "dancemoveleft" in ln: clips["d_left"] = aname
			elif "dancemovedown" in ln: clips["d_down"] = aname
			elif "dancemoveup" in ln: clips["d_up"] = aname
			elif "dancemoveright" in ln: clips["d_right"] = aname

	_setup_anime_shaders()
	_index_bones_and_attachments()
	# Snap immediately into Idle pose (zero T-pose flash when switching characters)
	if anim_player != null and not clips["idle"].is_empty():
		anim_player.play(String(clips["idle"]), 0.0)
		anim_player.advance(0.001)
		_cur_anim = String(clips["idle"])
		_using_anim = true


func _setup_anime_shaders() -> void:
	if not is_instance_valid(char_root):
		return
	for mi_n in char_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mname_low := mi.name.to_lower()
		if mname_low.begins_with("outfit_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			continue
		if "face" in mname_low:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if _face_mesh == null and mi.get_blend_shape_count() > 0:
				_face_mesh = mi
				_blink_idx = -1; _smile_idx = -1; _smile_open_idx = -1
				_joy_eye_idx = -1; _wink_l_idx = -1; _wink_r_idx = -1
				_bright_eye_idx = -1; _brow_fun_idx = -1; _sing_o_idx = -1
				for bsi in mi.get_blend_shape_count():
					var bsn := String(mi.mesh.get_blend_shape_name(bsi)).to_lower()
					if _blink_idx < 0 and ("eye_close" in bsn or bsn == "blink" or "close_eye" in bsn):
						_blink_idx = bsi
					elif _smile_idx < 0 and ("mth_fun" in bsn or "smile" in bsn):
						_smile_idx = bsi
				if mi.get_blend_shape_count() >= 41:
					if _blink_idx < 0: _blink_idx = 12
					if _smile_idx < 0: _smile_idx = 25
					_brow_fun_idx = 6
					_joy_eye_idx = 15
					_wink_l_idx = 16
					_wink_r_idx = 17
					_bright_eye_idx = 19
					_smile_open_idx = 26
					_sing_o_idx = 33
		mi.mesh = mi.mesh.duplicate()
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not (m is StandardMaterial3D):
				continue
			var src := m as StandardMaterial3D
			var sn := src.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			sm.resource_name = src.resource_name
			var is_skin := "skin" in sn or "body" in sn
			var is_back_locks := "hairlocksmat" in sn or "hairprincess" in mname_low or "hairtwintails" in mname_low
			var use_a := (not is_skin) and (not is_back_locks) and (src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "eyelash" in sn or "eyeline" in sn or "brow" in sn or "highlight" in sn or "extra" in sn or "hair" in sn)
			sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
			var tex: Texture2D = src.albedo_texture
			sm.set_shader_parameter("has_tex", tex != null)
			if tex != null:
				sm.set_shader_parameter("albedo_tex", tex)
			if use_a:
				sm.set_shader_parameter("use_alpha", true)
			var mtype := 0
			var rval := 0.72
			var rim_s := 0.30
			var tint_col := src.albedo_color
			var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
			if "hair" in sn:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if "eyelines" in sn or "eyeline" in sn:
				mtype = 0; rval = 0.55; rim_s = 0.0
				tint_col = src.albedo_color * Color(0.55, 0.38, 0.44)
				sm.set_shader_parameter("emissive_strength", 0.0)
			elif "eye" in sn or "highlight" in sn:
				mtype = 3; rval = 0.08; rim_s = 0.14
				if "highlight" in sn:
					sm.set_shader_parameter("emissive_col", Color.WHITE)
					sm.set_shader_parameter("emissive_strength", 0.85 if is_compat else 1.05)
				elif "eyewhite" in sn or "eyeopaque" in sn:
					sm.set_shader_parameter("emissive_col", Color(1.0, 0.98, 0.99))
					sm.set_shader_parameter("emissive_strength", 0.04 if is_compat else 0.03)
				else:
					sm.set_shader_parameter("emissive_col", Color(1.0, 0.92, 0.96))
					sm.set_shader_parameter("emissive_strength", 0.03 if is_compat else 0.02)
			elif "hair" in sn:
				mtype = 2; rval = 0.36; rim_s = 0.36
				if "hairlocksmat" in sn:
					sm.set_shader_parameter("has_tex", false)
					tint_col = Color(0.92, 0.84, 0.90)
			elif "skin" in sn or "face" in sn:
				mtype = 1; rval = 0.56; rim_s = 0.24
				sm.set_shader_parameter("suppress_blue_legs", 0.0)
				if is_compat:
					sm.set_shader_parameter("emissive_col", Color(1.0, 0.90, 0.88))
					sm.set_shader_parameter("emissive_strength", 0.04)
			if is_compat:
				rim_s *= 0.35
				if mtype != 3:
					tint_col = tint_col.darkened(0.06)
			sm.set_shader_parameter("albedo_tint", tint_col)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", rval)
			sm.set_shader_parameter("rim_strength", rim_s)
			sm.set_meta("base_tint", tint_col)
			mi.mesh.surface_set_material(s, sm)


func _index_bones_and_attachments() -> void:
	if skel == null:
		return
	var map := {
		"hips": "J_Bip_C_Hips",
		"spine": "J_Bip_C_Spine",
		"chest": "J_Bip_C_UpperChest",
		"neck": "J_Bip_C_Neck",
		"head": "J_Bip_C_Head",
		"thighL": "J_Bip_L_UpperLeg",
		"thighR": "J_Bip_R_UpperLeg",
		"calfL": "J_Bip_L_LowerLeg",
		"calfR": "J_Bip_R_LowerLeg",
		"armR": "J_Bip_R_UpperArm",
		"elbowR": "J_Bip_R_LowerArm",
		"handR": "J_Bip_R_Hand",
		"armL": "J_Bip_L_UpperArm",
		"elbowL": "J_Bip_L_LowerArm",
		"handL": "J_Bip_L_Hand",
	}
	for k in map.keys():
		var idx := skel.find_bone(String(map[k]))
		if idx >= 0:
			_bones[k] = idx
	_arm_ik_r = CoreSocketArmIK.resolve_arm_bones(skel, true)
	_fingers_r = _arm_ik_r.get("fingers", [])
	_fingers_l = CoreSocketArmIK.resolve_arm_bones(skel, false).get("fingers", [])

	for bi in skel.get_bone_count():
		var bname := skel.get_bone_name(bi)
		if "HairJoint" in bname:
			var p_idx := skel.get_bone_parent(bi)
			if p_idx >= 0 and "HairJoint" not in skel.get_bone_name(p_idx):
				var rp := skel.get_bone_global_rest(bi).origin
				_hair_bones.append({
					"idx": bi,
					"rest": skel.get_bone_rest(bi).basis.get_rotation_quaternion(),
					"is_front": rp.z < -0.01,
					"side_x": signf(rp.x),
				})
		elif "Skirt" in bname and not bname.ends_with("_end"):
			var p_idx := skel.get_bone_parent(bi)
			var p_name := skel.get_bone_name(p_idx) if p_idx >= 0 else ""
			var s_sign := -1.0 if "_L_" in bname else 1.0
			var ztype := "front" if "Front" in bname else ("back" if "Back" in bname else "side")
			_skirt_bones.append({
				"idx": bi,
				"rest": skel.get_bone_rest(bi).basis.get_rotation_quaternion(),
				"side": s_sign,
				"zone": ztype,
				"is_root": p_idx >= 0 and "Skirt" not in p_name,
			})

	_head_attach = _create_bone_attach("HeadAccAttach", "J_Bip_C_Head")
	_head_socket_node = Node3D.new()
	_head_socket_node.name = "HeadSocketAnchor"
	_head_attach.add_child(_head_socket_node)

	_back_attach = _create_bone_attach("BackWingAttach", "J_Bip_C_UpperChest")
	_back_socket_node = Node3D.new()
	_back_socket_node.name = "BackSocketAnchor"
	_back_attach.add_child(_back_socket_node)

	_hand_attach = _create_bone_attach("HandPropAttach", "J_Bip_R_Hand")
	_hand_socket_node = Node3D.new()
	_hand_socket_node.name = "HandSocketAnchor"
	_hand_attach.add_child(_hand_socket_node)


func _create_bone_attach(attach_name: String, bone_name: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.name = attach_name
	ba.bone_name = bone_name
	skel.add_child(ba)
	return ba


func _set_socket_anchor_from_char_socket(anchor: Node3D, bone_name: String, char_socket_name: String) -> void:
	if anchor == null or skel == null or char_root == null:
		return
	var b_idx := skel.find_bone(bone_name)
	if b_idx < 0:
		return
	var sock_xf := CoreSocketContract.socket_transform_in(char_root, char_socket_name)
	var skel_xf := CoreSocketContract.node_transform_in(skel, char_root)
	var bone_rest_xf := skel_xf * skel.get_bone_global_rest(b_idx)
	anchor.transform = bone_rest_xf.affine_inverse() * sock_xf


func _apply_hairstyle() -> void:
	if char_root == null or catalog == null:
		return
	var h_idx := clampi(int(selection.get("hairstyle_idx", 0)), 0, maxi(0, catalog.hairstyles.size() - 1))
	var target_mesh := String(catalog.hairstyles[h_idx].get("mesh", "HairDefault"))
	for hs in catalog.hairstyles:
		var mname := String(hs.get("mesh", ""))
		var node := char_root.find_child(mname, true, false) as Node3D
		if node != null:
			node.visible = (mname == target_mesh)
	if _cur_wing != null:
		_mount_back_wing()


func _apply_outfit_and_palette() -> void:
	if char_root == null or catalog == null:
		return
	var o_idx := clampi(int(selection.get("outfit_idx", 0)), 0, maxi(0, catalog.outfits.size() - 1))
	var p_idx := clampi(int(selection.get("palette_idx", 0)), 0, maxi(0, catalog.palettes.size() - 1))
	var target_mesh := String(catalog.outfits[o_idx].get("mesh", "Outfit_Princess"))
	var palette: Dictionary = catalog.palettes[p_idx]

	for o_cfg in catalog.outfits:
		var mname := String(o_cfg.get("mesh", ""))
		var mi := char_root.find_child(mname, true, false) as MeshInstance3D
		if mi == null:
			continue
		mi.visible = (mname == target_mesh)
		if mi.visible and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var base_m := mi.mesh.surface_get_material(s)
				var role := base_m.resource_name if base_m != null else "DressPrimary"
				mi.set_surface_override_material(s, _get_outfit_mat(palette, role, o_idx))
	# Match stockings on BodySkin cleanly to pastel dress socks & harmonize skin tone per character!
	var is_compat_s := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var sock_col := Color(String(palette.get("socks", "fff8fb")))
	if is_compat_s:
		sock_col = sock_col.darkened(0.08)
	var skin_mult := Color(0.99, 0.955, 0.94) if _loaded_char_idx == 1 else Color(1.0, 0.965, 0.95)
	if is_compat_s:
		skin_mult = skin_mult.darkened(0.06)
	for mi_n in char_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi == null or mi.mesh == null or not ("bodyskin" in mi.name.to_lower()):
			continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s) as ShaderMaterial
			if sm != null and int(sm.get_shader_parameter("mat_type")) == 1:
				sm.set_shader_parameter("albedo_tint", skin_mult)
				sm.set_shader_parameter("skin_recolor", 1.0)
				sm.set_shader_parameter("skin_legs", sock_col)


func _apply_hair_and_eye_colors() -> void:
	if char_root == null or catalog == null:
		return
	var hc_idx := clampi(int(selection.get("hair_color_idx", 0)), 0, maxi(0, catalog.hair_colors.size() - 1))
	var ec_idx := clampi(int(selection.get("eye_color_idx", 0)), 0, maxi(0, catalog.eye_colors.size() - 1))
	var hc: Dictionary = catalog.hair_colors[hc_idx]
	var ec: Dictionary = catalog.eye_colors[ec_idx]
	var hair_tint := Color(String(hc.get("hex", "ffffff"))) if bool(hc.get("tint", false)) else Color.WHITE
	var eye_tint := Color(String(ec.get("hex", "ffffff"))) if bool(ec.get("tint", false)) else Color.WHITE

	for mi_n in char_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s) as ShaderMaterial
			if sm == null:
				continue
			var mtype := int(sm.get_shader_parameter("mat_type"))
			var base_tint := Color(sm.get_meta("base_tint")) if sm.has_meta("base_tint") else Color.WHITE
			var sn := sm.resource_name.to_lower()
			if mtype == 2:
				sm.set_shader_parameter("albedo_tint", base_tint * hair_tint)
			elif mtype == 3 and ("iris" in sn or "eyeopaque" in sn):
				sm.set_shader_parameter("albedo_tint", base_tint * eye_tint)


func _clear_mount(cur_node: Node3D) -> void:
	if is_instance_valid(cur_node):
		if cur_node.get_parent() != null:
			cur_node.get_parent().remove_child(cur_node)
		cur_node.queue_free()


func _mount_hair_accessory() -> void:
	_clear_mount(_cur_hair_acc)
	_cur_hair_acc = null
	if catalog == null or _head_socket_node == null:
		return
	var idx := clampi(int(selection.get("hair_acc_idx", 0)), 0, maxi(0, catalog.hair_accessories.size() - 1))
	var cfg: Dictionary = catalog.hair_accessories[idx]
	var glb_path := String(cfg.get("glb", ""))
	if glb_path.is_empty():
		return
	var ps := _load_scene_cached(glb_path)
	if ps == null:
		return
	var sock_name := String(cfg.get("socket", "Socket_HeadCrown"))
	_set_socket_anchor_from_char_socket(_head_socket_node, "J_Bip_C_Head", sock_name)
	var inst := ps.instantiate() as Node3D
	var mount_xf := CoreSocketContract.socket_transform_in(inst, "Socket_HeadMount")
	inst.transform = mount_xf.affine_inverse()
	_stylize_mounted_node(inst, "hair_acc")
	_head_socket_node.add_child(inst)
	_cur_hair_acc = inst


func _mount_back_wing() -> void:
	_clear_mount(_cur_wing)
	_cur_wing = null
	if catalog == null or _back_socket_node == null:
		return
	var idx := clampi(int(selection.get("wing_idx", 0)), 0, maxi(0, catalog.back_wings.size() - 1))
	var cfg: Dictionary = catalog.back_wings[idx]
	var glb_path := String(cfg.get("glb", ""))
	if glb_path.is_empty():
		return
	var ps := _load_scene_cached(glb_path)
	if ps == null:
		return
	_set_socket_anchor_from_char_socket(_back_socket_node, "J_Bip_C_UpperChest", "Socket_BackMount")
	if int(selection.get("hairstyle_idx", 0)) == 2:
		_back_socket_node.position.z += 0.032
	var inst := ps.instantiate() as Node3D
	var mount_xf := CoreSocketContract.socket_transform_in(inst, "Socket_BackMount")
	inst.transform = mount_xf.affine_inverse()
	_stylize_mounted_node(inst, "wing")
	_back_socket_node.add_child(inst)
	_cur_wing = inst


func _mount_hand_prop() -> void:
	_clear_mount(_cur_prop)
	_cur_prop = null
	if catalog == null or _hand_socket_node == null or skel == null:
		return
	var idx := clampi(int(selection.get("prop_idx", 0)), 0, maxi(0, catalog.hand_props.size() - 1))
	var cfg: Dictionary = catalog.hand_props[idx]
	var glb_path := String(cfg.get("glb", ""))
	if glb_path.is_empty():
		return
	var ps := _load_scene_cached(glb_path)
	if ps == null:
		return
	var hand_idx := CoreSocketContract.find_hand_bone_idx(skel, true)
	if hand_idx < 0:
		return
	var skel_xf := CoreSocketContract.node_transform_in(skel, char_root)
	var hand_live_xf := skel_xf * skel.get_bone_global_pose(hand_idx)
	var palm_live_xf := CoreSocketContract.char_palm_transform_in(skel, skel_xf, true, 0.068)
	_hand_socket_node.transform = hand_live_xf.affine_inverse() * palm_live_xf
	_hand_attach.force_update_transform() if _hand_attach.has_method("force_update_transform") else null
	var inst := ps.instantiate() as Node3D
	var grip_xf := CoreSocketContract.socket_transform_in(inst, CoreSocketContract.GRIP_R)
	inst.transform = grip_xf.affine_inverse()
	_stylize_mounted_node(inst, "prop")
	_hand_socket_node.add_child(inst)
	_cur_prop = inst


static func _get_wing_mat(cache_key: String, pcol: Color, irid_a: Color, irid_b: Color, alpha_val: float) -> ShaderMaterial:
	var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var key := "%s%s" % [cache_key, "_gl" if is_compat else ""]
	if _acc_mat_cache.has(key):
		return _acc_mat_cache[key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = DRESS_WING_SHADER
	m.set_shader_parameter("primary_color", pcol.darkened(0.06 if is_compat else 0.0))
	m.set_shader_parameter("irid_color_a", irid_a)
	m.set_shader_parameter("irid_color_b", irid_b)
	m.set_shader_parameter("base_alpha", alpha_val)
	m.set_shader_parameter("compat_scale", 0.72 if is_compat else 1.0)
	_acc_mat_cache[key] = m
	return m


static func _stylize_mounted_node(root: Node, kind: String) -> void:
	var nodes := [root]
	while not nodes.is_empty():
		var cur := nodes.pop_back() as Node
		for ch in cur.get_children():
			nodes.append(ch)
		if not (cur is MeshInstance3D):
			continue
		var mi := cur as MeshInstance3D
		if mi.mesh == null:
			continue
		var nname := mi.name
		for si in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(si) as BaseMaterial3D
			var col := sm.albedo_color if sm != null else Color("ffb8d8")
			var mat_name := sm.resource_name if sm != null else ""
			if kind == "wing":
				if "BflyPaneU" in nname or "ButterflyMembraneU" in mat_name:
					mi.set_surface_override_material(si, _get_wing_mat("bfly_u", Color("80e8ff"), Color("ffa4da"), Color("fff2a6"), 0.72))
				elif "BflyPaneL" in nname or "ButterflyMembraneL" in mat_name:
					mi.set_surface_override_material(si, _get_wing_mat("bfly_l", Color("ffa8dc"), Color("a8f0ff"), Color("ffe8a0"), 0.74))
				elif "AngelFeather" in nname or "AngelFeather" in mat_name:
					mi.set_surface_override_material(si, _get_wing_mat("angel_f", Color("fff8fc"), Color("ffd8f0"), Color("fff2ba"), 0.86))
				elif ("BackDressBow" in nname or "BackBowRibbon" in mat_name) and not ("Pearl" in nname):
					mi.set_surface_override_material(si, _make_fabric_mat("back_bow_satin", col, {
						"roughness": 0.24, "metallic": 0.12, "sheen": 0.72, "weave_scale": 165.0,
						"weave_depth": 0.08, "sparkle": 0.28, "clearcoat": 0.56, "pattern": 0.16
					}))
			elif kind == "hair_acc":
				if "BunnyPlush" in mat_name or "CatEar" in mat_name or "BeretFelt" in mat_name:
					mi.set_surface_override_material(si, _make_fabric_mat("acc_plush_" + mat_name, col, {
						"roughness": 0.68, "metallic": 0.0, "sheen": 0.52, "weave_scale": 150.0,
						"weave_depth": 0.22, "sparkle": 0.08, "clearcoat": 0.0, "pattern": 0.10
					}))
				elif "BigBowSatin" in mat_name or "BunnyBow" in mat_name or "BeretBow" in mat_name:
					mi.set_surface_override_material(si, _make_fabric_mat("acc_satin_" + mat_name, col, {
						"roughness": 0.24, "metallic": 0.12, "sheen": 0.72, "weave_scale": 170.0,
						"weave_depth": 0.06, "sparkle": 0.24, "clearcoat": 0.58, "pattern": 0.12
					}))
			elif kind == "prop":
				if "PlushFur" in mat_name or "PlushEar" in mat_name or "PlushPink" in mat_name:
					mi.set_surface_override_material(si, _make_fabric_mat("prop_plush_" + mat_name, col, {
						"roughness": 0.70, "metallic": 0.0, "sheen": 0.50, "weave_scale": 145.0,
						"weave_depth": 0.22, "sparkle": 0.08, "clearcoat": 0.0, "pattern": 0.08
					}))
				elif "ParasolPink" in mat_name or "ParasolCream" in mat_name:
					var pm := StandardMaterial3D.new()
					pm.albedo_color = col
					pm.roughness = 0.44
					pm.cull_mode = BaseMaterial3D.CULL_DISABLED
					pm.backlight_enabled = true
					pm.backlight = Color("fff0f7")
					pm.emission_enabled = true
					pm.emission = col
					pm.emission_energy_multiplier = 0.22
					mi.set_surface_override_material(si, pm)
				elif "ParasolLace" in mat_name or "WandBow" in mat_name or "PlushRibbon" in mat_name:
					mi.set_surface_override_material(si, _make_fabric_mat("prop_silk_" + mat_name, col, {
						"roughness": 0.34, "metallic": 0.06, "sheen": 0.62, "weave_scale": 150.0,
						"weave_depth": 0.12, "sparkle": 0.34, "clearcoat": 0.24, "pattern": 0.38
					}))


func check_prop_socket_invariant() -> Dictionary:
	## Runs Layer 1 CoreGeometryInvariants 6-DOF check on the mounted handheld prop.
	if _cur_prop == null or skel == null or char_root == null:
		return {"ok": true, "detail": "no hand prop equipped"}
	var skel_xf := CoreSocketContract.node_transform_in(skel, char_root)
	var palm_xf := CoreSocketContract.char_palm_transform_in(skel, skel_xf, true, 0.068)
	var prop_in_root := CoreSocketContract.node_transform_in(_cur_prop, char_root)
	var sock_xf := prop_in_root * CoreSocketContract.socket_transform_in(_cur_prop, CoreSocketContract.GRIP_R)
	return CoreGeometryInvariants.check_hand_socket_6dof(palm_xf, sock_xf, 0.025, 0.70, "DressUp_GripR")


func animate(dt: float, speed_xz: float, grounded: bool, vertical_vel: float, in_wardrobe: bool, turn_rate := 0.0) -> void:
	if skel == null:
		return
	_clock += dt
	_bounce_t = maxf(0.0, _bounce_t - dt)
	_twirl_t = maxf(0.0, _twirl_t - dt)
	_wave_t = maxf(0.0, _wave_t - dt)
	_nod_t = maxf(0.0, _nod_t - dt)
	_smile_boost = maxf(0.0, _smile_boost - dt)
	_wink_t = maxf(0.0, _wink_t - dt)
	_joy_t = maxf(0.0, _joy_t - dt)
	_rhythm_pulse = maxf(0.0, _rhythm_pulse - dt * 2.4)
	_rhythm_clip_t = maxf(0.0, _rhythm_clip_t - dt)

	# 1. Play silky baked Mixamo/Blender 2-bone IK clips manually with smooth crossfade!
	var dancing_now := _dancing and grounded and speed_xz < 0.35
	if dancing_now:
		_dance_t += dt
		_smile_boost = maxf(_smile_boost, 1.2)
	if anim_player != null and not clips["idle"].is_empty():
		var want_clip := String(clips["idle"])
		var rate := 1.0
		var blend_s := 0.14
		if not grounded:
			want_clip = String(clips["walk"]) if not clips["walk"].is_empty() else want_clip
			rate = 0.24
		elif speed_xz >= 3.2 and not clips["run"].is_empty():
			want_clip = String(clips["run"])
			rate = clampf(speed_xz / 4.2, 0.85, 2.0)
		elif speed_xz >= 0.35 and not clips["walk"].is_empty():
			want_clip = String(clips["walk"])
			rate = clampf(speed_xz / 1.5, 0.75, 1.8)
		elif dancing_now and not clips["dance"].is_empty():
			rate = clampf(dance_bpm / 112.0, 0.90, 1.38)
			blend_s = 0.20
			var d_keys := ["d_left", "d_down", "d_up", "d_right"]
			if _rhythm_clip_t > 0.0 and _rhythm_move >= 0 and not String(clips[d_keys[_rhythm_move]]).is_empty():
				want_clip = String(clips[d_keys[_rhythm_move]])
			else:
				want_clip = String(clips["dance"])
		if not _using_anim or _cur_anim != want_clip:
			anim_player.play(want_clip, blend_s if _using_anim else 0.0)
			_cur_anim = want_clip
			_using_anim = true
		elif dancing_now and _rhythm_clip_t > 0.90 and want_clip.begins_with("DanceMove") and not anim_player.is_playing():
			anim_player.seek(0.0, true)
		anim_player.speed_scale = rate
		anim_player.advance(maxf(dt, 0.0))

	# 2. Gentle root bounce / manual twirl (NO stiff robot arm/leg Euler hacks during baked dances!)
	var beat := _dance_t * (maxf(dance_bpm, 80.0) / 60.0)
	if char_root != null:
		var bounce_y := (sin((_bounce_t / 0.48) * PI) * 0.045 if (_bounce_t > 0.0 and not dancing_now) else 0.0)
		char_root.position.y = bounce_y
		if _twirl_t > 0.0:
			var p := 1.0 - (_twirl_t / 0.72)
			char_root.rotation.y = smoothstep(0.0, 1.0, p) * TAU
		elif not in_wardrobe or absf(char_root.rotation.y) > 0.005:
			char_root.rotation.y = lerp_angle(char_root.rotation.y, 0.0, 1.0 - exp(-dt * 12.0))

	# 2.5 Graceful wardrobe standing pose correction (only when NOT playing baked dance!)
	if (not dancing_now or clips["dance"].is_empty()) and grounded and speed_xz < 0.25:
		var stance_w := 1.0 if in_wardrobe else 0.72
		for side_leg in [["thighL", 1.0], ["thighR", -1.0]]:
			var lk := String(side_leg[0])
			var ls := float(side_leg[1])
			if _bones.has(lk):
				var l_i: int = _bones[lk]
				var lxf := skel.get_bone_global_pose(l_i)
				var add_ax := (lxf.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
				skel.set_bone_pose_rotation(l_i, skel.get_bone_pose_rotation(l_i) * Quaternion(add_ax, ls * 0.068 * stance_w))
		if in_wardrobe and _bones.has("head") and _nod_t <= 0.01:
			var hi_q: int = _bones["head"]
			skel.set_bone_pose_rotation(hi_q, skel.get_bone_pose_rotation(hi_q) * Quaternion.from_euler(Vector3(0.02, -0.04, 0.055)))
		if in_wardrobe and _wave_t <= 0.01 and _bones.has("armL") and _bones.has("handL"):
			var al_i: int = _bones["armL"]
			var hl_i: int = _bones["handL"]
			var alxf := skel.get_bone_global_pose(al_i)
			var arm_out_l := (alxf.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
			skel.set_bone_pose_rotation(al_i, skel.get_bone_pose_rotation(al_i) * Quaternion(arm_out_l, -0.24))
			skel.set_bone_pose_rotation(hl_i, skel.get_bone_pose_rotation(hl_i) * Quaternion.from_euler(Vector3(0.04, 0.0, 0.12)))
		if in_wardrobe and _cur_prop == null and _bones.has("armR") and _bones.has("handR"):
			var ar_idle: int = _bones["armR"]
			var arxf := skel.get_bone_global_pose(ar_idle)
			var arm_out_r := (arxf.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
			skel.set_bone_pose_rotation(ar_idle, skel.get_bone_pose_rotation(ar_idle) * Quaternion(arm_out_r, 0.24))

	# Cute jump pose & wave arm articulation on top of Mixamo skeleton
	if not grounded and _bones.has("armL") and _bones.has("armR"):
		var air_lift := clampf(0.42 + vertical_vel * 0.03, -0.15, 0.75)
		for side_i in 2:
			var k := "armL" if side_i == 0 else "armR"
			var s := -1.0 if side_i == 0 else 1.0
			var b_idx: int = _bones[k]
			var q_cur := skel.get_bone_pose_rotation(b_idx)
			skel.set_bone_pose_rotation(b_idx, q_cur * Quaternion.from_euler(Vector3(0.0, 0.0, s * air_lift)))
	elif _wave_t > 0.0 and _bones.has("armL") and _bones.has("elbowL"):
		var w_env := sin(minf(1.0, _wave_t / 0.3) * PI * 0.5) * minf(1.0, _wave_t * 2.5)
		var wave_sw := sin(_clock * 11.0) * 0.32 * w_env
		var a_idx: int = _bones["armL"]
		var e_idx: int = _bones["elbowL"]
		skel.set_bone_pose_rotation(a_idx, skel.get_bone_pose_rotation(a_idx) * Quaternion.from_euler(Vector3(-0.35 * w_env, 0.0, -1.05 * w_env)))
		skel.set_bone_pose_rotation(e_idx, skel.get_bone_pose_rotation(e_idx) * Quaternion.from_euler(Vector3(-1.35 * w_env, 0.0, wave_sw)))

	# 3. Graceful prop-carry clearance (0 shoulder/elbow override during dance!) + forearm-relative grip & wrapped fingers!
	if _cur_prop != null and not _fingers_r.is_empty():
		var prop_idx_cur := int(selection.get("prop_idx", 0))
		var is_plush := (prop_idx_cur == 2)
		var is_parasol := (prop_idx_cur == 3)
		if _bones.has("armR") and _bones.has("elbowR") and _bones.has("handR"):
			var ar_i: int = _bones["armR"]
			var er_i: int = _bones["elbowR"]
			var hr_i: int = _bones["handR"]
			var run_blend := clampf(speed_xz / 3.5, 0.0, 1.0)
			var air_mix := 1.0 if grounded else 0.52
			var carry_w := 0.0 if dancing_now else ((1.0 - run_blend * 0.55) * air_mix)
			var is_hoodie := (int(selection.get("outfit_idx", 0)) == 3)
			if dancing_now:
				var d_xf := skel.get_bone_global_pose(ar_i)
				var d_out := (d_xf.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
				skel.set_bone_pose_rotation(ar_i, skel.get_bone_pose_rotation(ar_i) * Quaternion(d_out, 0.20))
			if carry_w > 0.005:
				var arm_xf := skel.get_bone_global_pose(ar_i)
				var out_ax := (arm_xf.basis.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
				var out_amt := 0.24 if is_plush else (0.28 if is_parasol else (0.22 if is_hoodie else (0.18 if _twirl_t > 0.05 else 0.14)))
				skel.set_bone_pose_rotation(ar_i, skel.get_bone_pose_rotation(ar_i) * Quaternion(out_ax, out_amt * carry_w))
				arm_xf = skel.get_bone_global_pose(ar_i)
				var fwd_ax := (arm_xf.basis.inverse() * Vector3(-1.0, 0.0, 0.0)).normalized()
				var fwd_amt := 0.36 if is_plush else (0.28 if is_parasol else (0.44 if is_hoodie else 0.34))
				skel.set_bone_pose_rotation(ar_i, skel.get_bone_pose_rotation(ar_i) * Quaternion(fwd_ax, fwd_amt * carry_w))
				var elb_xf := skel.get_bone_global_pose(er_i)
				var elb_ax := (elb_xf.basis.inverse() * Vector3(1.0, 0.0, 0.0)).normalized()
				var elb_amt := -0.82 if is_plush else (-0.74 if is_parasol else -0.90)
				skel.set_bone_pose_rotation(er_i, skel.get_bone_pose_rotation(er_i) * Quaternion(elb_ax, elb_amt * carry_w))
			var palm_cur := CoreSocketContract.char_palm_transform_in(skel, Transform3D.IDENTITY, true, 0.068)
			var grip_w := 1.0 if dancing_now else carry_w
			var cur_shaft := palm_cur.basis.x.normalized()
			var tgt_shaft := Vector3(0.38, 0.88, 0.24).normalized()
			if dancing_now:
				var f_dir := (skel.get_bone_global_pose(hr_i).origin - skel.get_bone_global_pose(er_i).origin).normalized()
				tgt_shaft = (f_dir * 0.30 + Vector3.UP * 0.88 + Vector3(0.34, 0.0, -0.34)).normalized()
			elif is_plush:
				tgt_shaft = Vector3(0.24, 0.90, -0.34).normalized()
			elif not is_parasol:
				tgt_shaft = Vector3(0.46, 0.86, -0.20).normalized()
			var rc1 := cur_shaft.cross(tgt_shaft)
			if rc1.length() > 1e-4:
				var full_ang := atan2(rc1.length(), cur_shaft.dot(tgt_shaft))
				var lim := 0.85 if dancing_now else 2.4
				var ang1 := clampf(full_ang, -lim, lim) * grip_w
				var hxf1 := skel.get_bone_global_pose(hr_i)
				skel.set_bone_pose_rotation(hr_i, skel.get_bone_pose_rotation(hr_i) * Quaternion((hxf1.basis.inverse() * rc1.normalized()).normalized(), ang1))
			palm_cur = CoreSocketContract.char_palm_transform_in(skel, Transform3D.IDENTITY, true, 0.068)
			var s_ax := palm_cur.basis.x.normalized()
			var d_want := (Vector3(0.75, -0.20, -0.62) if is_plush else Vector3(0.86, -0.18, -0.46)).normalized()
			d_want = (d_want - s_ax * d_want.dot(s_ax)).normalized()
			var d_cur := (palm_cur.basis.y - s_ax * palm_cur.basis.y.dot(s_ax)).normalized()
			if d_want.length() > 0.1 and d_cur.length() > 0.1:
				var roll_lim := 0.65 if dancing_now else 1.65
				var roll_ang := clampf(atan2(s_ax.dot(d_cur.cross(d_want)), d_cur.dot(d_want)), -roll_lim, roll_lim) * grip_w
				var hxf2 := skel.get_bone_global_pose(hr_i)
				skel.set_bone_pose_rotation(hr_i, skel.get_bone_pose_rotation(hr_i) * Quaternion((hxf2.basis.inverse() * s_ax).normalized(), roll_ang))
		var grip_c := 0.88 if is_plush else 1.0
		CoreSocketArmIK.curl_fingers(skel, true, grip_c, _fingers_r, false, false, false, true)
		# Tighten distal phalanges + lock thumb around slim 11mm handle so ZERO gap remains on any prop!
		for fg in _fingers_r:
			var fbi: int = fg["idx"]
			var fseg: int = fg["seg"]
			var frest: Quaternion = fg["rest"]
			if bool(fg["thumb"]):
				var t_angs: Array[Vector3] = [Vector3(0.46, -0.96, -0.38), Vector3(0.36, -0.58, -0.54), Vector3(0.22, -0.32, -0.56)]
				var t_ang: Vector3 = t_angs[clampi(fseg, 0, 2)]
				skel.set_bone_pose_rotation(fbi, frest * Quaternion.from_euler(t_ang * grip_c))
			elif fseg >= 1:
				var extra := -0.26 * grip_c if fseg == 1 else -0.20 * grip_c
				skel.set_bone_pose_rotation(fbi, skel.get_bone_pose_rotation(fbi) * Quaternion.from_euler(Vector3(0.0, 0.0, extra)))
	if not _fingers_l.is_empty() and _wave_t <= 0.05 and (not dancing_now or clips["dance"].is_empty()):
		CoreSocketArmIK.curl_fingers(skel, false, 0.24, _fingers_l, false, false, false, false)

	# 4. Dynamic skirt flare & hair spring sway during run, jump, twirl & dance!
	var run_w := clampf(speed_xz / 8.0, 0.0, 1.0)
	var spin_w := 1.0 if (_twirl_t > 0.01 or (dancing_now and _rhythm_move == 3 and _rhythm_clip_t > 0.1)) else 0.0
	var dance_w := 0.24 + 0.18 * absf(sin(beat * PI)) if dancing_now else 0.0
	var air_w := 0.0 if grounded else clampf(absf(vertical_vel) / 8.0 + 0.35, 0.0, 1.0)
	var flare := clampf(run_w * 0.32 + spin_w * 0.45 + air_w * 0.30 + dance_w, 0.0, 0.72)
	for sb in _skirt_bones:
		var bi: int = int(sb.idx)
		var rq: Quaternion = sb.rest
		var s_sign: float = float(sb.side)
		var ztype: String = String(sb.zone)
		var ph_lag := 0.0 if bool(sb.get("is_root", true)) else 0.85
		var flutter := sin(_clock * 6.4 + float(bi) * 0.9 - ph_lag) * (0.04 + 0.08 * run_w + (0.05 if dancing_now else 0.0))
		var ex := 0.0
		var ez := s_sign * (0.08 + flare * 0.55)
		if ztype == "front":
			ex = (0.06 if grounded else 0.26) + flare * 0.36 + flutter * 0.4
		elif ztype == "back":
			ex = -0.06 - flare * 0.45 - flutter
		else:
			ex = -flare * 0.18 + flutter * 0.5
		skel.set_bone_pose_rotation(bi, rq * Quaternion.from_euler(Vector3(ex, 0.0, ez)))

	var d_sway_x := (sin(beat * TAU) * 0.14 + _rhythm_pulse * 0.22) if dancing_now else 0.0
	var d_sway_y := (cos(beat * PI) * 0.22 + (0.48 if _rhythm_move == 3 and _rhythm_clip_t > 0.2 else 0.0)) if dancing_now else 0.0
	var lag_tgt := Vector2(clampf(speed_xz * 0.045 + air_w * 0.25 + absf(d_sway_x), 0.0, 0.58), clampf(turn_rate * 0.22 + spin_w * 0.32 + d_sway_y, -0.45, 0.45))
	_hair_lag = _hair_lag.lerp(lag_tgt, 1.0 - exp(-maxf(dt, 0.001) * 9.0))
	var breeze := 0.035 + 0.04 * run_w
	for hi in _hair_bones.size():
		var hb: Dictionary = _hair_bones[hi]
		var bi: int = int(hb.idx)
		var rq: Quaternion = hb.rest
		var sx := 0.0
		var sz := 0.0
		if bool(hb.is_front):
			sx = clampf(breeze * 0.25 * sin(_clock * 3.5 + float(hi) * 0.7), -0.03, 0.08)
			sz = float(hb.side_x) * (_hair_lag.x * 0.28) + _hair_lag.y * 0.40
		else:
			sx = -_hair_lag.x + breeze * 0.5 * sin(_clock * 3.8 + float(hi) * 0.8)
			sz = _hair_lag.y + breeze * 0.45 * cos(_clock * 2.9 + float(hi) * 1.1)
		skel.set_bone_pose_rotation(bi, rq * Quaternion.from_euler(Vector3(sx, 0.0, sz)))

	# 5. Bright awake expressive Face.baked blend shapes (ZERO sleepy drooped eyelids!)
	if is_instance_valid(_face_mesh):
		_blink_timer -= dt
		if _blink_timer <= -0.11:
			_blink_timer = randf_range(3.2, 5.4)
		var blink_val := sin((- _blink_timer / 0.11) * PI) if _blink_timer < 0.0 else 0.0
		var joy_e := 0.88 if (mood_preset == 2 or _joy_t > 0.01) else 0.0
		var wk_l := 0.86 if (_wink_t > 0.01 and _wink_side == 0 and joy_e <= 0.01) else 0.0
		var wk_r := 0.86 if (_wink_t > 0.01 and _wink_side == 1 and joy_e <= 0.01) else 0.0
		if _blink_idx >= 0:
			_face_mesh.set_blend_shape_value(_blink_idx, clampf(blink_val, 0.0, 1.0) if (joy_e <= 0.01 and wk_l <= 0.01 and wk_r <= 0.01) else 0.0)
		if _joy_eye_idx >= 0: _face_mesh.set_blend_shape_value(_joy_eye_idx, joy_e)
		if _wink_l_idx >= 0: _face_mesh.set_blend_shape_value(_wink_l_idx, wk_l)
		if _wink_r_idx >= 0: _face_mesh.set_blend_shape_value(_wink_r_idx, wk_r)
		if _bright_eye_idx >= 0: _face_mesh.set_blend_shape_value(_bright_eye_idx, 0.24 if (joy_e <= 0.01 and blink_val <= 0.01) else 0.0)
		if _brow_fun_idx >= 0: _face_mesh.set_blend_shape_value(_brow_fun_idx, 0.34 if (_smile_boost > 0.0 or in_wardrobe or dancing_now) else 0.12)
		var sing_v := (0.35 if mood_preset == 3 else (0.16 + 0.16 * absf(sin(beat * PI)) if dancing_now else 0.0))
		if _smile_idx >= 0:
			var sm_v := 0.34 + (0.36 if (_smile_boost > 0.0 or in_wardrobe) else 0.0)
			_face_mesh.set_blend_shape_value(_smile_idx, clampf(sm_v, 0.0, 0.72))
		if _smile_open_idx >= 0:
			_face_mesh.set_blend_shape_value(_smile_open_idx, clampf(0.55 if (mood_preset == 2 or _joy_t > 0.01) else (0.28 * _rhythm_pulse), 0.0, 0.85))
		if _sing_o_idx >= 0:
			_face_mesh.set_blend_shape_value(_sing_o_idx, clampf(sing_v, 0.0, 0.50))

	# Gentle butterfly / angel wing flap when wearing back wings!
	if is_instance_valid(_cur_wing):
		var flap := sin(_clock * (7.5 if not grounded else 3.2)) * (0.14 if not grounded else 0.05)
		_cur_wing.rotation.y = flap * 0.2
		_cur_wing.scale = Vector3(1.0 + flap * 0.18, 1.0, 1.0)

	# 6. Adorable head-tilt reaction when trying on accessories or poses!
	if _nod_t > 0.0 and _bones.has("head"):
		var h_i: int = _bones["head"]
		var nt := sin((_nod_t / 0.52) * PI)
		skel.set_bone_pose_rotation(h_i, skel.get_bone_pose_rotation(h_i) * Quaternion.from_euler(Vector3(0.05 * nt, 0.0, 0.20 * nt)))

	# Keep BoneAttachment3D mounts 0-lag synced with live skeleton bone pose transforms every frame
	if skel.has_method("force_update_all_bone_transforms"):
		skel.force_update_all_bone_transforms()
	for ba in [_head_attach, _back_attach, _hand_attach]:
		if is_instance_valid(ba) and ba.has_method("force_update_transform"):
			ba.force_update_transform()
