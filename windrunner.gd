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
const WING_TIP = Vector3(2.54,.84,.42)
const THIGH = .461
const SHIN = .45
const SOLE = .095
const RUNNERS = ["凌风", "暮羽"]
const OUTFITS = ["本色","霜海","丹霞"]
const SWATCHES = [["10968e","ffbd56","fb4422"],["275ca2","d8faff","6bddff"],["a62d49","ffd485","332553"]]
var outfit := 0
var runner := 0
var art := Art.new()
var rig := Rig.new()
var hips: Node3D
var chest: Node3D
var head: Node3D
var tail: Node3D
var mantle: Node3D
var fingers: Array[Node3D] = []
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
	if runner==1:
		art.palette = {JADE:"673b93",TEAL:"ea6395",NAVY:"271e46",IVORY:"fff2ed",AURA:"ffadcb",
			SILK:"554693","bf2425":"352568","ff6b31":"9576d9","087880":"994975","46fcd4":"ffa45d"}
	if outfit>0:
		var dyes: Array = SWATCHES[outfit]
		art.palette.merge({JADE:dyes[0],GOLD:dyes[1],SILK:dyes[2],"bf2425":dyes[2],"ff6b31":dyes[1],
			TEAL:"60caf1" if outfit==1 else "ff875a",NAVY:"192b51" if outfit==1 else "321f42",
			"9963c4":dyes[2],AURA:"a0fffc" if outfit==1 else "ffcc72"},true)
	rig.name = "RunnerRig"
	add_child(rig)
	hips = art.node(self,Vector3.UP*.978)
	chest = art.node(hips,Vector3.UP*.102)
	head = art.node(chest,Vector3(0,.617,-.018))
	hips.name = "Hips"
	chest.name = "Chest"
	head.name = "Head"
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
	art.loft(hips,[[-.113,.157,.131,.015],[-.065,.195,.149,.01],[-.008,.178,.132],[.026,.154,.12]],JADE,24)
	art.loft(hips,[[-.023,.194,.154],[.052,.159,.123],[.089,.165,.128]],BOOT,20)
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
		if runner==0: scarf(s)
		var hem := art.node(hips,Vector3(.133*s,.04,.092))
		hems.append(hem)
		var l := (.56 if i==0 else .44) if runner==0 else .35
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
	trim_costume()
	if runner==1: feather_mantle()
	make_head()
	hand = art.node(elbows[1],Vector3(0,-.305,0))
	hand.name = "Grip"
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
	art.palette.clear()

func trim_costume():
	var clasp := art.node(hips,Vector3(-.174,.024,-.04))
	clasp.name = "TravelPouch"
	art.loft(clasp,[[-.168,.044,.064],[-.146,.055,.082],[-.038,.059,.085],[.003,.035,.066]],BOOT,12)
	art.loft(clasp,[[-.09,.063,.091],[-.029,.062,.09],[.01,.04,.067]],JADE,12)
	art.piece(clasp,"gem",Vector3(-.061,-.073,0),Vector3(.027,.075,.056),GOLD,.2)
	art.fuse(clasp)
	for side in [-1.,1.]:
		for row in 3:
			var root := Vector3(.061*side,.251-row*.028,.145)
			art.line(chest,root,root+Vector3(side*.095,.062,.001),.016,IVORY if row==1 else GOLD,.14,"gem")
		var seam := Vector3(.132*side,.058,-.058)
		art.line(chest,seam,Vector3(.169*side,.222,-.087),.018,GOLD,.12,"gem")
		if outfit==0: continue
		var shoulder := arms[int(side>0.)]
		var ornament := art.node(shoulder,Vector3(.082*side,.01,0))
		ornament.name = "IceBloom" if outfit==1 else "SunFan"
		for petal in 5:
			var angle := (petal-2.)*.52
			var tip := Vector3(side*(.084+.033*cos(angle)),.147*cos(angle),.148*sin(angle))
			art.line(ornament,Vector3.ZERO,tip,.062 if outfit==1 else .087,GOLD if petal%2==0 else TEAL,.25,"gem")
		art.piece(ornament,"gem",Vector3(side*.062,.025,0),Vector3(.066,.107,.084),AURA,.62)
		art.fuse(ornament)

func feather_mantle():
	mantle = art.node(chest,Vector3(0,.389,.135))
	mantle.name = "MoonFeathers"
	for side in [-1.,1.]:
		for row in 4:
			var base := Vector3(side*(.032+.047*row),-.018*row,.024)
			var length := .78-.135*row
			var reach: float = side*(.105+.038*row)
			var feather := art.loft(mantle,[[-length,.002,.002,.16,reach],[-length*.69,.074,.021,.143,reach*.68],
				[-length*.4,.094,.04,.111,reach*.5],[-.062,.083,.035,.074],[.018,.041,.024]],
				[JADE,"9963c4",IVORY,TEAL][row],10)
			feather.position = base
			art.line(mantle,base+Vector3(reach*.32,-length*.29,.156),base+Vector3(reach,-length,.162),.024,GOLD,.35,"gem")
		var shoulder := arms[int(side>0.)]
		for row in 3:
			var root := Vector3(side*.051,.028,-.07+row*.061)
			art.line(shoulder,root,root+Vector3(side*(.173-.018*row),.074-.051*row,.119),.087,IVORY if row==1 else GOLD,.17,"gem")
	art.fuse(mantle)

func legwear(i: int, s: float):
	var leg := legs[i]
	var knee := knees[i]
	var foot := feet[i]
	var leg_mesh := art.loft(rig,[[-.876,.045,.055],[-.742,.055,.068,.012],[-.609,.073,.078,.019],[-.549,.066,.068,.012],[-.49,.061,.067],[-.456,.061,.066,-.005],[-.432,.066,.068],[-.38,.067,.071],[-.281,.079,.085],[-.15,.092,.105,.014],[-.052,.101,.109],[.023,.078,.076]],NAVY,16)
	rig.dress(leg_mesh,leg,knee,.083)
	art.loft(leg,[[-.185,.116,.125,.01,.009*s],[-.121,.119,.136,.009,.006*s],[-.058,.111,.13],[-.004,.099,.108],[.031,.073,.082]],JADE,18)
	art.loft(leg,[[-.187,.118,.127,.01,.009*s],[-.169,.119,.131,.01,.009*s]],GOLD,18)
	art.line(leg,Vector3(.053*s,-.046,-.102),Vector3(.014*s,-.157,-.123),.033,TEAL,.24,"gem")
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
	for row in 3:
		var heel := Vector3(0.,-.181-row*.04,.103)
		for edge in [-1.,1.]:
			art.line(knee,heel,heel+Vector3(.055*edge,.039,-.014),.014,GOLD if row==0 else JADE,.18,"gem")
			art.line(foot,Vector3(.043*edge,-.007,-.09+row*.023),Vector3(-.043*edge,.003,-.068+row*.023),.011,GOLD,.12)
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
	art.loft(elbow,[[-.337,.033,.052,0,.009*s],[-.312,.04,.059],[-.278,.041,.051],[-.25,.038,.039]],BOOT,12)
	art.loft(elbow,[[-.337,.01,.009,-.013,-.045*s],[-.313,.017,.017,-.036,-.044*s],
		[-.295,.019,.018,-.042,-.03*s],[-.273,.014,.01,-.031,-.019*s]],"775047",9)
	var knuckles := art.node(elbow,Vector3(.026*s,-.322,0))
	knuckles.name = "Glove"
	fingers.append(knuckles)
	for digit in 4:
		var length: float = [.072,.081,.075,.06][digit]
		var finger := art.loft(knuckles,[[-length,.007,.006,0,-.034*s],[-length+.008,.011,.011,0,-.03*s],
			[-length*.54,.013,.012,0,-.009*s],[-.014,.014,.013], [.009,.015,.013]],"674458",9)
		finger.position.z = (digit-1.5)*.025
	for digit in knuckles.get_children(): digit.name = "Digit%d" % digit.get_index()
	art.fuse(shoulder)
	art.fuse(elbow)

func make_head():
	art.loft(head,[[-.155,.011,.016,-.087],[-.15,.034,.033,-.078],[-.131,.062,.064,-.057],[-.101,.098,.099,-.038],[-.065,.124,.123,-.023],[-.016,.135,.141,-.01],[.048,.144,.153,.004],[.112,.119,.121,.011],[.158,.063,.068]],SKIN,36,.31)
	art.piece(head,"orb",Vector3(0,.064,.038),Vector3(.322,.322,.339),HAIR if runner==0 else "bdaed7")
	art.loft(head,[[-.07,.006,.005,-.145],[-.061,.009,.009,-.149],[-.045,.005,.003,-.147]],"ffb489",8,.29)
	for s in [-1.,1.]:
		art.piece(head,"orb",Vector3(.132*s,-.043,.009),Vector3(.047,.083,.052),SKIN,.16)
		art.piece(head,"gem",Vector3(.154*s,-.104,.006),Vector3(.03,.107,.027),GOLD,.25)
		art.piece(head,"gem",Vector3(.156*s,-.136,.006),Vector3(.024,.058,.025),AURA,.61)
		var eye := art.node(head,Vector3(.057*s,-.019,-.14))
		eye.name = "EyeL" if s<0. else "EyeR"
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
	if runner==1: moon_hair()
	else: wind_hair()
	art.fuse(head)

func moon_hair():
	var hair := art.node(head)
	hair.name = "MoonBob"
	for index in range(-7,8):
		var angle := index*.285
		var length := .242+.056*absf(sin(angle))+.022*cos(index*3.1)
		var lock := art.loft(hair,[[-length,.002,.002,.041,.037],[-length+.068,.041,.028,.039,.012],
			[-.094,.052,.046,.021],[.022,.056,.048,-.012],[.107,.036,.025,-.119]],"d6c8ed" if index%3 else "fff1ed",10)
		lock.position = Vector3(sin(angle)*.137,.11,.034+cos(angle)*.138)
		lock.rotation.y = angle
	for side in [-1.,1.]:
		art.loft(hair,[[-.19,.002,.002,-.145,.128*side],[-.117,.029,.023,-.113,.142*side],
			[.019,.034,.042,-.086,.14*side],[.109,.048,.06,-.054,.113*side],[.191,.034,.041,0,.064*side]],"fff3eb",12)
		var root := Vector3(.159*side,.032,-.059)
		for plume in 3:
			art.line(hair,root,root+Vector3(side*(.074+plume*.021),.211-.057*plume,.084+.025*plume),.053,
				[IVORY,GOLD,TEAL][plume],.24,"gem")
		art.piece(hair,"gem",root,Vector3(.062,.101,.071),GOLD,.28)
		art.piece(hair,"gem",root+Vector3.FORWARD*.023,Vector3(.05,.064,.043),TEAL,.68)
	for index in 7:
		var offset := (index-3)*.045
		var drop: float = [-.066,.034,.016,.051,.064,.029,-.054][index]
		var depth := -.183+offset*offset*3.3
		art.loft(hair,[[drop,.002,.003,depth,offset],[drop+.046,.026,.021,depth-.003,offset+.019],
			[.124,.039,.031,depth+.041,offset*.85+.037],[.19,.043,.036,-.048,offset*.5+.046],[.219,.018,.023,.032,.034]],
			"fff4f0" if index%2 else "e5d8f5",12)
	art.fuse(hair)

func wind_hair():
	var hair := art.node(head)
	hair.name = "WindLocks"
	for i in range(-6,7):
		var a := i*.31
		var l := .249+.041*cos(i*3.6)
		var lock := art.loft(hair,[[-l,.002,.003,.028,.049],[-l*.76,.038,.033,.013,.024],[-l*.29,.054,.049,.009],[.032,.052,.044,-.024],[.088,.022,.014,-.102]],INDIGO if i%3==1 else HAIR,9)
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
	art.fuse(hair)
	tail = art.node(head,Vector3(.047,.162,.134))
	tail.name = "Ponytail"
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

func move_costume(dt: float, clock: float, run: float, flight: float, turn: float, bounce: float, wave: float, portrait: float):
	var speed := maxf(run,flight)
	var blend := 1.-exp(-dt*8.8)
	if tail:
		var angles := Vector3(-.15-.57*run-.26*flight+.118*sin(clock*4.8)-bounce*.22,.55*turn+.087*sin(clock*3.9),.11*sin(clock*2.9)-.2*wave)
		tail.quaternion = tail.quaternion.slerp(Quaternion.from_euler(angles),blend)
	if mantle:
		var angles := Vector3(-.09-.64*speed-.043*sin(clock*4.3)-bounce*.072,.29*turn,.042*sin(clock*3.5)-.12*wave)
		mantle.quaternion = mantle.quaternion.slerp(Quaternion.from_euler(angles),blend)
	for scarf_material in scarves:
		scarf_material.set_shader_parameter("flow",maxf(speed,.43*portrait))
		scarf_material.set_shader_parameter("turn",turn)
		scarf_material.set_shader_parameter("clock",clock)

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
	if outfit>0:
		mat.set_shader_parameter("silk_base",Color(SWATCHES[outfit][2]))
		mat.set_shader_parameter("silk_end",Color(SWATCHES[outfit][0]))
		mat.set_shader_parameter("embroidery",Color(SWATCHES[outfit][1]))
	mat.set_shader_parameter("side",s)
	scarves.append(mat)
	var strip := art.mesh_node(chest,art.array_mesh(points,indices,PackedVector3Array(),uv),mat,Vector3(-.156,.425,.115))
	strip.custom_aabb = AABB(Vector3(-1.7,-1.5,-.1),Vector3(3.,2.,1.8))

func wing_tip(index: int) -> Vector3:
	return wings[index].to_global(WING_TIP*Vector3(2.*index-1.,1.,1.))

func wing(s: float):
	var pivot := art.node(chest,Vector3(0,.228,.217))
	wings.append(pivot)
	var elbow := Vector3(.75*s,.412,.02)
	var tip := Vector3(2.26*s,.67,.28)
	art.line(pivot,Vector3.ZERO,elbow,.095,GOLD,.31)
	art.line(pivot,elbow,tip,.081,GOLD,.31)
	art.line(pivot,elbow+Vector3.UP*.04,WING_TIP*Vector3(s,1.,1.),.121,AURA,.63,"gem")
	for i in 10:
		var t := i/10.
		var root := Vector3.ZERO.lerp(elbow,t*3.) if i<3 else elbow.lerp(tip,(t-.3)/.7)
		var end := root+Vector3(s*(.32+t*.51),-.54+t*.32,1.17-t*.45)
		var plume: String = [JADE,TEAL,IVORY,TEAL,JADE][i%5]
		art.line(pivot,root,end,.253-t*.086,plume,.19,"gem")
		art.line(pivot,root+Vector3(.04*s,.05,0),root.lerp(end,.66),.09,GOLD if i%3==0 else IVORY,.23,"gem")
		art.line(pivot,root.lerp(end,.57),end+Vector3(.08*s,-.054,.105),.05,AURA,.89,"gem")
	art.fuse(pivot)
	pivot.visible = false
