extends Node3D

const Art = preload("res://art.gd")
var art := Art.new()
var particles: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var spark_mesh: ArrayMesh
var trail_materials := {}

func _ready():
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	for i in count:
		var dir := Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.39,1.24),rng.randf_range(-1.,1.)).normalized()
		var length := rng.randf_range(.096,.46)*force
		var spark := art.line(self,at,at+dir*length,length*.265,"fff6bb" if i%4==0 else color,3.7,"gem")
		motion(spark,rng.randf_range(.19,.62),dir*rng.randf_range(2.,8.8)*force,12.*force)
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
	for p in particles: p.node.queue_free()
	particles.clear()
	numbers.clear()

func tick(dt: float):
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
