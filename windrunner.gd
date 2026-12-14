extends Node3D

const Art = preload("res://art.gd")
const Rig = preload("res://runner_rig.gd")
const NAVY = "192544"
const BOOT = "30233c"
const GOLD = "ffbd56"
const IVORY = "fff4d6"
const JADE = "10968e"
const TEAL = "24ccbe"
const SILK = "fb4422"
const HAIR = "262143"
const INDIGO = "423972"
const SKIN = "ffc49d"
const AURA = "67fff1"
const THIGH = .461
const SHIN = .45
const SOLE = .095
var art := Art.new()
var rig := Rig.new()
var hips: Node3D
var chest: Node3D
var head: Node3D
var tail: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var feet: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var eyes: Array[Node3D] = []
var hems: Array[Node3D] = []
var scarves: Array[ShaderMaterial] = []
var wings: Array[Node3D] = []
var back: Node3D
var hand: Node3D
var charm: Node3D

func build_runner():
	art.outline = true
	add_child(rig)
	hips = art.node(self,Vector3.UP*.978)
	chest = art.node(hips,Vector3.UP*.102)
	head = art.node(chest,Vector3(0,.617,-.018))
	for joint in [hips,chest,head]: rig.joint(joint)
	for s in [-1.,1.]:
		var leg := art.node(hips,Vector3(.095*s,0,0))
		var knee := art.node(leg,Vector3.DOWN*THIGH)
		var foot := art.node(knee,Vector3.DOWN*SHIN)
		var arm := art.node(chest,Vector3(.20*s,.367,0))
		var elbow := art.node(arm,Vector3.DOWN*.292)
		legs.append(leg)
		knees.append(knee)
		feet.append(foot)
		arms.append(arm)
		elbows.append(elbow)
		for joint in [leg,knee,foot,arm,elbow]: rig.joint(joint)
	rig.reset_bone_poses()
	rig.dress(art.loft(rig,[[-.104,.173,.135,.015],[-.055,.181,.14,.01],[.018,.148,.111],[.066,.139,.10],[.106,.13,.095],[.157,.13,.092],[.23,.152,.11],[.358,.195,.135,-.017],[.429,.211,.115,-.015],[.462,.186,.099],[.498,.092,.069]],NAVY,20),hips,chest,.095)
	art.loft(chest,[[.018,.151,.109],[.124,.157,.123],[.259,.205,.149,-.015],[.334,.209,.132,-.013],[.403,.119,.094]],JADE,24)
	var edge := [.276,.221,.163,-.014,0.,.093]
	var braid := [.291,.224,.168,-.014,0.,.093]
	var seam := [.331,.227,.175,-.014,0.,.076]
	art.loft(chest,[edge,braid],GOLD,32,.14)
	art.loft(chest,[braid,seam],IVORY,32)
	art.loft(chest,[seam,[.361,.216,.175,-.009,0.,.041],[.391,.187,.155],[.422,.128,.116]],TEAL,32)
	art.piece(chest,"tube",Vector3(0,.42,0),Vector3(.13,.19,.132),SKIN)
	art.loft(hips,[[-.137,.232,.162,.025],[-.068,.203,.15,.012],[.026,.154,.12]],JADE,20)
	art.loft(hips,[[-.143,.236,.167,.025],[-.128,.231,.166,.025]],GOLD,20)
	art.loft(hips,[[-.012,.178,.143],[.052,.159,.123],[.089,.165,.128]],BOOT,20)
	art.loft(hips,[[.056,.164,.126],[.074,.167,.129]],GOLD,20)
	art.piece(hips,"gem",Vector3(0,.028,-.144),Vector3(.126,.134,.05),GOLD)
	art.piece(hips,"gem",Vector3(0,.03,-.169),Vector3(.065,.073,.022),TEAL,.45)
	art.piece(hips,"box",Vector3(-.183,.006,.034),Vector3(.084,.158,.15),"743f36",0.,Vector3(.14,0,-.18))
	art.piece(hips,"box",Vector3(-.218,.026,.034),Vector3(.029,.061,.151),"ad5d38")
	for i in 2:
		var s := 2.*i-1.
		legwear(i,s)
		sleeve(i,s)
		wing(s)
		scarf(s)
		var hem := art.node(hips,Vector3(.133*s,.04,.092))
		hems.append(hem)
		var l := .56 if i==0 else .44
		art.loft(hem,[[-l,.006,.006,.106,.092*s],[-l+.145,.117,.043,.093,.035*s],[-.17,.133,.072,.053],[-.04,.08,.046],[.02,.045,.03]],JADE,12)
		art.loft(hem,[[-l,.005,.01,.115,.092*s],[-l+.103,.088,.041,.107,.052*s],[-l+.125,.098,.042,.098,.047*s]],GOLD,12)
		art.line(hem,Vector3(.05*s,-.12,.105),Vector3(.073*s,-l+.157,.151),.059,TEAL,.32,"gem")
		art.fuse(hem)
		art.line(chest,Vector3(.167*s,.338,.116),Vector3(.083*s,-.006,.117),.04,BOOT,0.,"box")
		art.line(chest,Vector3(s*.101,.181,-.118),Vector3(.044*s,.061,-.113),.016,TEAL,.24,"gem")
		for j in 3:
			var root := Vector3(.018*s,.31-.014*j,-.199)
			art.line(chest,root,Vector3(s*(.157-j*.032),.382-.036*j,-.123-j*.023),.029,IVORY if j==1 else GOLD,.23,"gem")
	art.loft(chest,[[.381,.148,.144,-.011,0.,.038],[.415,.201,.189,0.,0.,.033],[.443,.181,.175],[.469,.115,.107]],"bf2425",24)
	art.loft(chest,[[.409,.195,.18,-.003,0.,.014],[.426,.203,.189,-.004,0.,.017],[.443,.185,.18,0.],[.47,.115,.12]],SILK,24)
	art.loft(chest,[[.443,.171,.174],[.46,.17,.168],[.48,.139,.132]],"ff6b31",24)
	art.piece(chest,"gem",Vector3(0,.323,-.196),Vector3(.107,.156,.041),GOLD,.21)
	art.piece(chest,"gem",Vector3(0,.327,-.217),Vector3(.068,.108,.024),NAVY)
	art.piece(chest,"gem",Vector3(0,.327,-.226),Vector3(.051,.087,.028),AURA,.82)
	art.line(chest,Vector3(0,.247,-.18),Vector3(0,.12,-.131),.028,GOLD,.17,"gem")
	var badge := art.node(chest,Vector3(0,.23,.153))
	art.piece(badge,"orb",Vector3.ZERO,Vector3(.219,.235,.07),NAVY)
	art.piece(badge,"ring",Vector3(0,0,.022),Vector3(.218,.36,.218),GOLD,.32,Vector3(PI*.5,0,0))
	for side in [-1.,1.]:
		for i in 3:
			var root := Vector3(side*.031,.003-.032*i,.045)
			var tip := Vector3(side*(.228-.043*i),.123-.066*i,.023)
			art.line(badge,root,tip,.057,IVORY if i==1 else GOLD,.18,"gem")
	art.piece(badge,"gem",Vector3(0,0,.05),Vector3(.105,.186,.056),AURA,1.45)
	art.fuse(badge)
	make_head()
	hand = art.node(elbows[1],Vector3(0,-.305,0))
	back = art.node(chest,Vector3(-.261,.379,.177))
	back.rotation.z = .78
	art.line(back,Vector3(0,.19,0),Vector3(0,-.91,0),.055,NAVY,0.,"hex")
	for y in [.19,.1,-.81,-.9]: art.piece(back,"hex",Vector3.UP*y,Vector3(.071,.038,.071),GOLD)
	charm = art.node(self)
	charm.visible = false
	art.piece(charm,"gem",Vector3.ZERO,Vector3(.112,.233,.112),TEAL,1.38)
	art.piece(charm,"ring",Vector3.ZERO,Vector3(.207,.137,.207),GOLD,1.58,Vector3(.64,0.,.51))
	for i in 6:
		var a := TAU*i/6.
		var pos := Vector3(.123*sin(a),.106*cos(a*3.)+.04*sin(a),.123*cos(a))
		art.piece(charm,"gem",pos,Vector3(.014,.046,.014),AURA,2.32)
	for joint in [back,hips,chest,charm]: art.fuse(joint)

func legwear(i: int, s: float):
	var leg := legs[i]
	var knee := knees[i]
	var foot := feet[i]
	var leg_mesh := art.loft(rig,[[-.876,.045,.055],[-.742,.055,.068,.012],[-.609,.073,.078,.019],[-.549,.066,.068,.012],[-.49,.061,.067],[-.456,.061,.066,-.005],[-.432,.066,.068],[-.38,.067,.071],[-.281,.079,.085],[-.15,.092,.105,.014],[-.052,.101,.109],[.023,.078,.076]],NAVY,16)
	rig.dress(leg_mesh,leg,knee,.083)
	art.piece(leg,"tube",Vector3(0,-.258,0),Vector3(.175,.064,.185),"683d36")
	if i==1:
		art.piece(leg,"tube",Vector3(0,-.327,0),Vector3(.159,.033,.168),GOLD)
		art.piece(leg,"box",Vector3(.082,-.288,0),Vector3(.057,.161,.121),BOOT)
	art.loft(knee,[[-.454,.059,.066],[-.386,.055,.067],[-.287,.058,.072,.01],[-.165,.081,.087,.018],[-.089,.077,.084,.015]],BOOT,16)
	art.loft(knee,[[-.291,.063,.08,.01],[-.161,.085,.095,.016],[-.108,.081,.091,.017]],"533748",14)
	for y in [-.36,-.101]:
		art.piece(knee,"hex",Vector3(0,y,.009),Vector3(.152,.028,.167) if y<-.3 else Vector3(.193,.045,.196),GOLD)
	art.piece(knee,"gem",Vector3(0,-.056,-.07),Vector3(.119,.205,.052),IVORY)
	art.piece(knee,"gem",Vector3(s*.077,-.184,.02),Vector3(.035,.217,.08),JADE)
	art.loft(foot,[[-.078,.077,.143,-.055],[-.043,.078,.144,-.061],[-.01,.068,.117,-.03],[.043,.051,.065]],BOOT,16)
	art.loft(foot,[[-SOLE,.071,.146,-.058],[-.071,.08,.149,-.058]],"171c34",16)
	art.piece(foot,"orb",Vector3(0,-.053,-.153),Vector3(.132,.066,.117),"a9683e")
	for joint in [leg,knee,foot]: art.fuse(joint)

func sleeve(i: int, s: float):
	var shoulder := arms[i]
	var elbow := elbows[i]
	var cloth := art.loft(rig,[[-.563,.039,.04],[-.481,.05,.053],[-.402,.063,.067],[-.37,.065,.067],[-.325,.05,.054],[-.292,.047,.05,.008],[-.267,.054,.052],[-.202,.062,.067],[-.109,.075,.079],[-.02,.079,.084],[.039,.058,.062]],NAVY,16)
	rig.dress(cloth,shoulder,elbow,.078)
	art.loft(shoulder,[[-.156,.079,.09],[-.112,.104,.109],[-.034,.1,.114],[.02,.078,.085],[.053,.035,.058]],IVORY,16)
	art.piece(shoulder,"hex",Vector3(0,-.138,0),Vector3(.198,.035,.211),GOLD)
	art.piece(shoulder,"gem",Vector3(s*.092,-.051,0),Vector3(.057,.167,.113),JADE)
	if i==0:
		art.loft(shoulder,[[-.089,.119,.129],[-.034,.122,.136],[.025,.107,.096],[.062,.053,.072]],JADE,14)
		art.piece(shoulder,"gem",Vector3(-.119,-.04,0),Vector3(.05,.19,.138),GOLD)
	art.loft(elbow,[[-.268,.044,.045],[-.203,.057,.059],[-.115,.068,.072],[-.067,.066,.068]],BOOT,12)
	for y in [-.226,-.078]: art.piece(elbow,"hex",Vector3(0,y,0),Vector3(.151,.023,.158),GOLD)
	art.piece(elbow,"gem",Vector3(.062*s,-.142,0),Vector3(.045,.147,.073),AURA,.72)
	art.piece(elbow,"orb",Vector3(0,-.305,0),Vector3(.097,.132,.111),BOOT)
	art.piece(elbow,"orb",Vector3(-s*.04,-.294,-.034),Vector3(.038,.08,.048),"775047")
	for digit in 4:
		art.piece(elbow,"orb",Vector3(-s*.008,-.342,-.039+digit*.026),Vector3(.089,.062,.029),"573543")
	art.fuse(shoulder)
	art.fuse(elbow)

func make_head():
	art.loft(head,[[-.155,.011,.016,-.087],[-.15,.034,.033,-.078],[-.131,.062,.064,-.057],[-.101,.098,.099,-.038],[-.065,.124,.123,-.023],[-.016,.135,.141,-.01],[.048,.144,.153,.004],[.112,.119,.121,.011],[.158,.063,.068]],SKIN,36,.31)
	art.piece(head,"orb",Vector3(0,.064,.038),Vector3(.322,.322,.339),HAIR)
	art.loft(head,[[-.07,.006,.005,-.145],[-.061,.009,.009,-.149],[-.045,.005,.003,-.147]],"ffb489",8,.29)
	for s in [-1.,1.]:
		art.piece(head,"orb",Vector3(.132*s,-.043,.009),Vector3(.047,.083,.052),SKIN,.16)
		art.piece(head,"gem",Vector3(.154*s,-.104,.006),Vector3(.03,.107,.027),GOLD,.25)
		art.piece(head,"gem",Vector3(.156*s,-.136,.006),Vector3(.024,.058,.025),AURA,.61)
		var eye := art.node(head,Vector3(.057*s,-.019,-.14))
		eye.rotation.y = -.40*s
		eyes.append(eye)
		art.piece(eye,"orb",Vector3.ZERO,Vector3(.081,.049,.016),"fff6ec",.45)
		art.piece(eye,"orb",Vector3(-.004*s,0,-.008),Vector3(.044,.05,.009),"142343",.35)
		art.piece(eye,"orb",Vector3(-.004*s,-.004,-.012),Vector3(.036,.04,.005),"087880",.35)
		art.piece(eye,"orb",Vector3(-.004*s,-.013,-.015),Vector3(.029,.018,.004),"46fcd4",.35)
		art.piece(eye,"orb",Vector3(-.004*s,.002,-.016),Vector3(.019,.029,.005),NAVY,.35)
		art.piece(eye,"orb",Vector3(-.004*s+.008,.009,-.019),Vector3.ONE*.012,"ffffff",.86)
		art.piece(eye,"orb",Vector3(-.004*s-.011,-.008,-.02),Vector3.ONE*.005,"ffffff",.86)
		art.line(eye,Vector3(-.038*s,.009,-.008),Vector3(-.016*s,.021,-.014),.005,HAIR,.12)
		art.line(eye,Vector3(-.017*s,.021,-.014),Vector3(.018*s,.024,-.013),.008,HAIR,.12)
		art.line(eye,Vector3(.016*s,.024,-.013),Vector3(.038*s,.016,-.008),.009,HAIR,.12)
		art.line(eye,Vector3(.024*s,.016,-.01),Vector3(.051*s,.025,-.004),.01,HAIR,.12,"gem")
		art.line(eye,Vector3(.034*s,.02,-.007),Vector3(.04*s,-.005,-.006),.008,HAIR,.12,"gem")
		art.fuse(eye)
		art.line(head,Vector3(s*.023,.021,-.151),Vector3(s*.078,.038,-.134),.011,HAIR,.12,"gem")
		art.line(head,Vector3(s*.072,.036,-.134),Vector3(s*.104,.028,-.111),.007,HAIR,.12,"gem")
		art.line(head,Vector3(0,-.098,-.139),Vector3(.016*s,-.096,-.139),.0034,"a3434a",.12)
		art.line(head,Vector3(.016*s,-.096,-.139),Vector3(.024*s,-.091,-.137),.003,"a3434a",.12)
		for j in 3:
			var cheek := Vector3(s*(.069+.009*j),-.057+.002*j,-.128+.005*j)
			art.line(head,cheek,cheek+Vector3(.005*s,.008,.001),.0035,"ff8d72",.24,"gem")
	for i in range(-6,7):
		var a := i*.31
		var l := .249+.041*cos(i*3.6)
		var lock := art.loft(head,[[-l,.002,.003,.028,.049],[-l*.76,.038,.033,.013,.024],[-l*.29,.054,.049,.009],[.032,.052,.044,-.024],[.088,.022,.014,-.102]],INDIGO if i%3==1 else HAIR,9)
		lock.position = Vector3(sin(a)*.131,.114,.035+cos(a)*.14)
		lock.rotation.y = a
	for s in [-1.,1.]:
		var l := .208 if s>0. else .165
		art.loft(head,[[-l,.001,.003,-.108,.101*s],[-l*.72,.016,.023,-.111,.124*s],[-.062,.024,.029,-.084,.137*s],[.022,.027,.045,-.077,.136*s],[.098,.039,.057,-.051,.128*s],[.157,.027,.051,-.014,.09*s]],INDIGO,12)
		art.line(head,Vector3(s*.143,.01,-.119),Vector3(s*.13,-.127,-.131),.009,"7299c9",.24,"gem")
		art.loft(head,[[-.114,.001,.002,-.081,.191*s],[-.054,.022,.019,-.063,.164*s],[.037,.025,.05,-.05,.152*s],[.124,.032,.051,-.027,.117*s]],HAIR,9)
	for lock in [[-.143,-.047,-.075],[-.09,.015,-.048],[-.036,.042,-.007],[.021,-.008,.068],[.082,.034,.077],[.128,.011,.087],[.165,-.019,.09]]:
		var x: float = lock[0]
		var y: float = lock[1]
		var root: float = lock[2]
		var z := x*x*3.8-.18
		var mid := lerpf(x,root,.52)
		var col := INDIGO if absf(x)>.13 or x==.021 else HAIR
		art.loft(head,[[y,.001,.003,z,x],[lerpf(y,.12,.39),.021,.019,z-.005,mid],[lerpf(y,.12,.78),.037,.029,z+.016,root],[.137,.048,.038,-.113+root*root*2.,root],[.178,.048,.049,-.058,.82*root],[.205,.036,.039,.006,.6*root],[.221,.012,.021,.037,.34*root]],col,12)
		var h := Vector3(root,.103+absf(x)*.093,z-.012)
		art.line(head,h-Vector3(.013,.015,.007),h+Vector3(.01,.014,.003),.014,"7575ae",.15,"gem")
	art.loft(head,[[.162,.026,.023,.013],[.208,.02,.022,-.007,-.024],[.23,.018,.017,-.01,-.065],[.238,.013,.014,-.018,-.11],[.226,.002,.003,-.042,-.148]],INDIGO,10)
	for i in 3:
		var pin := Vector3(.136,.066,-.13)
		var tip := Vector3(.174+.023*i,.187-.043*i,-.044-.025*i)
		art.line(head,pin,tip,.044,TEAL if i==1 else GOLD,.38,"gem")
	art.piece(head,"gem",Vector3(.134,.063,-.131),Vector3(.046,.062,.043),GOLD,.41)
	art.piece(head,"gem",Vector3(.134,.063,-.148),Vector3(.029,.04,.029),AURA,.65)
	tail = art.node(head,Vector3(.047,.162,.134))
	art.piece(head,"orb",tail.position,Vector3(.128,.115,.115),SILK)
	art.piece(head,"ring",tail.position,Vector3(.147,.37,.147),GOLD,.31,Vector3(.99,0,0))
	for i in 8:
		var a := TAU*i/8.
		var x := .063*cos(a)
		var z := .055*sin(a)
		var color := TEAL if i in [2,5] else (INDIGO if i%2 else HAIR)
		var l := .483+.095*sin(a*3.)
		art.loft(tail,[[-l,.003,.004,.307+z,x+.174],[-l+.109,.032,.035,.286+z,x+.113],[-.208,.052,.054,.237+z,x+.044],[-.048,.053,.064,.179+z,x],[.068,.049,.056,.093+z*.6,x*.76],[.097,.031,.027,.051,x*.41],[.023,.024,.037,0]],color,9)
	art.fuse(tail)
	art.fuse(head)

func scarf(s: float):
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 20:
		for j in 2:
			points.append(Vector3(j*.12,0,i/19.))
			uv.append(Vector2(j,i/19.))
		if i>0:
			var n := i*2
			indices.append_array([n-2,n,n-1,n-1,n,n+1])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/scarf.gdshader")
	mat.set_shader_parameter("side",s)
	scarves.append(mat)
	var strip := art.mesh_node(chest,art.array_mesh(points,indices,PackedVector3Array(),uv),mat,Vector3(-.156,.425,.115))
	strip.custom_aabb = AABB(Vector3(-1.7,-1.5,-.1),Vector3(3.,2.,1.8))

func wing(s: float):
	var pivot := art.node(chest,Vector3(0,.228,.217))
	wings.append(pivot)
	var elbow := Vector3(.75*s,.412,.02)
	var tip := Vector3(2.26*s,.67,.28)
	art.line(pivot,Vector3.ZERO,elbow,.082,GOLD,.67)
	art.line(pivot,elbow,tip,.071,GOLD,.67)
	art.line(pivot,elbow+Vector3.UP*.04,tip+Vector3(.204*s,.12,.16),.112,IVORY,.74,"gem")
	for i in 10:
		var t := i/10.
		var root := Vector3.ZERO.lerp(elbow,t*3.) if i<3 else elbow.lerp(tip,(t-.3)/.7)
		var end := root+Vector3(s*(.31+t*.44),-.41+t*.37,1.1-t*.41)
		art.line(pivot,root,end,.212-t*.074,IVORY if i%3 else TEAL,.65,"gem")
		art.line(pivot,root+Vector3(.09*s,.03,0),end+Vector3(.13*s,-.066,.12),.043,AURA,1.67,"gem")
	art.fuse(pivot)
	pivot.visible = false
