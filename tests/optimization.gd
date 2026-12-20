extends "res://tests/review.gd"

func _initialize():
	exercise.call_deferred()

func exercise():
	AudioServer.set_bus_mute(0,true)
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://optimize-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	var unknown := ConfigFile.new()
	unknown.set_value("other","revision",7)
	check(unknown.save(g.progress.path)==OK and unknown.save(g.preferences_path())==OK,"seed unrecognized but parseable local files")
	var original := FileAccess.get_file_as_bytes(g.progress.path)
	root.add_child(g)
	current_scene = g
	await step(3)
	g.set_physics_process(false)
	check(g.progress.save()!=OK and FileAccess.get_file_as_bytes(g.progress.path)==original,"a foreign config is not replaced by a blank campaign")
	tap(KEY_Y)
	tap(KEY_C)
	check(g.hero.outfit==1 and FileAccess.get_file_as_bytes(g.preferences_path())==original,"outfit changes work without overwriting unreadable preferences")
	check(g.notice_time>0. and g.notice.contains("设置"),"saving failure is reported in the workshop")
	await capture("settings")
	if not directory.is_empty(): await check_studio_fit()
	tap(KEY_P)
	tap(KEY_D)
	g._physics_process(TICK)
	await capture("turn")
	if not directory.is_empty(): await check_studio_fit()
	tap(KEY_ESCAPE)
	check(g.notice_time==0.,"a workshop notification does not leak into a different screen")
	DirAccess.remove_absolute(g.preferences_path())
	DirAccess.remove_absolute(g.progress.path)
	var blank := FileAccess.open(g.progress.path,FileAccess.WRITE)
	blank.close()
	g.progress.read()
	check(g.progress.read_error==ERR_FILE_CORRUPT and g.progress.save()!=OK,"an empty existing campaign is not silently replaced")
	DirAccess.remove_absolute(g.progress.path)
	g.progress.read()
	check(g.progress.read_error==OK,"a missing campaign still starts a normal new game")
	tap(KEY_ENTER)
	var car := g.car
	var paint_ok := car.panels.get_child_count()==1
	for paint in car.PAINTS:
		paint_ok = paint_ok and car.panels.get_child(0).material_override.get_shader_parameter("tint")==Color(paint)
		car.repaint()
	check(paint_ok and car.color_index==0 and car.wheels.size()==4 and car.jets.size()==2,"one repaintable body mesh preserves all finishes and moving parts")
	check_sparks()
	check_cover()
	check_return()
	var field := start_party(Field.Kind.VERSUS,4)
	check_movement(field)
	check_defeat(field)
	await check_labels(field)
	check_summary(field)
	g.party.leave("test")
	await check_map()
	await check_transitions()
	check_terrain()
	check_ground_mesh()
	for stride in [2,4]: check_ground_lod(stride)
	check(not FileAccess.file_exists(g.progress.path) and not g.party.peer and not g.duo.peer,"no live room or campaign writes after cycling modes")
	print("OPTIMIZATION ",checks-errors,"/",checks)
	quit(1 if errors else 0)

func check_terrain():
	var server := Island.new()
	root.add_child(server)
	server.build(false)
	check(not server.atlas and not server.map_texture and not server.sun and server.get_child_count()==1,"simulation-only island does not create visual layers")
	check(not server.shade_map and server.shade_pixels.is_empty() and g.world.shade_map!=null and g.world.shade_pixels.is_empty(),"only the client bakes contact shade and releases its staging buffer")
	check(server.heights==g.world.heights and server.lanes==g.world.lanes,"every road and terrain sample matches the playable island")
	var identical := server.obstacles.size()==g.world.obstacles.size()
	for cell in g.world.obstacles:
		var expected: Array = g.world.obstacles[cell]
		var actual: Array = server.obstacles.get(cell,[])
		if actual.size()!=expected.size():
			identical = false
			break
		for index in expected.size():
			var left = actual[index]
			var right = expected[index]
			if left.at!=right.at or left.half_size!=right.half_size or left.top!=right.top or left.rise!=right.rise:
				identical = false
				break
	print("TERRAIN samples=",server.heights.size()," occupied_cells=",server.obstacles.size())
	check(identical,"every indexed collision shape is identical on the dedicated island")
	server.free()

func check_ground_mesh():
	var world := g.world
	var cells := PackedByteArray()
	cells.resize((Island.GRID-1)*(Island.GRID-1))
	var patches := 0
	var triangles := 0
	var geometry := true
	var shading := true
	for ground in world.get_children():
		if not ground is MeshInstance3D or ground.material_override!=world.ground_material: continue
		patches += 1
		var arrays: Array = ground.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var lanes: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var distances: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var width := roundi(sqrt(vertices.size()))
		var start := Vector2i(roundi((vertices[0].x+Island.HALF)/Island.STEP),roundi((vertices[0].z+Island.HALF)/Island.STEP))
		triangles += indices.size()/3
		for row in width:
			for column in width:
				var source := (start.y+row)*Island.GRID+start.x+column
				var local := row*width+column
				var point := Vector3((start.x+column)*Island.STEP-Island.HALF,world.heights[source],(start.y+row)*Island.STEP-Island.HALF)
				geometry = geometry and vertices[local]==point
				shading = shading and lanes[local]==world.lanes[source] and distances[local]==Vector2(absf(world.lanes[source].x),0.)
				if row==0 or column==0 or row==width-1 or column==width-1:
					var last := world.heights.size()-1
					var normal := Vector3(world.heights[maxi(source-1,0)]-world.heights[mini(source+1,last)],2.*Island.STEP,world.heights[maxi(source-Island.GRID,0)]-world.heights[mini(source+Island.GRID,last)]).normalized()
					shading = shading and normals[local].distance_squared_to(normal)<.000001
				if row==width-1 or column==width-1: continue
				var index := (row*(width-1)+column)*6
				geometry = geometry and indices[index]==local and indices[index+1]==local+1 and indices[index+2]==local+width and indices[index+3]==local+1 and indices[index+4]==local+width+1 and indices[index+5]==local+width
				cells[(start.y+row)*(Island.GRID-1)+start.x+column] += 1
	print("GROUND patches=",patches," triangles=",triangles," cells=",cells.size())
	check(patches>1,"terrain outside the view can be culled independently")
	check(geometry and triangles==cells.size()*2 and cells.count(1)==cells.size(),"each ground cell matches the collision surface exactly once")
	check(shading,"road coordinates and seam normals use the same island samples")

func check_ground_lod(stride: int):
	var side := Island.PATCH_CELLS
	var width := side+1
	var indices := g.world.ground_indices(stride)
	var valid := indices.size()%3==0 and indices.size()<side*side*6
	var area := 0
	var border := {}
	for offset in range(0,indices.size(),3):
		var points: Array[Vector2i] = []
		for corner in 3:
			var vertex := indices[offset+corner]
			valid = valid and vertex>=0 and vertex<width*width
			var point := Vector2i(vertex%width,vertex/width)
			var next := indices[offset+(corner+1)%3]
			if (point.y in [0,side] and absi(next-vertex)==1) or (point.x in [0,side] and absi(next-vertex)==width):
				border[Vector2i(mini(vertex,next),maxi(vertex,next))] = true
			points.append(point)
		var first := points[1]-points[0]
		var second := points[2]-points[0]
		var twice := first.x*second.y-first.y*second.x
		valid = valid and twice>0
		area += twice
	check(valid and area==2*side*side,"coarse ground keeps winding and covers a full patch at stride "+str(stride))
	check(border.size()==4*side,"every boundary segment matches a full-resolution neighbour at stride "+str(stride))

func check_sparks():
	var fx := g.fx
	fx.clear()
	var children := fx.get_child_count()
	for index in 80: fx.burst(g.focus(),"b6f6ff",8)
	check(fx.get_child_count()==children and fx.sparks.visible_instance_count==fx.SPARK_CAPACITY,"burst storms use one bounded batch without adding nodes")
	fx.tick(.7)
	check(fx.sparks.visible_instance_count==0,"an idle spark batch stops drawing")
	fx.burst(g.focus(),"fffabc",4)
	fx.clear()
	check(fx.sparks.visible_instance_count==0 and fx.spark_clock==0.,"clearing effects also clears the pooled burst clock")

func check_cover():
	var layers: Array[MultiMeshInstance3D] = [g.world.motes]
	for batch in g.world.find_children("*","MultiMeshInstance3D",true,false):
		if batch.multimesh in g.world.meadow: layers.append(batch)
	var visible := func(layer): return layer.is_visible_in_tree()
	check(layers.size()==1+2*Island.TILE_SIDE*Island.TILE_SIDE and layers.all(visible),"every meadow tile has grass and flowers alongside the pollen in exploration")
	var original := {}
	for tile in g.world.grass_tiles: original[tile.position] = tile.transform
	var eye := Vector2(g.camera.position.x,g.camera.position.z)
	g.world.update_cover(eye+Vector2.LEFT*Island.TILE_SIZE)
	var stable := 0
	for tile in g.world.grass_tiles:
		if original.get(tile.position)==tile.transform: stable += 1
	check(stable==Island.TILE_SIDE*(Island.TILE_SIDE-1),"crossing one tile recycles only the distant strip, including negative coordinates")
	g.world.update_cover(Island.CITY)
	check(not g.world.grass_tiles.any(visible),"skip grass and flowers under the city")
	g.world.update_cover(eye)
	check(layers.all(visible) and g.world.grass_tiles.all(func(tile): return original.get(tile.position)==tile.transform),"teleporting back restores the same world-locked meadow")
	var original_size := g.arena.team_size
	g.arena.team_size = 5
	tap(KEY_G)
	var first := g.duel.foes[0].hands[0]
	var other := g.duel.foes[3].hands[0]
	var ally := g.duel.allies[0].hands[0]
	check(first!=other and first.get_child(0).mesh==other.get_child(0).mesh and first.get_child(0).mesh!=ally.get_child(0).mesh,"matching robots share rigid meshes, not animated joints or opposing colours")
	check(not layers.any(visible),"the elevated arena does not submit ground decorations")
	check(g.world.sun.directional_shadow_max_distance==55. and not g.performance_mode,"concentrate the shadow map on the arena without lowering the graphics setting")
	var post := g.world.point(Arena.CENTER+Arena.COVER[0],Arena.TOP)
	check(not g.duel.unobstructed(post+Vector3(-4,-.01,0),post+Vector3(4,-.01,0)) and g.duel.unobstructed(post+Vector3(-4,.01,0),post+Vector3(4,.01,0)),"arena occlusion distinguishes cover from clear space just above it")
	g.set_quality(true)
	check(not layers.any(visible),"switching quality in a match keeps ground decorations suspended")
	tap(KEY_TAB)
	g.arena.team_size = original_size
	check(layers.all(visible) and g.world.meadow[0].visible_instance_count==roundi(g.world.meadow[0].instance_count*.42),"returning to the island restores the chosen vegetation density")
	g.set_quality(false)
	check(g.world.sun.directional_shadow_max_distance==Island.SHADOW_FAR,"full exploration shadow distance is restored")
	tap(KEY_O)
	tap(KEY_A)
	check(not layers.any(visible),"the companion arena also suspends ground decorations")
	tap(KEY_TAB)
	var field := start_party(Field.Kind.VERSUS,2)
	field.result = field.local.side
	g.party.tick(TICK)
	tap(KEY_ENTER)
	check(g.party.field!=field and not layers.any(visible),"multiplayer rematches keep the arena free of ground decorations")
	g.party.leave("test")
	start_party(Field.Kind.WORLD,2)
	check(layers.all(visible) and g.world.meadow[0].visible_instance_count==-1,"shared exploration restores full detail outside the arena")
	g.party.leave("test")

func check_studio_fit():
	var initial := g.preview_yaw
	var slot := g.preview_slot
	var viewport := root.get_visible_rect()
	var bounds := Rect2(viewport.get_center(),Vector2.ZERO)
	g.set_physics_process(true)
	for gear in Avatar.NAMES.size():
		tap(KEY_1+gear)
		var parts := g.hero.gear[gear].find_children("*","MeshInstance3D",true,false)
		if gear==2:
			for arm in g.hero.elbows: parts.append_array(arm.get_node("Fist").find_children("*","MeshInstance3D",true,false))
		var measured := not parts.is_empty()
		for turn in 8:
			g.preview_yaw = initial+turn*PI/4.
			await step(3)
			for mesh: MeshInstance3D in parts:
				var transform := mesh.global_transform
				var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				measured = measured and mesh.is_visible_in_tree() and not vertices.is_empty()
				for vertex in vertices: bounds = bounds.expand(g.camera.unproject_position(transform*vertex))
		check(measured,"visible preview geometry: "+Avatar.RUNNERS[g.hero.runner]+" / "+Avatar.NAMES[gear])
	g.set_physics_process(false)
	print("STUDIO ",g.hero.runner," viewport=",viewport," gear=",bounds)
	check(viewport.encloses(bounds) and bounds.has_area() and bounds.position.x>g.hud.studio_button(0).end.x,"eight gear previews clear the screen edges and controls across eight angles: "+Avatar.RUNNERS[g.hero.runner])
	g.preview_yaw = initial
	tap(KEY_1+slot)
	g._physics_process(TICK)

func check_return():
	var campaign := g.duel
	tap(KEY_8)
	button(true)
	button(false)
	campaign.tick(TICK)
	var protection := campaign.ward_remaining(g.hero.position)
	var cooldown := campaign.ward_cooldown
	check(protection>2. and cooldown>8.,"activate a personal ward before leaving the island")
	campaign.shoot(g.focus(),Vector3.FORWARD*10.,true,8.,"84ffff")
	var shot: Node3D = campaign.projectiles[0].node
	var ward: Node3D = campaign.wards[0].node
	key(KEY_D)
	tap(KEY_Q)
	key(KEY_D,false)
	var dash := g.dodge
	tap(KEY_G)
	check(not ward.visible and not shot.visible and g.duel.wards.is_empty(),"the suspended campaign is invisible and cannot protect an arena participant")
	tap(KEY_Q)
	tap(KEY_TAB)
	check(g.duel==campaign and campaign.ward_remaining(g.hero.position)==protection and campaign.ward_cooldown==cooldown,"return restores exactly the suspended ward lifetime and cooldown")
	check(not shot.is_queued_for_deletion() and shot.visible and campaign.projectiles.size()==1,"return resumes the original moving effect once")
	check(dash>0. and g.dodge==dash and g.dash_dir==Vector2.RIGHT,"return resumes the original dash rather than inheriting the arena direction")
	check(is_equal_approx(g.hero.tuck,dash*4.),"the first rendered frame after return restores the dash pose")
	tap(KEY_O)
	tap(KEY_A)
	tap(KEY_TAB)
	check(g.duel==campaign and campaign.wards.size()==1,"offline companion round preserves the same campaign effects")
	var field := start_party(Field.Kind.WORLD,2)
	check(field.roaming and g.duel.wards.is_empty(),"shared exploration has a separate effects list")
	g.party.leave()
	g.party.departed(2,true)
	g._physics_process(TICK)
	check(g.duel==campaign and campaign.wards.size()==1,"co-op return preserves personal effects")
	check(g.dodge==dash and campaign.wards.front().time==protection,"finishing a party shutdown does not also simulate a campaign tick")
	g._physics_process(TICK)
	check(g.dodge<dash and campaign.wards.front().time<protection,"the campaign resumes on the next physics tick")
	g.relocate(Island.START)
	check(campaign.wards.is_empty() and campaign.projectiles.is_empty(),"a real relocation still clears temporary effects")

func check_movement(field: Field):
	var player := field.local
	player.control(Vector2.RIGHT,Vector2.ZERO,0,Pilot.DASH)
	player.control(Vector2.LEFT,Vector2.ZERO,0,0)
	player.advance(TICK,field)
	check(player.dash_dir==Vector2.RIGHT and player.direction==Vector2.LEFT,"two controls before one server tick keep dash direction independent of current motion")
	player.place(g.world,player.home)
	player.control(Vector2.ZERO,Vector2(PI*.5,0.),0,Pilot.DASH)
	player.control(Vector2.ZERO,Vector2.ZERO,0,0)
	player.advance(TICK,field)
	check(player.dash_dir.is_equal_approx(Vector2.LEFT),"a stationary dash uses the view at the instant of the key press")
	player.place(g.world,player.home)
	player.control(Vector2.UP,Vector2.ZERO,0,Pilot.DASH)
	player.control(Vector2.LEFT,Vector2.ZERO,0,Pilot.CANCEL)
	player.advance(TICK,field)
	check(player.dodge==0. and player.stamina==100.,"cancel before the next server tick suppresses the dash")
	player.merge_edges(0,Pilot.DASH,Vector2.DOWN)
	player.advance(TICK,field)
	check(player.dash_dir==Vector2.DOWN and player.direction==Vector2.LEFT,"late action keeps its own direction without rolling back newer motion")
	player.place(g.world,player.home)
	key(KEY_D)
	tap(KEY_Q)
	key(KEY_D,false)
	key(KEY_A)
	g.party.send_input()
	player.advance(TICK,field)
	key(KEY_A,false)
	check(player.dash_dir==Vector2.RIGHT and player.direction==Vector2.LEFT,"key press direction survives multiple inputs before the next client send")

func check_defeat(field: Field):
	var player := field.local
	tap(KEY_4)
	key(KEY_W)
	button(true)
	button(true,MOUSE_BUTTON_RIGHT)
	player.protection = 0.
	field.damage(field.actors[1],player,500.)
	field.render(TICK,true)
	check(not g.fire and not g.aim and g.keys.is_empty(),"elimination releases held actions and movement on the local client")
	button(true)
	button(true,MOUSE_BUTTON_RIGHT)
	key(KEY_D)
	tap(KEY_Q)
	tap(KEY_C)
	check(not g.fire and not g.aim and g.keys.is_empty() and g.party.edges==0,"gameplay input while down cannot carry across respawn")
	tap(KEY_ESCAPE)
	check(g.mode==Game.Mode.PAUSE,"menu remains accessible during respawn")
	tap(KEY_ESCAPE)
	player.advance(Field.REBIRTH+.01,field)
	field.render(TICK,true)
	g.party.send_input()
	player.advance(TICK,field)
	check(player.hp==Pilot.LIFE and player.velocity.is_zero_approx() and player.swing==0. and player.dodge==0.,"a new life does not move or attack without fresh input")
	g.release_controls()
	key(KEY_W)
	g.party.send_input()
	player.advance(TICK,field)
	key(KEY_W,false)
	check(player.velocity.length()>0.,"movement works immediately after respawn")

func check_labels(field: Field):
	var used: Array[Rect2] = []
	var tag := Rect2(600,360,110,40)
	for index in 3: g.hud.place_label(tag,Rect2(),used,true)
	var bot := g.hud.place_label(Rect2(630,375,60,36),Rect2(),used,true)
	check(used.size()==4 and not used[0].intersects(used[1]) and not used[1].intersects(used[2]) and bot.end.y<used[2].position.y,"coincident human and bot labels find distinct rows")
	for member in field.actors:
		if member!=field.local: member.place(g.world,Arena.CENTER+Vector2(member.seat*.08,0.))
	field.render(TICK,true)
	g.hud.queue_redraw()
	await capture("labels")

func check_summary(field: Field):
	g.duel.place_ward(field.local.feet(),field.local.side)
	field.result = field.local.side
	g.party.tick(TICK)
	check(g.mode==Game.Mode.WIN,"a final packet opens the result screen immediately")
	var remaining: float = g.duel.wards.front().time
	var sends := 0
	for tick in 120:
		if g.party.until_send<=TICK: sends += 1
		g._physics_process(TICK)
	check(not g.duel.wards.is_empty() and g.duel.wards.front().time==remaining,"the result screen does not animate expiring wards")
	check(sends<=5 and sends>=1,"finished matches keep a low-rate heartbeat instead of 20 Hz snapshots")
	tap(KEY_ENTER)
	check(g.party.serial>1 and g.party.field.result<0 and g.duel.wards.is_empty(),"rematch clears the result and its frozen effects")

func check_map():
	var field := start_party(Field.Kind.WORLD,2)
	field.apply_towers(1)
	g.pin = Island.SITES[2]
	tap(KEY_M)
	await capture("atlas")
	var scale_bar := g.hud.map_scale()
	check(g.hud.map_rect().encloses(scale_bar) and is_equal_approx(scale_bar.size.x,g.hud.map_rect().size.x*1000./Island.SPAN),"1 km scale is accurate and inside the map")
	check(g.hud.map_target(g.hud.on_map(Island.START))==-1 and g.hud.map_target(g.hud.on_map(Island.SITES[0]))==0,"hover distinguishes start from the adjacent first tower")
	g.party.hosting = false
	tap(KEY_HOME)
	check(g.mode==Game.Mode.MAP and g.pin==Island.SITES[2],"without authority confirmation travel keeps the map and waypoint")
	g.party.hosting = true
	if g.mode!=Game.Mode.MAP: tap(KEY_M)
	g.party.pending_travel = 10
	g.party.travel_result(g.party.serial,10,false)
	check(g.party.pending_travel==0 and g.mode==Game.Mode.MAP and g.pin==Island.SITES[2],"authority refusal allows a retry without losing navigation")
	g.party.pending_travel = 11
	tap(KEY_M)
	tap(KEY_M)
	g.party.travel_result(g.party.serial,11,true)
	check(g.mode==Game.Mode.MAP and g.pin==Island.SITES[2],"a late acknowledgement cannot dismiss a newly opened map")
	field.local.recovery = 1.
	button(true,MOUSE_BUTTON_LEFT,g.hud.on_map(Island.SITES[0]))
	check(g.mode==Game.Mode.MAP and g.pin==Island.SITES[2],"rejected travel preserves the waypoint")
	field.local.recovery = 0.
	button(true,MOUSE_BUTTON_LEFT,g.hud.on_map(Island.SITES[0]))
	check(g.mode==Game.Mode.PLAY and not g.pin.is_finite() and field.local.pos.distance_to(Island.SITES[0])<6.,"confirmed travel dismisses the map and clears its pin")
	g.party.leave("test")

func check_transitions():
	await process_frame
	await process_frame
	var count := get_node_count()
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for cycle in 8:
		tap(KEY_G)
		tap(KEY_TAB)
		tap(KEY_O)
		tap(KEY_A)
		tap(KEY_TAB)
		start_party(Field.Kind.VERSUS,3)
		g.party.leave("test")
		await process_frame
	await process_frame
	print("CYCLES nodes=",count," -> ",get_node_count()," orphan=",orphans," -> ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(get_node_count()==count and g.party.get_child_count()==0 and g.duo.get_child_count()==0,"24 mode transitions leave no additional scene nodes")
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)<=orphans,"mode changes do not accumulate orphan nodes")
