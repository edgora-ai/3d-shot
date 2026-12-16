extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
const RED = "fa4222"
const BLACK = "192239"
const GLASS = "215071"
const PAINTS = [RED,"28b6cb","ffd433","ffefc8"]
const BOOST_GLOW = Color("64edff")
const BRAKE_GLOW = Color("ff3824")
const BOOST_RESUME = 18.
var art := Art.new()
var body: Node3D
var wheels: Array[Node3D] = []
var jets: Array[Node3D] = []
var shadow: Node3D
var speed := 0.
var steering := 0.
var slip := 0.
var yaw := 0.
var boost_recovering := false
var juice := 100.:
	set(value):
		juice = clampf(value,0.,100.)
		if juice<=0.: boost_recovering = true
		elif juice>=BOOST_RESUME: boost_recovering = false
var boosting := false
var drifting := false
var braking := false
var brake_light: MeshInstance3D
var wake := 0.
var color_index := 0
var lights := SpotLight3D.new()
var flare := OmniLight3D.new()
var panels: Node3D

func _ready():
	art.outline = true
	body = art.node(self)
	panels = art.node(body)
	var hull := art.loft(panels,[[-2.41,.81,.12,-.43],[-2.12,1.12,.225,-.48],[-1.61,1.19,.33,-.546],[-.68,1.12,.34,-.59],[.46,1.10,.36,-.568],[1.51,1.23,.39,-.587],[2.14,1.15,.37,-.589],[2.26,1.02,.29,-.57]],Color.WHITE,10)
	hull.rotation.x = PI*.5
	var glass := art.loft(body,[[-1.24,.74,.115,-.81],[-.22,.856,.269,-1.036],[.47,.862,.313,-1.029],[1.52,.886,.128,-.9]],GLASS,10)
	glass.rotation.x = PI*.5
	art.piece(panels,"orb",Vector3(0,1.284,.215),Vector3(1.65,.172,1.43),Color.WHITE)
	art.piece(body,"box",Vector3(0,.307,0),Vector3(1.98,.24,4.35),BLACK)
	art.piece(body,"box",Vector3(0,.506,2.207),Vector3(1.91,.44,.18),BLACK)
	art.piece(body,"box",Vector3(0,.7,2.306),Vector3(1.83,.041,.018),"ff190b",2.13)
	art.piece(body,"box",Vector3(0,.532,2.316),Vector3(.57,.17,.026),"ffe5aa")
	art.piece(body,"box",Vector3(0,.922,1.89),Vector3(1.58,.084,.417),BLACK)
	art.piece(body,"box",Vector3(0,.344,-2.373),Vector3(1.93,.14,.24),BLACK)
	for side in [-1.,1.]:
		art.line(panels,Vector3(.853*side,.826,1.7),Vector3(.654*side,1.256,.31),.135,Color.WHITE)
		art.line(panels,Vector3(.875*side,.784,-1.097),Vector3(.675*side,1.25,-.174),.079,Color.WHITE)
		art.piece(panels,"box",Vector3(.65*side,1.034,1.923),Vector3(.095,.35,.176),Color.WHITE)
		art.piece(panels,"box",Vector3(.929*side,.612,0.),Vector3(.25,.421,2.06),Color.WHITE)
		art.piece(panels,"box",Vector3(1.006*side,.986,-.479),Vector3(.315,.125,.19),Color.WHITE)
		art.piece(body,"box",Vector3(.677*side,.666,-2.099),Vector3(.642,.095,.143),"ceffff",2.6,Vector3(0,side*-.177,0))
		art.piece(body,"box",Vector3(.68*side,.744,2.274),Vector3(.58,.118,.082),"ff200e",1.73)
		art.piece(body,"box",Vector3(1.044*side,.329,0),Vector3(.099,.112,2.63),BLACK)
		art.piece(body,"box",Vector3(1.07*side,.384,0),Vector3(.043,.053,1.87),"59e5f4",1.14)
		art.piece(body,"tube",Vector3(.73*side,.342,2.284),Vector3(.25,.27,.25),"394259",0.,Vector3(PI*.5,0,0))
		for z in [-1.46,1.5]:
			var wheel := art.node(body,Vector3(1.004*side,.409,z))
			wheels.append(wheel)
			art.piece(wheel,"tube",Vector3.ZERO,Vector3(.839,.32,.839),"151827",0.,Vector3(0,0,PI*.5))
			art.piece(wheel,"tube",Vector3(side*.179,0,0),Vector3(.545,.043,.545),"516177",0.,Vector3(0,0,PI*.5))
			for i in 5: art.piece(wheel,"box",Vector3(side*.2,0,0),Vector3(.029,.529,.042),"ffc67c",0.,Vector3(PI*i/5.,0,0))
			art.piece(wheel,"tube",Vector3(side*.224,0,0),Vector3(.166,.05,.166),"202331",0.,Vector3(0,0,PI*.5))
			art.fuse(wheel)
	art.piece(panels,"box",Vector3(0,1.21,1.894),Vector3(2.255,.098,.367),Color.WHITE)
	art.piece(body,"box",Vector3(0,1.167,1.901),Vector3(2.32,.068,.39),BLACK)
	art.fuse(panels)
	art.fuse(body)
	apply_paint()
	brake_light = art.piece(body,"box",Vector3(0,.78,2.28),Vector3(.83,.062,.042),"ff2511",4.6)
	brake_light.visible = false
	for side in [-1.,1.]:
		jets.append(art.piece(body,"cone",Vector3(.73*side,.342,2.854),Vector3(.224,1.,.224),"30eaff",4.7,Vector3(PI*.5,0,0)))
	body.add_child(lights)
	lights.position = Vector3(0,.94,-1.98)
	lights.rotation.x = -.18
	lights.spot_angle = 32.
	lights.spot_range = 29.
	lights.spot_attenuation = .63
	lights.spot_angle_attenuation = .72
	lights.light_color = Color("e0f9ff")
	lights.light_energy = 0.
	body.add_child(flare)
	flare.position = Vector3(0.,.35,2.59)
	flare.omni_range = 4.52
	flare.light_color = BOOST_GLOW
	flare.light_energy = 0.
	shadow = art.blob(self,Vector2(4.15,7.05),true)
	shadow.position.y = .072
	for jet in jets: jet.visible = false

func illumination(day: float):
	lights.light_energy = (1.-day)*3.76
	flare.light_color = BRAKE_GLOW if braking else BOOST_GLOW
	flare.light_energy = (1.-day)*1.84 if braking else (2.25 if boosting else 0.)

func apply_paint():
	for panel: MeshInstance3D in panels.get_children(): panel.material_override = art.paint(PAINTS[color_index],0.,"lacquer")

func repaint():
	color_index = (color_index+1)%PAINTS.size()
	apply_paint()

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func park(world: Island, p: Vector2, facing: float):
	yaw = facing
	speed = 0.
	steering = 0.
	slip = 0.
	boosting = false
	drifting = false
	braking = false
	brake_light.visible = false
	body.rotation.z = 0.
	for wheel in wheels: wheel.rotation.y = 0.
	for jet in jets: jet.visible = false
	position = world.point(p,.045)
	align_body(world,1.)
	reset_physics_interpolation()

func align_body(world: Island, weight: float):
	var normal := world.slope(flat())
	var right := Vector3.FORWARD.rotated(Vector3.UP,yaw).cross(normal).normalized()
	var desired := Basis(right,normal,right.cross(normal))
	basis = basis.slerp(desired,weight).orthonormalized()

func drive(dt: float, throttle: float, steer: float, brake: bool, boost: bool, world: Island) -> float:
	var crash := 0.
	var paved := world.road_distance(flat())<8.
	braking = brake or speed*throttle<0.
	brake_light.visible = braking
	boosting = boost and throttle>0. and speed>=0. and not boost_recovering and not brake
	drifting = brake and absf(speed)>10. and absf(steer)>.01
	var limit := 55. if paved else 32.
	if boosting: limit *= 1.42
	juice += dt*(-28. if boosting else (19. if drifting else 8.5))
	var acceleration := 19. if paved else 14.
	if boosting: acceleration += 24.
	if speed*throttle<0.: acceleration = 39.
	if brake: speed = move_toward(speed,0.,dt*(14. if drifting else 43.))
	elif throttle==0.: speed = move_toward(speed,0.,dt*(4.6+absf(speed)*.056))
	else: speed = move_toward(speed,throttle*(limit if throttle>0. else 15.),dt*acceleration)
	var rate := lerpf(16.,7.8,smoothstep(12.,60.,absf(speed)))
	if drifting: rate = 21.
	if steer==0. or steer*steering<0.: rate = 26.
	steering = move_toward(steering,steer,rate*dt)
	var turn := -steering*signf(speed)*minf(1.,absf(speed)*.18)*(2.26 if drifting else lerpf(1.87,.88,absf(speed)/78.))
	yaw += turn*dt
	slip = lerpf(slip,-turn*(.29 if drifting else .073),1.-exp(-dt*(5.2 if drifting else 8.5)))
	var dir := Vector2.UP.rotated(-yaw-slip)
	var start := flat()
	var next := world.slide(start,dir*speed*dt,position.y+.24,1.15)
	if world.height(next)<Island.SEA-.3:
		next = start
		crash = absf(speed)
		speed = -signf(speed)*4.
	elif next.distance_to(start)<absf(speed)*dt*.58:
		crash = absf(speed)
		speed *= -.19
	position = world.point(next,.052)
	align_body(world,1.-exp(-dt*22.))
	body.rotation.z = lerpf(body.rotation.z,-.045*turn,1.-exp(-dt*9.))
	for i in wheels.size():
		wheels[i].rotation.x -= dt*speed/.419
		if i%2==0: wheels[i].rotation.y = -steering*.37
	for jet in jets:
		jet.visible = boosting
		jet.scale.y = 1.+.47*sin(world.time*55.)
	return crash
