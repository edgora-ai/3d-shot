extends RefCounted

const Island = preload("res://island.gd")
const Arena = preload("res://arena.gd")

static func camera_blocked(g, eye: Vector3) -> bool:
	if g.arena.visible:
		if eye.y < Arena.FLOOR + 0.24: return true
		if (Vector2(eye.x, eye.z) - Arena.CENTER).length() > Arena.RADIUS - 0.30: return true
		for box in g.camera_boxes:
			if box.has_point(eye): return true
		return false
	var flat := Vector2(eye.x, eye.z)
	var terrain_h: float = float(g.world.height(flat))
	var over_water: bool = terrain_h < Island.SEA - 0.12
	var dive_submerged: bool = g.swimming and float(g.altitude) < Island.SEA - 1.56
	# Hard water-surface near-plane exclusion band [SEA - 0.22, SEA + 0.22] eliminates horizontal Z-clip slicing!
	if not g.arena.visible and over_water and eye.y > Island.SEA - 0.22 and eye.y < Island.SEA + 0.22:
		return true
	var min_y: float = (terrain_h + 0.35) if (dive_submerged and over_water) else (maxf(Island.SEA, terrain_h) + 0.24)
	var skip_climb_tree := false
	if g.climbing and not g.climb_tree.is_empty():
		var tr_xz: Vector2 = g.climb_tree.get("xz", Vector2.ZERO)
		var tr_r: float = float(g.climb_tree.get("radius", 0.5))
		# Allow camera ray starting at the climber's back to clear the climbed trunk without collapsing boom to 0!
		if flat.distance_to(tr_xz) >= tr_r + 0.08 and flat.distance_to(g.pos) < 1.35:
			skip_climb_tree = true
	if eye.y < min_y or g.world.blocked(flat, eye.y - .12, g.CAMERA_RADIUS) or (not skip_climb_tree and g.world.tree_blocked(flat, eye.y - .12, g.CAMERA_RADIUS)):
		return true
	if g.interiors != null and g.interiors.visible and g.interiors.camera_blocked(eye):
		return true
	if g.world.ecology != null and g.world.ecology.visible and g.world.ecology.has_method("camera_blocked") and g.world.ecology.camera_blocked(eye, g.CAMERA_RADIUS):
		return true
	# Block camera inside Story buildings/billboards/roofs (excludes NPCs so camera never jitters on people!)
	if g.world.story != null and g.world.story.visible:
		if g.world.story.camera_blocked(eye, g.CAMERA_RADIUS):
			return true
	# Block camera inside Metropolis landmarks (Ferris A-frame, monorail pylons/station)
	if g.metropolis != null and g.metropolis.visible:
		var mp: Vector2 = g.metropolis.slide_body(flat, eye.y - 0.12, g.CAMERA_RADIUS)
		if mp.distance_squared_to(flat) > 0.0004:
			return true
	# Block camera inside Shrine columns & sanctuary walls
	if g.shrines != null and g.shrines.visible:
		var sp: Vector2 = g.shrines.slide_body(flat, eye.y - 0.12, g.CAMERA_RADIUS)
		if sp.distance_squared_to(flat) > 0.0004:
			return true
	# Block camera inside Bridge / Sky Island deck slab thickness
	var d_y: float = float(g.world.deck_height(flat, eye.y + 1.8))
	if d_y > -1000.0 and eye.y >= d_y - 2.1 and eye.y <= d_y + 0.24:
		return true
	return false

static func camera_clearance(g, anchor: Vector3, axis_dir: Vector3, reach: float) -> float:
	if g.arena.visible:
		if axis_dir.y < 0.:
			reach = minf(reach, maxf(0., (anchor.y - Arena.FLOOR - .24) / -axis_dir.y))
		# Clamp camera inside cylindrical Arena perimeter wall (prevents clipping out into void!)
		var a2 := Vector2(anchor.x, anchor.z) - Arena.CENTER
		var d2 := Vector2(axis_dir.x, axis_dir.z)
		var max_r := Arena.RADIUS - 0.32
		var aa := d2.length_squared()
		if aa > 0.00001:
			var bb := 2.0 * a2.dot(d2)
			var cc := a2.length_squared() - max_r * max_r
			var disc := bb * bb - 4.0 * aa * cc
			if disc >= 0.0:
				var t_wall := (-bb + sqrt(disc)) / (2.0 * aa)
				if t_wall >= 0.0:
					reach = minf(reach, maxf(0.0, t_wall - 0.02))
		var end := anchor + axis_dir * reach
		for box in g.camera_boxes:
			var contact = box.intersects_segment(anchor, end)
			if contact != null:
				reach = minf(reach, maxf(0., anchor.distance_to(contact) - .002))
		return reach
	var clear := 0.
	while clear < reach:
		var probe := minf(reach, clear + .22)
		if camera_blocked(g, anchor + axis_dir * probe):
			for _iteration in 5:
				var middle := (probe + clear) * .5
				if camera_blocked(g, anchor + axis_dir * middle):
					probe = middle
				else:
					clear = middle
			return clear
		clear = probe
	return reach

static func present_view(g, weight: float):
	var pose: Transform3D = g.view_from.interpolate_with(g.view_to, weight)
	if g.look_tick >= g.view_tick - 1:
		var rotation_now := Basis.from_euler(Vector3(g.pitch + g.recoil_pitch, g.yaw, 0.))
		var pivot: Vector3 = g.pivot_from.lerp(g.pivot_to, weight)
		var ef: Vector3 = g.view_from.basis.get_euler()
		var et: Vector3 = g.view_to.basis.get_euler()
		var bf_noroll := Basis.from_euler(Vector3(ef.x, ef.y, 0.0))
		var bt_noroll := Basis.from_euler(Vector3(et.x, et.y, 0.0))
		var arm_from: Vector3 = bf_noroll.transposed() * (g.view_from.origin - g.pivot_from)
		var arm_to: Vector3 = bt_noroll.transposed() * (g.view_to.origin - g.pivot_to)
		var arm := arm_from.lerp(arm_to, weight)
		var offset := rotation_now * Vector3(arm.x, arm.y, 0.)
		if not offset.is_zero_approx():
			var axis := offset.normalized()
			pivot += axis * camera_clearance(g, pivot, axis, offset.length())
		var boom_dir_p := rotation_now.z
		var diving_now_p: bool = g.swimming and float(g.altitude) < Island.SEA - 1.56
		if not g.arena.visible and not diving_now_p and boom_dir_p.y < 0.0 and float(g.world.height(Vector2(pivot.x, pivot.z))) < Island.SEA - 0.10:
			var min_dy_p := (Island.SEA + 0.26 - pivot.y) / maxf(arm.z, 0.5)
			if boom_dir_p.y < min_dy_p:
				boom_dir_p = Vector3(boom_dir_p.x, min_dy_p, boom_dir_p.z).normalized()
		var clearance := camera_clearance(g, pivot, boom_dir_p, arm.z)
		pose.origin = pivot + boom_dir_p * clearance
		if not g.driving and not g.boating and clearance <= .91:
			g.hero.visible = false
		pose.basis = rotation_now * Basis(Vector3.BACK, pose.basis.get_euler().z)
	if not g.arena.visible:
		var diving_now_p: bool = g.swimming and float(g.altitude) < Island.SEA - 1.56
		if not diving_now_p and pose.origin.y < Island.SEA + 0.22:
			pose.origin.y = Island.SEA + 0.22
		elif diving_now_p and pose.origin.y > Island.SEA - 0.22 and pose.origin.y < Island.SEA + 0.22:
			pose.origin.y = Island.SEA - 0.22
	g.camera.transform = pose
	g.camera.fov = lerpf(g.zoom_from, g.zoom_to, weight)
	if not g.arena.visible and g.world and g.world.has_method("set_underwater"):
		g.world.set_underwater(maxf(0.0, Island.SEA - pose.origin.y))

static func camera_step(g, dt: float, snap := false):
	var blend := 1. if snap else 1. - exp(-dt * 14.4)
	g.mouse_idle += dt
	var in_veh: bool = g.driving or g.boating
	var veh_yaw: float = g.car.yaw if g.driving else (g.boat.yaw if g.boating else g.yaw)
	var veh_spd: float = absf(g.car.speed) if g.driving else (absf(g.boat.speed) if g.boating else 0.0)
	if in_veh and not g.aim and g.mouse_idle > .84 and veh_spd > 2.:
		var follow: float = smoothstep(.84, 1.21, float(g.mouse_idle)) * smoothstep(2., 6., veh_spd)
		var recenter: float = wrapf(veh_yaw - float(g.yaw), -PI, PI) * (1. - exp(-dt * 5.93 * follow))
		g.yaw = wrapf(float(g.yaw) + clampf(recenter, -4.6 * dt, 4.6 * dt), -PI, PI)
		if g.driving:
			var forward: Vector3 = -g.car.basis.z
			var target_pitch: float = -.206 + asin(clampf(forward.y, -.52, .51)) * .76
			g.pitch = lerpf(float(g.pitch), target_pitch, 1. - exp(-dt * 5. * follow))
		else:
			g.pitch = lerpf(float(g.pitch), -0.20, 1. - exp(-dt * 5. * follow))
	elif g.is_mobile_ui() and not in_veh and not g.aim and not g.fire and not g.climbing and not g.swimming and float(g.mouse_idle) > 0.85:
		# Genshin-style gentle 1-thumb travel auto-follow on mobile (strictly mobile-only; zero desktop impact)
		var mv_spd: float = g.velocity.length()
		if mv_spd > 2.2:
			var mv_yaw := atan2(-float(g.velocity.x), -float(g.velocity.y))
			var diff := wrapf(mv_yaw - float(g.yaw), -PI, PI)
			# Smooth lateral orbit only (don't whip 180 deg when walking straight toward camera!)
			if absf(diff) > 0.08 and absf(diff) < 2.35:
				var w_mob := smoothstep(0.85, 1.45, float(g.mouse_idle)) * smoothstep(2.2, 6.0, mv_spd) * absf(sin(diff))
				var turn := clampf(diff * (1.0 - exp(-dt * 2.15 * w_mob)), -1.85 * dt, 1.85 * dt)
				g.yaw = wrapf(float(g.yaw) + turn, -PI, PI)
	var shoulder := .78 if not in_veh else 0.
	var distance := 4.05
	var fov := 55.
	var in_interior: bool = g.interiors != null and not g.interiors.current_interior.is_empty() and not in_veh
	var boss_near := false
	if not in_veh and not g.arena.visible and g.duel:
		for f_b in g.duel.foes:
			if is_instance_valid(f_b) and f_b.kind == 2 and f_b.flat().distance_to(g.pos) < 38.0:
				boss_near = true
				break
	if g.boating:
		distance = 10.6 if g.reduced_motion else 10.2 + absf(g.boat.speed) * 0.045
		fov = 65. if g.reduced_motion else 62. + absf(g.boat.speed) * 0.16 + (5.5 if g.boat.boosting else 0.)
	elif g.driving:
		if g.aim and not g.racing:
			distance = 5.45
			shoulder = 0.62
			fov = 48.0
		else:
			distance = (9.4 if g.car.aero_mode else 8.4) if g.reduced_motion else (8.8 if g.car.aero_mode else 7.8) + absf(g.car.speed) * .019
			fov = 65. if g.reduced_motion else (64. if g.car.aero_mode else 61.) + absf(g.car.speed) * .144 + (6.5 if g.car.boosting else 0.)
	elif g.aerial_focus:
		distance = 2.62
		shoulder = 0.88
		fov = 36.0
	elif g.aim and not g.climbing:
		distance = 2.46
		shoulder = .90
		if g.royale != null and g.royale.active and g.royale.has_method("ads_fov"):
			fov = float(g.royale.ads_fov())
			if fov <= 26.0:
				distance = 0.0
				shoulder = 0.0
		else:
			fov = 33. if g.hero.selected == 5 else (44.0 - float(g.duel.charge) * 7.5 if g.hero.selected == 1 else 44.0)
	elif in_interior:
		distance = 2.45
		shoulder = 0.52
		fov = 60.0
	elif g.royale != null and g.royale.active and g.royale.dropping:
		var br_dive: bool = g.keys.has(KEY_SHIFT)
		distance = 5.65 if br_dive else 6.2
		fov = (81.0 if br_dive else 68.0) if not g.reduced_motion else 65.0
		if br_dive and not g.reduced_motion:
			g.shake = maxf(g.shake, 0.018)
	elif g.gliding:
		distance = 6.1
		fov = 69.
	elif g.climbing:
		distance = 4.65
		shoulder = 0.42
		fov = 60.0
	elif g.riding:
		distance = 5.35
		shoulder = 0.35
		fov = 62.0
	elif g.shield_surfing:
		distance = 5.15
		shoulder = 0.25
		fov = 67.0
	elif g.duel.tempest > 0.:
		distance = 7.28
		fov = 74.
	elif boss_near:
		distance = 6.35
		shoulder = 0.95
		fov = 65.0
	elif g.duel.danger and g.hero.selected in [0, 2]:
		distance = 5.43
		shoulder = 1.14
		fov = 65.
	elif not g.reduced_motion:
		fov += clampf(g.velocity.length() - .7, 0., 13.) * .53
	if g.bullet_time > 0. and not g.reduced_motion:
		fov -= 4.8 * clampf(g.bullet_time / 0.35, 0., 1.)
	if g.boss_intro_timer > 0.0 and not g.reduced_motion:
		var bi_w: float = sin(clampf(float(g.boss_intro_timer) / 2.6, 0., 1.) * PI)
		fov -= 6.5 * bi_w
	if not g.reduced_motion:
		fov += g.fov_punch
		g.fov_punch = lerpf(g.fov_punch, 0.0, 1.0 - exp(-dt * 12.0))
	else:
		g.fov_punch = 0.0
	if g.reduced_motion and not g.driving and not g.boating and not g.aim:
		fov = 55.
	var rot := Basis.from_euler(Vector3(g.pitch, g.yaw, 0.))
	var diving_cam: bool = g.swimming and float(g.altitude) < Island.SEA - 1.56
	var foot_eye_h := 0.56 if g.prone else (1.22 if g.crouching else (1.88 if (g.swimming and not diving_cam) else (1.58 if g.aim else 1.65)))
	var height: float = g.altitude + (2.95 if g.boating else (2.28 if g.driving else (1.92 if g.riding else foot_eye_h)))
	var height_blend := blend if g.grounded and not g.driving else 1. - exp(-dt * 20.)
	g.follow_height = height if snap else clampf(lerpf(g.follow_height, height, height_blend), height - .35, height + .42)
	var anchor := Vector3(g.pos.x, g.follow_height, g.pos.y)
	var br_fp_scope: bool = g.royale != null and g.royale.active and g.aim and not in_veh and fov <= 26.0
	if br_fp_scope:
		anchor += -rot.z * 0.48
	if not in_veh and absf(float(g.lean_blend)) > 0.005:
		var lean_shift: float = float(g.lean_blend) * 0.56
		var lean_axis: Vector3 = rot.x * signf(lean_shift)
		anchor += lean_axis * camera_clearance(g, anchor, lean_axis, absf(lean_shift))
	if not g.arena.visible and float(g.world.height(g.pos)) < Island.SEA - 0.12:
		if absf(anchor.y - Island.SEA) < 0.24:
			anchor.y = (Island.SEA - 0.24) if (g.swimming and float(g.altitude) < Island.SEA - 1.56) else (Island.SEA + 0.24)
	if g.driving and not g.reduced_motion and absf(g.car.slip) > 0.02:
		var drift_shift: float = clampf(-g.car.slip * 2.1, -0.75, 0.75)
		var drift_dir: Vector3 = rot.x * signf(drift_shift)
		anchor += drift_dir * camera_clearance(g, anchor, drift_dir, absf(drift_shift))
	g.pivot_from = anchor if snap else g.pivot_to
	g.pivot_to = anchor
	g.shoulder_offset = camera_clearance(g, anchor, rot.x, lerpf(g.shoulder_offset, shoulder, blend))
	anchor += rot.x * g.shoulder_offset
	var reach: float = lerpf(g.boom, distance, blend)
	if not snap:
		reach = minf(reach, g.boom + dt * (18. if g.driving else 9.))
	var boom_dir := rot.z
	if not g.arena.visible and not diving_cam and boom_dir.y < 0.0 and float(g.world.height(Vector2(anchor.x, anchor.z))) < Island.SEA - 0.10:
		var min_dy := (Island.SEA + 0.26 - anchor.y) / maxf(reach, 0.5)
		if boom_dir.y < min_dy:
			boom_dir = Vector3(boom_dir.x, min_dy, boom_dir.z).normalized()
	g.boom = camera_clearance(g, anchor, boom_dir, reach)
	g.camera.position = anchor + boom_dir * g.boom
	if not g.arena.visible:
		var diving_now: bool = g.swimming and float(g.altitude) < Island.SEA - 1.56
		if not diving_now and g.camera.position.y < Island.SEA + 0.22:
			g.camera.position.y = Island.SEA + 0.22
		elif diving_now and g.camera.position.y > Island.SEA - 0.22 and g.camera.position.y < Island.SEA + 0.22:
			g.camera.position.y = Island.SEA - 0.22
	g.recoil_pitch = lerpf(g.recoil_pitch, 0.0, 1.0 - exp(-dt * 14.0))
	var cam_roll: float = (-float(g.car.slip) * .083 if g.driving else -float(g.lean_blend) * 0.115) if not g.reduced_motion else 0.0
	g.camera.rotation = Vector3(g.pitch + g.recoil_pitch, g.yaw, cam_roll)
	g.zoom_from = fov if snap else g.zoom_to
	g.zoom_to = lerpf(g.zoom_from, fov, blend)
	g.camera.fov = g.zoom_to
	var mob_far: bool = (OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "gl_compatibility") and bool(g.performance_mode)
	g.camera.far = 2200. if (g.arena.visible or mob_far) else 9600.
	if g.reduced_motion:
		g.shake = 0.
	elif g.shake > .001:
		var tr: float = float(g.shake) * (0.65 + 1.35 * minf(float(g.shake), 0.45))
		var clk: float = float(g.clock)
		var sx: float = (sin(clk * 61.3) * 0.58 + sin(clk * 113.7) * 0.42) * tr
		var sy: float = (cos(clk * 79.1) * 0.62 + sin(clk * 137.3) * 0.38) * tr
		var shaken: Vector3 = g.camera.position + rot * Vector3(sx, sy, 0.)
		if not camera_blocked(g, shaken):
			g.camera.position = shaken
		g.camera.rotation.z += sin(g.clock * 47.0) * tr * 0.085
		g.shake *= exp(-15. * dt)
	g.view_tick = Engine.get_physics_frames()
	if g.intro_blend > 0.001 and not snap:
		g.intro_blend = maxf(0., g.intro_blend - dt * 1.15)
		var ease_t: float = g.intro_blend * g.intro_blend * (3. - 2. * g.intro_blend)
		g.camera.transform = g.camera.transform.interpolate_with(g.intro_from_xf, ease_t)
		g.camera.fov = lerpf(g.camera.fov, g.intro_from_fov, ease_t)
	g.view_from = g.camera.transform if snap else g.view_to
	g.view_to = g.camera.transform
	g.world.update_cover(Vector2(g.camera.position.x, g.camera.position.z))
	g.world.set_underwater(maxf(0., Island.SEA - g.camera.position.y))
	if not g.driving and not g.boating:
		g.hero.visible = g.boom > (.91 if snap or g.hero.visible else 1.1)
	if snap:
		g.look_tick = -10
		g.camera.reset_physics_interpolation()
		g.hero.reset_physics_interpolation()
		g.car.reset_physics_interpolation()
		g.shadow.reset_physics_interpolation()
