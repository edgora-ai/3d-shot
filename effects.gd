extends Node3D

const Art = preload("res://art.gd")
const SPARK_CAPACITY = 512
const WAKE_SAMPLES = 16
var art := Art.new()
var particles: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var spark_mesh: ArrayMesh
var trail_materials := {}
var sparks := MultiMesh.new()
var spark_material := ShaderMaterial.new()
var spark_cursor := 0
var spark_clock := 0.
var spark_end := 0.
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
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	for i in 33:
		var t := i/32.
		var angle := lerpf(-1.94,1.94,t)
		var v := Vector3(sin(angle),0,-cos(angle))
		verts.append_array([v,v*(1.-.236*sin(PI*t))])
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
		var length := rng.randf_range(.096,.46)*force
		var life := rng.randf_range(.19,.62)
		var basis := art.from_y(dir).scaled_local(Vector3(.265,1.,.265)*length)
		sparks.set_instance_transform(spark_cursor,Transform3D(basis,at+dir*length*.5))
		sparks.set_instance_color(spark_cursor,gold if i%4==0 else tint)
		sparks.set_instance_custom_data(spark_cursor,Color(spark_clock,life,rng.randf_range(2.,8.8)*force,12.*force))
		spark_cursor = (spark_cursor+1)%SPARK_CAPACITY
		spark_end = maxf(spark_end,spark_clock+life)
	sparks.visible_instance_count = mini(SPARK_CAPACITY,sparks.visible_instance_count+count)
	if count>8:
		var flash := trail(art.shapes.orb,at,color)
		flash.scale = Vector3.ONE*.65*force
		motion(flash,.144,Vector3.ZERO)

func pulse(at: Vector3, color: String, size: float, normal := Vector3.UP):
	var r := trail(art.shapes.ring,at,color)
	r.basis = art.from_y(normal).scaled_local(Vector3(.24*size,minf(.86*size,3.25),.24*size))
	motion(r,.38,normal*.37,0.,4.)

func trace(a: Vector3, b: Vector3, color: String, width: float):
	if a.distance_squared_to(b)<.002: return
	var line := art.line(self,a,b,width,color,3.8,"hex")
	motion(line,.105,Vector3.ZERO)

func slash(at: Vector3, yaw: float, color: String, combo: int, reach: float):
	var n := trail(spark_mesh,at,color)
	n.rotation = Vector3(.11,yaw,.29 if combo%2==0 else -.26)
	n.scale *= reach*.69
	motion(n,.23,Vector3.UP*.91,0.,.67,-1.92 if combo%2==0 else 1.92)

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

func number(at: Vector3, value: int, color: String):
	numbers.append({"at":at,"text":str(value),"age":0.,"color":Color(color)})

func clear():
	clear_sparks()
	clear_wake()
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

func tick(dt: float, glider: Node3D = null):
	glide_wake(glider)
	if spark_end>0.:
		spark_clock += dt
		if spark_clock>=spark_end: clear_sparks()
		else: spark_material.set_shader_parameter("clock",spark_clock)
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
