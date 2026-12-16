extends "res://windrunner.gd"

const ORBIT = 6
const BELL = 7
const FINISHES = ["原铸","月白","流金"]
const INLAYS = ["67fff1","81caff","ffbd50"]
var finish := 0
const NAMES = ["流岚刀", "星弦弓", "惊雷拳", "脉冲连铳", "霞光散射器", "极昼光矛", "引星轮", "潮生铃"]
const TYPES = ["长刃", "蓄力", "格斗", "连发", "扩散", "聚能", "星链 · 最多三体", "结界 · 圈内免伤"]
const COLORS = ["57fcff","ffda62","79fff0","45deff","ff8141","c79aff","ffadcf","73ffbd"]
var gear: Array[Node3D] = []
var selected := 0
var terrain: Node
var motion := Vector2.ZERO
var rise := 0.
var swimming := false
var landing := 0.
var phase := 0.
var clock := 0.
var pace := 0.
var flight := 0.
var wingspan := 0.
var tuck := 0.
var turn := 0.
var previous_yaw := 0.
var settle := 0.
var swim := 0.
var ready_pose := 0.
var aim_pitch := 0.
var anchors := [Vector2.INF,Vector2.INF]
var ankles := [Vector3.ZERO,Vector3.ZERO]
var stride_dir := Vector2.UP
var fresh := true

func _ready():
	build_runner()
	make_gear()
	equip(0)

func make_gear():
	if finish>0:
		art.palette = {GOLD:"cbdcfb" if finish==1 else "ffbc4d",JADE:"385e99" if finish==1 else "a23847",
			NAVY:"466bb4" if finish==1 else "482638",IVORY:"efffff" if finish==1 else "fff0a7",AURA:INLAYS[finish]}
		for tint in COLORS: art.palette[tint] = INLAYS[finish]
	for item_name in NAMES:
		var item := art.node(hand)
		item.name = item_name
		gear.append(item)
	var blade := gear[0]
	art.line(blade,Vector3.UP*-.26,Vector3.UP*.19,.058,"593b3c")
	art.piece(blade,"box",Vector3(0,.146,0),Vector3(.087,.059,.31),GOLD)
	art.loft(blade,[[.164,.027,.079],[.886,.013,.052,-.017],[1.157,.003,.004,-.126]],IVORY,6,.27)
	art.line(blade,Vector3(0,.17,-.074),Vector3(0,1.15,-.126),.023,AURA,2.35)
	art.piece(blade,"gem",Vector3.UP*.176,Vector3(.11,.17,.11),AURA,1.)
	var bow := gear[1]
	for s in [-1.,1.]:
		var a := Vector3(0,.414*s,-.15)
		var b := Vector3(0,.782*s,.127)
		art.line(bow,Vector3.ZERO,a,.074,GOLD,0.,"hex")
		art.line(bow,a,b,.068,JADE,0.,"cone")
		art.line(bow,b,Vector3.BACK*.22,.009,"fff3af",2.)
		art.line(bow,a,b+Vector3(0,.114*s,0),.029,"ffd253",2.3)
	art.line(bow,Vector3(0,0,.32),Vector3(0,0,-.81),.021,"fff698",2.)
	for i in 2:
		var fist := art.node(elbows[i],Vector3(0,-.302,0))
		art.piece(fist,"ring",Vector3.ZERO,Vector3(.21,.37,.21),AURA,1.95)
		art.piece(fist,"hex",Vector3(0,-.044,0),Vector3(.181,.16,.181),JADE)
		if finish>0: art.piece(fist,"gem",Vector3((i*2.-1.)*.091,-.05,0),Vector3(.048,.12,.073),AURA,1.4)
		art.fuse(fist)
		fist.name = "Fist"
	for i in range(3,6):
		var n := gear[i]
		var color: String = COLORS[i]
		var l: float = [.77,.58,1.2][i-3]
		art.piece(n,"box",Vector3(0,.066,-.091),Vector3(.153,.198,.47),NAVY)
		art.piece(n,"hex",Vector3(0,.098,-l*.56),Vector3(.172,.82*l,.172),IVORY,0.,Vector3(PI*.5,0.,0.))
		for s in [-1.,1.]:
			art.piece(n,"box",Vector3(s*.088,.13,-.47*l),Vector3(.039,.095,.73*l),color,1.61)
			if i==4: art.piece(n,"cone",Vector3(.133*s,.14,-.46),Vector3(.146,.41,.146),GOLD,0.,Vector3(-PI*.5,0.,0.))
		for j in 3:
			art.piece(n,"ring",Vector3(0,.094,-l+j*.075),Vector3(.22,.51,.22),color,1.92,Vector3(PI*.5,0.,0.))
		if i==5: art.piece(n,"gem",Vector3(0,.246,-.31),Vector3(.148,.162,.46),color,1.6)
	var wheel := gear[ORBIT]
	for ring in 2:
		var diameter := .54-ring*.18
		art.piece(wheel,"ring",Vector3.ZERO,Vector3(diameter,.74,diameter),GOLD if ring==0 else COLORS[ORBIT],.89,Vector3(PI*.5,0,0))
	for spoke in 6:
		var angle := TAU*spoke/6.
		var ray := Vector3(sin(angle),cos(angle),0)
		art.line(wheel,ray*.166,ray*(.39 if spoke%2==0 else .309),.087,IVORY,0.,"gem")
		art.piece(wheel,"gem",ray*.263,Vector3.ONE*.083,COLORS[ORBIT],2.)
	art.piece(wheel,"gem",Vector3.ZERO,Vector3(.126,.263,.126),COLORS[ORBIT],1.65)
	var bell := gear[BELL]
	art.piece(bell,"ring",Vector3.UP*.025,Vector3(.186,.52,.186),GOLD,.3,Vector3(PI*.5,0,0))
	art.loft(bell,[[-.294,.178,.178],[-.22,.124,.124],[-.109,.098,.098],[-.052,.043,.043]],JADE,12)
	for height in [-.29,-.246,-.09]:
		var width := .365 if height<-.28 else (.29 if height<-.2 else .19)
		art.piece(bell,"hex",Vector3.UP*height,Vector3(width,.024,width),GOLD,.33)
	art.piece(bell,"gem",Vector3.DOWN*.337,Vector3(.12,.216,.12),COLORS[BELL],1.74)
	for petal in 6:
		var angle := TAU*petal/6.
		art.piece(bell,"gem",Vector3(sin(angle)*.117,-.188,cos(angle)*.117),Vector3(.045,.119,.045),COLORS[BELL],1.24)
	for item in gear:
		if finish>0 and item!=gear[2]:
			var inlay := Vector3(0.,.096,-.16) if item in [gear[3],gear[4],gear[5]] else Vector3.UP*.061
			for side in [-1.,1.]:
				var tip := inlay+Vector3(side*.119,.073,.035)
				art.line(item,inlay,tip,.047,GOLD,.22,"gem")
				art.piece(item,"gem",tip,Vector3(.043,.069,.05),AURA,1.51)
		art.fuse(item)
	art.palette.clear()

func equip(id: int):
	selected = id
	for i in gear.size(): gear[i].visible = i==id
	for arm in elbows: arm.get_node("Fist").visible = id==2
	back.visible = id!=0

func reset_pose():
	charm.visible = false
	back.visible = selected!=0
	hand.visible = true
	for wing_node in wings: wing_node.visible = false
	anchors.fill(Vector2.INF)
	motion = Vector2.ZERO
	stride_dir = Vector2.UP
	rise = 0.
	landing = 0.
	phase = 0.
	pace = 0.
	flight = 0.
	wingspan = 0.
	tuck = 0.
	turn = 0.
	settle = 0.
	swimming = false
	swim = 0.
	ready_pose = 0.
	fresh = true

func pose(joint: Node3D, angles: Vector3, weight: float):
	var target := Quaternion.from_euler(angles)
	joint.quaternion = target if fresh else joint.quaternion.slerp(target,weight)

func solve_leg(i: int, to_ankle: Vector3, foot_angles: Vector3):
	var delta := hips.transform.affine_inverse()*to_ankle-legs[i].position
	var length := clampf(delta.length(),.16,THIGH+SHIN-.001)
	var down := delta.normalized()
	var across := down.cross(Vector3.FORWARD).normalized()
	var bend := across.cross(down)
	var reach := (THIGH*THIGH+length*length-SHIN*SHIN)/(2.*length)
	var knee := down*reach+bend*sqrt(maxf(0.,THIGH*THIGH-reach*reach))
	var up := -knee.normalized()
	legs[i].basis = Basis(across,up,across.cross(up)).orthonormalized()
	knees[i].rotation.x = -acos(clampf((length*length-THIGH*THIGH-SHIN*SHIN)/(2.*THIGH*SHIN),-1.,1.))
	var lower := hips.basis*legs[i].basis*knees[i].basis
	feet[i].basis = lower.transposed()*Basis.from_euler(foot_angles)

func step_leg(i: int, dt: float, run: float, sprint: float, cycle: float):
	var side := i*2.-1.
	var t := fposmod(phase+i*.5,1.)
	var sweep := .58+.17*run+.16*sprint
	var duty := minf(.48,sweep/cycle)
	var swing := clampf((t-duty)/(1.-duty),0.,1.)
	var reach := .5-t/duty if t<duty else smoothstep(0.,1.,swing)-.5
	# Match the ground-relative foot speed at toe-off and touchdown.
	reach += ((1.-swing)*pow(swing,9.)-swing*pow(1.-swing,9.))*(1.-duty)/duty
	var lift := sin(PI*swing)*(.24+.18*sprint)*(1.32-.66*swing)*run
	lift *= smoothstep(0.,.13,minf(swing,1.-swing))
	var step := Vector2(side*(.133-.028*run),side*.074*(1.-run))+stride_dir*(reach*sweep*run)
	var here := Vector2(position.x,position.z)
	var plant := here+step.rotated(-rotation.y)
	if t<duty and run>.65 and flight<.05 and tuck<.1:
		if not anchors[i].is_finite() or anchors[i].distance_to(plant)>.16: anchors[i] = plant
		plant = anchors[i]
		step = (plant-here).rotated(rotation.y)
	else: anchors[i] = Vector2.INF
	var terrain_offset := 0.
	var tilt := Vector3.ZERO
	if terrain!=null and flight<.97:
		var floor_y: float = terrain.footing(plant,.072)
		var diff := floor_y-position.y
		if absf(diff)<.41:
			terrain_offset = clampf(diff,-.155,.25)
			if absf(floor_y-terrain.height(plant))<.05:
				var normal: Vector3 = terrain.slope(plant).rotated(Vector3.UP,-rotation.y)
				tilt = Vector3(clampf(normal.z,-.45,.45),0,clampf(-normal.x,-.38,.38))
	var goal := Vector3(step.x,SOLE+terrain_offset+lift,step.y)
	var flying := Vector3(.134*side,.332-.139*side+clampf(rise*.012,-.078,.116),.076+side*.244)
	flying = flying.lerp(Vector3(.155*side,.218+side*.057,.31+.082*side),wingspan)
	goal = goal.lerp(flying,flight)
	goal = goal.lerp(Vector3(.19*side,.12+.06*side,.31*side),tuck)
	goal = goal.lerp(Vector3(.13*side,.37+.12*sin(clock*7.)*side,.45),swim)
	var contact := 1. if t<duty else smoothstep(.61,.98,swing)
	var lock := contact*smoothstep(.66,.97,run)*(1.-flight)*(1.-tuck)*(1.-swim)
	var blend := 1. if fresh else 1.-exp(-dt*40.)*(1.-lock)
	ankles[i] = ankles[i].lerp(goal,blend)
	var toes := Vector3(-lift*1.62-.67*flight,-side*.09,0.)
	solve_leg(i,ankles[i],tilt*(1.-flight)+toes)

func animate(dt: float, speed: float, air: bool, glide: bool, aim: bool, attack: float, combo: int, dodge: float, charge: float):
	clock += dt
	var ease := 1. if fresh else 1.-exp(-dt*14.)
	var quick := 1. if fresh else 1.-exp(-dt*23.)
	var delta_yaw := 0. if fresh else wrapf(rotation.y-previous_yaw,-PI,PI)
	previous_yaw = rotation.y
	turn = lerpf(turn,clampf(delta_yaw/(dt*6.),-1.,1.),ease)
	flight = lerpf(flight,float(air and not swimming),quick)
	wingspan = lerpf(wingspan,float(glide),ease)
	tuck = lerpf(tuck,dodge,quick)
	swim = lerpf(swim,float(swimming),ease)
	settle = lerpf(settle,maxf(landing,clampf((pace-speed)*.07,0.,.5)),quick)
	landing = maxf(0.,landing-dt*5.4)
	pace = lerpf(pace,minf(speed,12.),ease)
	var run := smoothstep(.05,5.8,pace)
	var sprint := smoothstep(6.5,11.8,pace)
	var cycle := 1.52+minf(pace,6.76)*.296+sprint*1.33
	if speed>.05:
		stride_dir = stride_dir.lerp(motion.normalized().rotated(rotation.y),quick)
		phase = fposmod(phase+minf(speed,12.)*dt/cycle*(1.-flight)*(1.-tuck),1.)
	var moving := run*(1.-flight)*(1.-swim)
	var wave := cos(TAU*phase+.47)*moving
	var bounce := -cos(TAU*phase*2.-1.43)*moving
	var breath := sin(clock*2.64)
	var swing := sin(PI*attack)
	var side := 1. if combo%2==0 else -1.
	var ranged := selected==1 or selected>=3
	var ready := ranged and (aim or attack>0. or charge>0.) and not glide
	ready_pose = lerpf(ready_pose,float(ready),quick)
	var twist := side*swing if not ranged else 0.
	hips.position = Vector3(.031*wave,.978-.067*moving+.036*bounce+.005*breath-.16*tuck-.135*settle-.052*sprint,0.)
	var portrait := float(charm.visible)
	var bank := turn*(.11+.32*wingspan)
	pose(hips,Vector3(-.06*moving-.35*tuck,-.124*wave+.21*twist,.045*wave+bank+.042*portrait),ease)
	pose(chest,Vector3(-.12*moving-.17*sprint-.22*flight-.27*tuck-.16*settle-.51*swim,.301*wave+twist*.83-.26*ready_pose+.11*portrait,-.14*turn+.05*wave-.09*portrait),quick)
	pose(head,Vector3(-chest.rotation.x*.72+.025*breath+.046*portrait,-chest.rotation.y*.7+.31*turn+.076*sin(clock*1.21)+.41*portrait,-.053*turn+.093*portrait),ease)
	var blink := smoothstep(0.,.086,absf(fposmod(clock+.2,3.74)-3.48))
	for eye in eyes: eye.scale.y = maxf(.067,blink)
	move_costume(dt,clock,run,flight,turn,bounce,wave,portrait)
	for i in 2:
		var s := i*2.-1.
		step_leg(i,dt,moving,sprint,cycle)
		var arm := Vector3(wave*s*.79-.166,0,s*(.135+.034*breath))
		var bend := .31+.81*moving-.086*breath
		arm = arm.lerp(Vector3(-.29,.12*s,s*(.87+.69*wingspan)),flight)
		arm = arm.lerp(Vector3(.33+sin(clock*5.)*s,.16*s,.9*s),swim)
		arm = arm.lerp(Vector3(-.62,0,s*.35),tuck)
		if charm.visible:
			arm = Vector3(.32+.056*breath,.14,.24) if i==1 else Vector3(-.38,-.32,-.31)
			bend = 1.78+.04*breath if i==1 else .99
		elif ranged:
			var raised := Vector3((1.24 if i==1 else .96)+aim_pitch*.74,.32 if i==1 else -.55,0.)
			if selected==1 and i==0: raised = Vector3(1.,.8,-.8-charge*.55)
			if selected>=ORBIT: raised = Vector3(1.12+.46*swing+aim_pitch*.65,.12,.31) if i==1 else Vector3(.34,-.21,-.9)
			arm = arm.lerp(raised,ready_pose)
			bend = lerpf(bend,.28 if i==1 else .97,ready_pose)
		elif selected==2:
			var punch := swing if i==combo%2 else 0.
			arm = arm.lerp(Vector3(.38+punch*1.19,-s*.22,0.),1.-flight)
			bend = lerpf(bend,1.72-1.67*punch,1.-flight)
		elif i==1:
			var hold := Vector3(.04+.42*wave-.29*moving+swing*1.37,-.25+twist*1.42,.24+swing*.46)
			arm = arm.lerp(hold,(1.-flight)*(1.-swim)*(1.-tuck))
			bend = lerpf(bend,.165+.34*moving+.32*swing,1.-flight)
		pose(arms[i],arm,quick)
		pose(elbows[i],Vector3(bend,0,0),quick)
		var closed := (i==1 or selected==2 or ready) and not charm.visible and not glide and not swimming
		pose(fingers[i],Vector3(0,0,-s*(1.07 if closed else .16+.22*moving)),quick)
		for digit in fingers[i].get_children():
			var spread := digit.get_index()-1.5
			digit.rotation.x = spread*(.023 if closed else .108)
			digit.rotation.z = -s*(.18+.061*spread if closed else .067*sin(clock*2.+spread))
		pose(hems[i],Vector3(-.15-.46*run-.18*flight-.14*sin(clock*5.+i)+wave*.17*s,turn*.37,.084*s),ease)
		wings[i].visible = glide or wingspan>.055
		wings[i].scale = Vector3.ONE*maxf(.01,smoothstep(0.,.91,wingspan))
		wings[i].rotation = Vector3(.085*sin(clock*2.8),s*(wingspan-1.)*1.24,s*sin(clock*3.)*.087)
	var grip := Vector3(2.27-swing*2.03,0.,-.46-.8*swing) if selected==0 else Vector3(-.99,0,0)
	if ranged and ready_pose>.01:
		var forearm := hips.basis*chest.basis*arms[1].basis*elbows[1].basis
		var sight := forearm.transposed()*Basis.from_euler(Vector3(aim_pitch,0.,0.))
		grip = Basis.from_euler(grip).slerp(sight,ready_pose).get_euler()
	pose(hand,grip,1.-exp(-dt*32.))
	if selected==ORBIT:
		gear[ORBIT].position = Vector3(.126,.083,-.428-.13*swing)
		gear[ORBIT].rotation.z += dt*(1.76+attack*14.)
	elif selected==BELL:
		gear[BELL].rotation.z = .18*sin(clock*3.6)+.67*sin(attack*TAU)
	hand.visible = not charm.visible and wingspan<.28 and swim<.31
	if charm.visible:
		charm.position = to_local(hand.global_position)+Vector3.UP*(.225+.019*sin(clock*3.2))
		charm.rotation = Vector3(.14*sin(clock*2.),clock*1.82,.21)
	rig.sync()
	fresh = false
