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
var recoil := 0.
var hurt_react := 0.
var interact_pose := 0.
var bow_glow: MeshInstance3D
var tier2_aura: MeshInstance3D
var tier2_active := false
var anchors := [Vector2.INF,Vector2.INF]
var ankles := [Vector3.ZERO,Vector3.ZERO]
var stride_dir := Vector2.UP
var fresh := true

func _ready():
	build_runner()
	make_gear()
	equip(0)

const WEAPON_SCENES = [
	preload("res://assets/weapons/blade_plasma.glb"),
	preload("res://assets/weapons/bow_composite.glb"),
	preload("res://assets/weapons/gauntlet_volt.glb"),
	preload("res://assets/weapons/rifle_pulse.glb"),
	preload("res://assets/weapons/scatter_cannon.glb"),
	preload("res://assets/weapons/lance_rail.glb"),
	preload("res://assets/weapons/orbit_disc.glb"),
	preload("res://assets/weapons/resonance_bell.glb"),
]

func _apply_weapon_finish(root_node: Node):
	if finish <= 0: return
	var body_col := Color("344e78") if finish == 1 else Color("542834")
	var cer_col := Color("eef6ff") if finish == 1 else Color("ffebc2")
	var trim_col := Color("c8deff") if finish == 1 else Color("ffbe48")
	var glow_col := Color(INLAYS[finish])
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.mesh = mi.mesh.duplicate()
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var sm: StandardMaterial3D = m.duplicate()
			var sn := sm.resource_name.to_lower()
			if "glow" in sn:
				sm.albedo_color = glow_col
				sm.emission = glow_col
			elif "trim" in sn:
				sm.albedo_color = trim_col
			elif "ceramic" in sn:
				sm.albedo_color = cer_col
			elif "body" in sn:
				sm.albedo_color = body_col
			mi.mesh.surface_set_material(s, sm)

func make_gear():
	for i in NAMES.size():
		var item := art.node(hand)
		item.name = NAMES[i]
		if i != 2:
			var model: Node3D = WEAPON_SCENES[i].instantiate()
			const WEAPON_SCALE := [0.88, 0.82, 1.0, 0.80, 0.84, 0.70, 0.86, 0.96]
			if WEAPON_SCALE[i] != 1.0:
				model.scale = Vector3.ONE * WEAPON_SCALE[i]
			_apply_weapon_finish(model)
			item.add_child(model)
		gear.append(item)
	# Slot 2 (惊雷拳): Mount high-poly kinetic exo-gauntlets on both forearms cleanly!
	for i in 2:
		var fist := art.node(elbows[i], Vector3(0, -.302, 0))
		fist.name = "Fist"
		var model: Node3D = WEAPON_SCENES[2].instantiate()
		if i == 0: model.scale.x = -1.0
		_apply_weapon_finish(model)
		fist.add_child(model)
	# Persistent live bow-charge convergence star-ring on hand (sibling of gear[1], zero runtime allocations!)
	bow_glow = art.piece(hand, "ring", Vector3(0., 0.04, -0.58), Vector3.ONE * 0.16, "ffda62", 3.4, Vector3(PI * 0.5, 0., 0.))
	bow_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow_glow.visible = false
	# Visible golden-cyan Tier II Weapon Evolution resonance halo (activated when weapon is forged to Tier II!)
	tier2_aura = art.piece(hand, "ring", Vector3(0., 0.02, -0.18), Vector3(0.24, 0.12, 0.24), "ffe278", 3.2, Vector3(PI * 0.5, 0., 0.))
	tier2_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tier2_aura.visible = false

func set_tier2(active: bool):
	tier2_active = active
	if tier2_aura: tier2_aura.visible = active and selected != 2

func kick_recoil(amount := 0.45):
	recoil = clampf(recoil + amount, 0., 1.2)

func flinch():
	hurt_react = 1.0

func trigger_interact():
	interact_pose = 1.0

func _strike_curve(att: float) -> float:
	# Asymmetric martial-arts kinesthetics: fast windup coil (-0.34) -> explosive strike snap (+1.18) -> weighted follow-through!
	if att <= 0.001: return 0.0
	var p := clampf(1.0 - att, 0.0, 1.0)
	if p < 0.16:
		return -0.34 * sin((p / 0.16) * PI * 0.5)
	elif p < 0.46:
		var t := (p - 0.16) / 0.30
		return lerpf(-0.34, 1.18, 1.0 - pow(1.0 - t, 3.0))
	else:
		var t := (p - 0.46) / 0.54
		return 1.18 * pow(1.0 - t, 1.75)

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
	recoil = 0.
	hurt_react = 0.
	interact_pose = 0.
	pro_mocap_blend = 0.
	if bow_glow: bow_glow.visible = false
	if tier2_aura: tier2_aura.visible = tier2_active and selected != 2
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
	recoil = maxf(0., recoil - dt * 5.8)
	hurt_react = maxf(0., hurt_react - dt * 4.8)
	interact_pose = maxf(0., interact_pose - dt * 1.9)
	var i_arc := sin(PI * interact_pose)
	var h_flinch := sin(PI * hurt_react)
	if tier2_aura and tier2_aura.visible:
		tier2_aura.rotation.z = clock * 3.8
		var tp := 0.92 + 0.12 * sin(clock * 6.5)
		tier2_aura.scale = Vector3(0.24 * tp, 0.12, 0.24 * tp)
	var swing := _strike_curve(attack)
	var swing_pos := maxf(0., swing)
	var side := 1. if combo%2==0 else -1.
	var finisher := combo==2
	var ranged := selected==1 or selected>=3
	var ready := ranged and (aim or attack>0. or charge>0. or recoil>.05) and not glide
	ready_pose = lerpf(ready_pose,float(ready),quick)
	var twist := (side * (1.28 if finisher else 1.0) * swing) if not ranged else 0.
	var lunge_drop := (0.11 if finisher else 0.04) * swing_pos * float(not ranged)
	hips.position = Vector3(.031*wave,.978-.067*moving+.036*bounce+.005*breath-.16*tuck-.135*settle-.052*sprint-lunge_drop,0.)
	var portrait := float(charm.visible)
	var bank := turn*(.11+.32*wingspan)
	var lunge_lean := (0.24 if finisher else 0.11) * swing_pos * float(not ranged)
	pose(hips,Vector3(-.06*moving-.35*tuck-.38*wingspan-lunge_lean*.5,-.124*wave+.28*twist,.045*wave+bank+.042*portrait),ease)
	pose(chest,Vector3(-.12*moving-.17*sprint-.22*flight-.27*tuck-.16*settle-.51*swim-lunge_lean+recoil*.19+h_flinch*.28,.301*wave+twist*.94-.26*ready_pose+.11*portrait+i_arc*.14,-.14*turn+.05*wave-.09*portrait-h_flinch*.14),quick)
	pose(head,Vector3(-chest.rotation.x*.72+.34*wingspan+.025*breath+.046*portrait-h_flinch*.18,-chest.rotation.y*.7+.31*turn+.076*sin(clock*1.21)+.41*portrait,-.053*turn+.093*portrait),ease)
	var blink := smoothstep(0.,.086,absf(fposmod(clock+.2,3.74)-3.48))
	for eye in eyes: eye.scale.y = maxf(.067,blink)
	move_costume(dt,clock,run,flight,turn,bounce,wave,portrait)
	for i in 2:
		var s := i*2.-1.
		step_leg(i,dt,moving,sprint,cycle)
		var arm := Vector3(wave*s*.79-.166,0,s*(.135+.034*breath))
		var bend := .31+.81*moving-.086*breath
		arm = arm.lerp(Vector3(-.29+.62*wingspan,.12*s,s*(.87+1.45*wingspan)),flight)
		arm = arm.lerp(Vector3(.33+sin(clock*5.)*s,.16*s,.9*s),swim)
		arm = arm.lerp(Vector3(-.62,0,s*.35),tuck)
		if charm.visible:
			arm = Vector3(.32+.056*breath,.14,.24) if i==1 else Vector3(-.38,-.32,-.31)
			bend = 1.78+.04*breath if i==1 else .99
		elif ranged:
			var kick_pitch := recoil * (0.34 if selected in [4, 5] else 0.18)
			var raised := Vector3((1.24 if i==1 else .96)+aim_pitch*.74+kick_pitch,.32 if i==1 else -.55,0.)
			if selected==1:
				# Realistic compound-bow archery stance: right arm extends bow forward cleanly, left elbow draws string back to cheek!
				if i == 1: raised = Vector3(1.32 + aim_pitch * 0.78, 0.14, 0.04)
				else: raised = Vector3(1.18 + aim_pitch * 0.45, -0.52 - charge * 0.18, 0.28 - charge * 0.12)
			if selected>=ORBIT: raised = Vector3(1.12+.52*swing_pos+aim_pitch*.65,.12,.31) if i==1 else Vector3(.34,-.21,-.9)
			arm = arm.lerp(raised,ready_pose)
			var target_bend := (0.14 if selected == 1 else (.28 + recoil * .26)) if i == 1 else ((1.48 + charge * 0.62) if selected == 1 else .97)
			bend = lerpf(bend,target_bend,ready_pose)
		elif selected==2:
			# 3-hit Gauntlet martial combos: Left Jab (0) -> Right Cross Hook (1) -> Explosive Dual Uppercut (2)!
			var punch := swing if (finisher or i==combo%2) else -0.22 * swing_pos
			var upper := 0.55 * swing_pos if finisher else 0.0
			arm = arm.lerp(Vector3(.42+punch*1.28+upper,-s*(.24+0.18*swing_pos),s*(0.14 if finisher else 0.)),1.-flight)
			bend = lerpf(bend,clampf(1.74-1.64*maxf(0.,punch),0.14,1.95),1.-flight)
		elif i==1:
			# 3-hit Blade martial combos: Horizontal Cleave (0) -> Rising Backhand Diagonal (1) -> Overhead Heavy Finisher (2)!
			var hold := Vector3(.04+.42*wave-.29*moving,-.25,.24)
			if attack > 0.001:
				if combo == 0:
					hold = Vector3(.18 + swing * 1.15, -.42 + swing * 1.65, .36 + swing * .52)
				elif combo == 1:
					hold = Vector3(-.28 + swing * 1.72, .52 - swing * 1.48, -.18 + swing * .68)
				else:
					# Heavy Finisher: high overhead anticipation -> crushing downward diagonal cleave!
					hold = Vector3(1.55 - swing_pos * 2.15 if swing < 0.0 else .22 + swing * 1.68, -.12 + swing * 1.45, .58 - swing * .42)
			arm = arm.lerp(hold,(1.-flight)*(1.-swim)*(1.-tuck))
			bend = lerpf(bend,.18+.34*moving+(0.42 if finisher else 0.28)*swing_pos,1.-flight)
		elif i==0 and selected==0 and attack>0.001:
			# Counter-balance left arm naturally during sword swings (prevents stiff mannequin left arm!)
			var balance := Vector3(.24 - swing * .55, -.38 - swing * .42, -.38 - swing_pos * .28)
			arm = arm.lerp(balance, (1.-flight)*(1.-swim)*(1.-tuck))
			bend = lerpf(bend, 1.05 + swing_pos * .35, 1.-flight)
		# Graceful resonance hand-raise during interactions (lighting tower, greeting NPC, campfire!)
		if i == 1 and i_arc > 0.02 and attack <= 0.001 and not ranged:
			arm = arm.lerp(Vector3(1.08, 0.16, 0.22), i_arc * 0.85)
			bend = lerpf(bend, 0.62, i_arc * 0.85)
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
		wings[i].rotation = Vector3(.05*sin(clock*2.2),0.,-turn*.22)
	var blade_grip := Vector3(2.27-swing*2.15,0.,-.46-(.92 if combo!=1 else -.85)*swing) if selected==0 else Vector3(-.99,0,0)
	var grip := blade_grip
	if ranged and ready_pose>.01:
		var forearm := hips.basis*chest.basis*arms[1].basis*elbows[1].basis
		var sight := forearm.transposed()*Basis.from_euler(Vector3(aim_pitch+recoil*.24,0.,0.))
		grip = Basis.from_euler(grip).slerp(sight,ready_pose).get_euler()
	pose(hand,grip,1.-exp(-dt*32.))
	if bow_glow:
		var show_bow := selected == 1 and charge > 0.04 and not charm.visible
		bow_glow.visible = show_bow
		if show_bow:
			var ring_sc := lerpf(2.4, 0.72, charge) * (1.0 + 0.14 * sin(clock * 22.0) * float(charge >= 0.92))
			bow_glow.scale = Vector3.ONE * ring_sc
			bow_glow.rotation.z = clock * (4.0 + charge * 12.0)
	if selected==ORBIT:
		gear[ORBIT].position = Vector3(.126,.083,-.428-.16*swing_pos)
		gear[ORBIT].rotation.z += dt*(1.76+attack*16.)
	elif selected==BELL:
		gear[BELL].rotation.z = .18*sin(clock*3.6)+.74*sin(attack*TAU)
	hand.visible = not charm.visible and wingspan<.28 and swim<.31
	if charm.visible:
		charm.position = to_local(hand.global_position)+Vector3.UP*(.225+.019*sin(clock*3.2))
		charm.rotation = Vector3(.14*sin(clock*2.),clock*1.82,.21)
	rig.sync()
	# Smooth blended Mixamo mocap during grounded traversal; zero-snap transition to procedural combat/glide/dodge/interact!
	var use_mocap := flight<.08 and swim<.08 and tuck<.08 and attack<=.01 and ready_pose<.05 and interact_pose<.05 and hurt_react<.05 and not charm.visible and not fresh
	sync_pro_rig(pace, use_mocap, dt, not charm.visible)
	fresh = false
