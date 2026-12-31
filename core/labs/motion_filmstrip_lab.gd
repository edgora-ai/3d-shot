extends SceneTree

## Layer 1 Reusable 8-Frame Uniform Motion Filmstrip Lab (core/labs/motion_filmstrip_lab.gd)
## Zero game-specific dependencies (loads any actor script via --actor-script CLI argument).
## Captures 8 uniform phase frames (0%..100%) of dynamic locomotion/swim/combat/climb actions
## for qa_pack_evidence.py --filmstrip-dir & Independent Blind QA Motion Audit.
##
## Usage:
##   godot --path . --windowed --resolution 1280x720 --script core/labs/motion_filmstrip_lab.gd -- \
##     --actor-script res://avatar.gd --runner 1 --mode swim --out /abs/dir --frames 8

var _cfg := {}


func _parse_vec3(raw: String, fallback: Vector3) -> Vector3:
	var parts := raw.split(",")
	if parts.size() != 3:
		return fallback
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))


func _parse_args() -> Dictionary:
	var out := {
		"actor_script": "",
		"runner": 1,
		"mode": "swim",
		"out": "/tmp/motion_filmstrip",
		"frames": 8,
		"cycle_sec": 1.15,
		"cam_eye": Vector3(2.25, 1.35, -1.25),
		"cam_look": Vector3(0.0, 0.85, 0.05),
	}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var k := args[i]
		var v := args[i + 1] if i + 1 < args.size() else ""
		if k == "--actor-script":
			out["actor_script"] = v; i += 2
		elif k == "--runner":
			out["runner"] = int(v); i += 2
		elif k == "--mode":
			out["mode"] = v; i += 2
		elif k == "--out":
			out["out"] = v; i += 2
		elif k == "--frames":
			out["frames"] = maxi(4, int(v)); i += 2
		elif k == "--cycle-sec":
			out["cycle_sec"] = maxf(0.2, float(v)); i += 2
		elif k == "--cam-eye":
			out["cam_eye"] = _parse_vec3(v, out["cam_eye"]); i += 2
		elif k == "--cam-look":
			out["cam_look"] = _parse_vec3(v, out["cam_look"]); i += 2
		else:
			i += 1
	return out


func _build_stage(stage: Node3D, mode: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.21, 0.27)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.86, 0.96)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.97, 0.93)
	key.light_energy = 1.10
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 7.0
	key.shadow_bias = 0.045
	key.shadow_normal_bias = 2.0
	key.shadow_blur = 0.25
	key.shadow_opacity = 0.58
	key.rotation_degrees = Vector3(-46.0, -34.0, 0.0)
	stage.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.76, 0.88, 1.0)
	fill.light_energy = 0.55
	fill.rotation_degrees = Vector3(-18.0, 132.0, 0.0)
	stage.add_child(fill)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.22, 0.26, 0.32)
	fmat.roughness = 0.88
	floor_mi.material_override = fmat
	stage.add_child(floor_mi)

	if mode == "swim":
		var water_mi := MeshInstance3D.new()
		var wplane := PlaneMesh.new()
		wplane.size = Vector2(10.0, 10.0)
		water_mi.mesh = wplane
		water_mi.position = Vector3(0.0, 1.24, 0.0)
		var wmat := StandardMaterial3D.new()
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.albedo_color = Color(0.16, 0.58, 0.80, 0.18)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		wmat.render_priority = 4
		water_mi.material_override = wmat
		stage.add_child(water_mi)
	elif mode == "climb":
		# Exact 0.44m radius vertical bark cylinder at z=-0.68 (contact face at z=-0.24 matching ClimbLoop baker to 1mm!)
		var trunk_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.435
		cyl.bottom_radius = 0.445
		cyl.height = 5.0
		cyl.radial_segments = 32
		trunk_mi.mesh = cyl
		trunk_mi.position = Vector3(0.0, 2.2, -0.68)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.36, 0.25, 0.18)
		bmat.roughness = 0.90
		trunk_mi.material_override = bmat
		stage.add_child(trunk_mi)


func _initialize() -> void:
	_cfg = _parse_args()
	_run.call_deferred()


func _step_actor(actor: Node3D, mode: String, dt: float) -> void:
	if not actor.has_method("animate"):
		return
	if mode == "swim":
		actor.set("swimming", true)
		actor.set("underwater_dive", true)
		actor.call("animate", dt, 4.2, false, false, false, 0.0, 0, 0.0, 0.0)
	elif mode == "run":
		actor.set("swimming", false)
		actor.set("climbing", false)
		actor.call("animate", dt, 7.6, false, false, false, 0.0, 0, 0.0, 0.0)
	elif mode == "glide":
		actor.set("swimming", false)
		actor.set("climbing", false)
		actor.call("animate", dt, 9.2, true, true, false, 0.0, 0, 0.0, 0.0)
	elif mode == "climb":
		actor.set("swimming", false)
		actor.set("climbing", true)
		actor.set("climb_phase", float(actor.get("climb_phase")) + dt * (TAU / maxf(0.2, float(_cfg["cycle_sec"]))))
		actor.call("animate", dt, 0.0, false, false, false, 0.0, 0, 0.0, 0.0)
	elif mode == "slash" or mode == "blade":
		actor.set("swimming", false)
		actor.set("climbing", false)
		actor.set("selected", 0)
		if dt > 0.0:
			actor.set("action_active", true)
			actor.set("action_dur", 10.0)
			actor.set("action_combo", 0)
			actor.set("action_time", 0.1)
		actor.call("animate", dt, 0.0, false, false, false, 0.85, 0, 0.0, 0.0)


func _run() -> void:
	var script_path := String(_cfg["actor_script"])
	var mode := String(_cfg["mode"])
	var out_dir := String(_cfg["out"])
	var n_frames := int(_cfg["frames"])
	var cycle_sec := float(_cfg["cycle_sec"])
	if script_path.is_empty():
		printerr("MOTION_LAB FAIL: --actor-script is required")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)

	var stage := Node3D.new()
	stage.name = "MotionFilmstripStage"
	root.add_child(stage)
	_build_stage(stage, mode)

	var scr := load(script_path) as Script
	if scr == null:
		printerr("MOTION_LAB FAIL: could not load actor script %s" % script_path)
		stage.queue_free()
		quit(1)
		return
	var actor := scr.new() as Node3D
	actor.set("runner", int(_cfg["runner"]))
	stage.add_child(actor)
	var btr := actor.get_node_or_null("BladeLiveTrail") as Node3D
	if btr:
		btr.visible = false
	if mode == "swim":
		actor.position = Vector3(0.0, 0.05, 0.0)
	elif mode == "glide":
		actor.position = Vector3(0.0, 0.25, 0.0)

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.current = true
	stage.add_child(cam)
	cam.look_at_from_position(_cfg["cam_eye"] as Vector3, _cfg["cam_look"] as Vector3, Vector3.UP)

	await process_frame
	# Warm up blend weights into full steady-state motion before sampling 8-frame uniform cycle
	for _w in 28:
		_step_actor(actor, mode, 1.0 / 30.0)
	# If actor plays a baked cyclic AnimationPlayer clip, lock exact cycle duration & reset to t=0.0
	# so F1 (0%) and F8 (100%) are mathematically periodic to 0.000 rad!
	var ap: AnimationPlayer = actor.get("pro_anim") as AnimationPlayer
	var use_exact_anim := ap != null and ap.is_playing() and not ap.current_animation.is_empty()
	var anim_len := cycle_sec
	if use_exact_anim:
		var ares := ap.get_animation(ap.current_animation)
		if ares and ares.length > 0.1:
			anim_len = ares.length
			ap.seek(0.0, true)
	for _p in 16:
		await process_frame

	var dt_step := cycle_sec / float(maxi(1, n_frames - 1))
	var substeps := 8
	var glide_t := 0.0
	for fi in n_frames:
		var frac := float(fi) / float(maxi(1, n_frames - 1))
		if mode == "climb":
			var ph_val := 0.0 if fi == n_frames - 1 else (frac * TAU)
			actor.set("climb_phase", ph_val)
			_step_actor(actor, mode, 0.0)
		elif mode == "slash" or mode == "blade":
			var u_s := clampf(frac * 0.95, 0.0, 0.96)
			var seg_dur := 1.0
			var c_idx := int(clampf(floorf(u_s * 3.0), 0.0, 2.0))
			actor.set("action_active", true)
			actor.set("action_combo", c_idx)
			actor.set("action_dur", seg_dur)
			actor.set("action_time", clampf((u_s * 3.0 - float(c_idx)) * seg_dur, 0.0, 0.94))
			_step_actor(actor, mode, 0.0)
		elif mode == "glide":
			if fi > 0:
				var sdt := dt_step / float(substeps)
				for _s in substeps:
					glide_t += sdt
					var ph_g := (glide_t / maxf(0.2, cycle_sec)) * TAU
					actor.rotation.y = sin(ph_g) * 0.24
					actor.position.y = 0.35 + sin(ph_g) * 0.14
					_step_actor(actor, mode, sdt)
			else:
				actor.rotation.y = 0.0
				actor.position.y = 0.35
				_step_actor(actor, mode, 0.016)
		elif use_exact_anim:
			var t_anim := 0.0 if fi == n_frames - 1 else (frac * anim_len)
			ap.seek(t_anim, true)
			# Keep head/eye/face/hair sync cleanly aligned at the exact animation frame
			_step_actor(actor, mode, 0.0)
		elif fi > 0:
			for _s in substeps:
				_step_actor(actor, mode, dt_step / float(substeps))
		# Step 6 clean render frames while locking AnimationPlayer speed_scale=0.0 so skeleton & weapon NEVER drift during macOS Metal 4 flush!
		var skel_m: Skeleton3D = actor.get("pro_skel") as Skeleton3D
		for _rf in 6:
			if mode == "slash" or mode == "blade" or mode == "climb":
				_step_actor(actor, mode, 0.0)
			if ap != null:
				ap.speed_scale = 0.0
			if skel_m != null:
				skel_m.force_update_all_bone_transforms()
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var pct := int(round(100.0 * frac))
		var fname := "f%02d_%03dpct.png" % [fi + 1, pct]
		img.save_png(out_dir.path_join(fname))

	print("MOTION_LAB DONE: mode=%s frames=%d out=%s" % [mode, n_frames, out_dir])
	stage.queue_free()
	await process_frame
	quit(0)
