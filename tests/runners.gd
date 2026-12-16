extends "res://tests/session.gd"

const Avatar = preload("res://avatar.gd")

func _initialize():
	inspect_runners.call_deferred()

func valid_skin(runner: Avatar) -> bool:
	var surfaces := 0
	for part in runner.rig.get_children():
		if not part is MeshInstance3D: continue
		surfaces += 1
		if part.skin!=runner.rig.binds: return false
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		if weights.size()!=arrays[Mesh.ARRAY_VERTEX].size()*4: return false
		for offset in range(0,weights.size(),4):
			if absf(weights[offset]+weights[offset+1]-1.)>.0001: return false
			if bones[offset+1]>=runner.rig.get_bone_count(): return false
	return surfaces==5

func inspect_runners():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.26
	camera.position = Vector3(0,1.02,4)
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color("667080")
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color.WHITE
	studio.ambient_light_energy = .52
	camera.environment = studio
	root.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-.56,-.42,0)
	root.add_child(light)
	var rest: Array[Transform3D] = []
	for look in Avatar.RUNNERS.size():
		var models: Array[Avatar] = []
		for index in 4:
			var model := Avatar.new()
			model.runner = look
			model.position.x = index-1.5
			model.rotation.y = [PI,PI*.75,PI*.5,0.][index]
			root.add_child(model)
			models.append(model)
			model.animate(1./60.,0.,false,false,false,0.,0,0.,0.)
			model.hand.visible = false
			model.reset_physics_interpolation()
		var actor := models[0]
		check(valid_skin(actor),"normalized torso and limb weights: "+Avatar.RUNNERS[look])
		var current: Array[Transform3D] = []
		for bone in actor.rig.get_bone_count(): current.append(actor.rig.get_bone_global_rest(bone))
		if look==0: rest = current
		check(current==rest and current.size()==13,"common rest transforms and grip")
		check(actor.eyes.size()==2 and actor.fingers.size()==2 and (actor.mantle!=null)==(look==1),"face, gloves and independent costume")
		await step(3)
		await capture("look-%d" % look)
		for frame in 25:
			for index in models.size():
				var model := models[index]
				model.motion = Vector2.UP*9.
				model.animate(1./60.,9.,index==2,false,index==1,.5 if index==0 else 0.,0,.82 if index==3 else 0.,0.)
				model.hand.visible = false
		var valid := true
		for model in models:
			for bone in model.rig.get_bone_count(): valid = valid and model.rig.get_bone_global_pose(bone).is_finite()
		check(valid,"run, reach, jump and dodge poses")
		await step(3)
		await capture("pose-%d" % look)
		for model in models: model.queue_free()
	print("RUNNERS ",checks-errors,"/",checks)
	quit(1 if errors else 0)
