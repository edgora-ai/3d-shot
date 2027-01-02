extends "res://tests/session.gd"

const Field = preload("res://games/arena_coop/expedition.gd")
const Pilot = preload("res://pilot.gd")
var deadline := 0
var host := false
var queue := false
var rule := 0
var players := 2
var finish_queue := false
var peer_ids: Array[int] = []

func _initialize():
	play.call_deferred()

func _process(_dt: float) -> bool:
	if deadline>0 and Time.get_ticks_msec()>deadline:
		printerr("FAIL: party timeout ",host," seat=",g.party.seat," peers=",g.party.links," msg=",g.party.message," active=",g.party.active," clock=",g.arena.elapsed," towers=",g.progress.lit," pos=",g.pos)
		quit(1)
	return false

func aim_at(at: Vector3):
	var toward := Vector2(at.x,at.z)-g.pos
	g.yaw = atan2(-toward.x,-toward.y)
	g.pitch = atan2(at.y-g.altitude-1.59,toward.length())

func play():
	var args := OS.get_cmdline_user_args()
	host = not "guest" in args
	queue = "queue" in args
	finish_queue = queue and "finish" in args
	rule = 2 if "world" in args else (1 if "pvp" in args or (queue and "coop" not in args) else 0)
	players = 4 if "four" in args else (3 if "three" in args else 2)
	if host and DisplayServer.get_name()!="headless" and not args.is_empty() and args[-1].is_absolute_path(): directory = args[-1]
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://party-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	g.progress.lit.append(1)
	g.progress.shards.append_array([1,2,3])
	check(g.progress.save()==OK,"seed solo save")
	var before := FileAccess.get_file_as_bytes(g.progress.path)
	root.add_child(g)
	current_scene = g
	deadline = Time.get_ticks_msec()+64000
	await step(3)
	if not host:
		tap(KEY_Y)
		tap(KEY_P)
		tap(KEY_C)
		tap(KEY_R)
		tap(KEY_ENTER)
	check(g.hero.outfit==int(not host) and g.hero.finish==int(not host),"select a persistent outfit and finish")
	tap(KEY_ENTER)
	tap(KEY_5)
	var campaign := g.duel
	var beacon := g.world.beacons[1].get_child(0).material_override as Material
	var initial := g.pos
	tap(KEY_I)
	check(g.mode==Game.Mode.PARTY and g.hud.address.visible,"open multiplayer lobby")
	for index in rule: tap(KEY_F5)
	if "four" in args: tap(KEY_F3)
	await capture("lobby")
	var link := g.party
	if host and not queue:
		g.hud.address.text = "not an address:0"
		tap(KEY_ENTER)
		check(not link.peer and not link.message.is_empty(),"reject an invalid endpoint")
		tap(KEY_H)
		check(link.hosting and link.port==link.PORT and link.profiles.size()==1,"create LAN party on its default port after rejected input")
		tap(KEY_ENTER)
		check(not link.active,"do not start a multiplayer round alone")
	if host:
		for index in players-1:
			var guest_args := PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","tests/party.gd","--","guest",["coop","pvp","world"][rule]])
			if players==4: guest_args.append("four")
			if players==3: guest_args.append("three")
			if queue: guest_args.append("queue")
			if "retry" in args: guest_args.append("retry")
			if finish_queue: guest_args.append("finish")
			var pid := OS.create_process(OS.get_executable_path(),guest_args)
			check(pid>0,"launch independent client")
			peer_ids.append(pid)
	if not host or queue:
		g.hud.address.text = "127.0.0.1:24890" if queue else "127.0.0.1"
		tap(KEY_F6 if queue else KEY_ENTER)
		if queue and "retry" in args:
			while link.countdown<=0.: await physics_frame
			if host:
				while link.profiles.size()>1: await physics_frame
				check(not link.active and link.countdown==0.,"leaving the queue cancels countdown on the waiting client")
			else:
				await step(9)
				tap(KEY_ESCAPE)
				await step(40)
				tap(KEY_I)
				check(g.hud.address.text=="127.0.0.1:24890","requeue keeps the server address")
				tap(KEY_F6)
	else:
		while link.profiles.size()<players: await physics_frame
		await capture("roster")
		tap(KEY_ENTER)
	while not link.active:
		if not link.peer:
			printerr("FAIL: unable to join: ",link.message)
			quit(1)
			return
		await physics_frame
	var field := link.field
	check(field.actors.size()==players and field.local.actor==g.hero,"seat map agrees with local avatar")
	check(field.actors.any(func(member): return member.actor.runner==1 and member.actor.outfit==1 and member.actor.finish==1),"remote character and dyes replicated")
	if rule==2:
		check(not g.arena.visible and g.progress.lit.is_empty() and g.duel.remaining(0)==3,"fresh co-op world with shared tower guardians")
	else:
		check(field.bots.size()+players==g.arena.team_size*2 and field.versus==(rule==1),"balanced arena population")
		check(field.actors[0].side==0 and field.actors[1].side==rule,"cooperative or opposing seats")
	var point := g.pos
	while field.elapsed<.12: await physics_frame
	key(KEY_W)
	var start := field.elapsed
	while point.distance_to(g.pos)<1.6 and field.elapsed<start+1.5: await physics_frame
	key(KEY_W,false)
	await step(12)
	check(point.distance_to(g.pos)>.5,"authoritative movement")
	if host: await capture("play")
	if rule==2: await explore(field)
	else: await arena_play(field)
	var leave_started := Time.get_ticks_msec()
	if host and not queue:
		await step(30)
		tap(KEY_TAB)
	elif queue and not finish_queue: tap(KEY_TAB)
	while link.active: await physics_frame
	check(Time.get_ticks_msec()-leave_started<(12000 if finish_queue else 3500),"clean exit without a spurious reconnection wait")
	check(g.mode==Game.Mode.PLAY and g.duel==campaign and not g.arena.visible and g.pos.distance_to(initial)<.2 and g.hero.selected==4,"restore exact solo encounter and equipment")
	check(g.progress.lit==[1] and FileAccess.get_file_as_bytes(g.progress.path)==before,"shared progression cannot overwrite campaign")
	check(g.world.beacons[1].get_child(0).material_override==beacon,"restore the campaign beacon material")
	for pid in peer_ids:
		if pid<=0: continue
		while OS.is_process_running(pid): await process_frame
		check(OS.get_process_exit_code(pid)==0,"client exited successfully")
	print("PARTY ",rule," host=",host," queue=",queue," ",checks-errors,"/",checks)
	quit(1 if errors else 0)

func arena_play(field: Field):
	var link := g.party
	if rule==0 and not queue:
		if host: tap(KEY_C)
		else:
			while g.duel.order!=g.duel.Order.GUARD: await physics_frame
			tap(KEY_8)
			button(true)
			button(false)
			button(true,MOUSE_BUTTON_RIGHT)
		while g.duel.wards.is_empty(): await physics_frame
		await step(22 if host else 4)
		check(g.duel.order==g.duel.Order.GUARD and g.duel.guard.distance_to(field.actors[0].pos)<.3 and g.duel.wards.size()==1,"defense position and protective field replicated")
		if host:
			var previous := link.links[1]
			link.peer.disconnect_peer(previous)
			while link.links[1]==previous: await physics_frame
			check(field.actors[1].substitute,"AI takes the vacant seat")
			while link.links[1]==0: await physics_frame
			check(link.links[1]!=previous and not field.actors[1].substitute and link.serial==1,"same round resumes under a new peer id")
		else:
			while link.reconnecting<=0.: await physics_frame
			button(false,MOUSE_BUTTON_RIGHT)
			while link.reconnecting>0.: await physics_frame
			check(link.field==field and link.seat==1 and link.serial==1,"guest recovers the original slot")
			check(not g.aim and not g.fire and g.keys.is_empty(),"reconnection does not latch input released during the interruption")
		await step(8)
		await capture("rejoined")
		if host:
			var deadline_at := field.elapsed+2.
			while field.actors[1].dodge<=0. and field.elapsed<deadline_at: await physics_frame
			check(field.actors[1].dash_dir.is_equal_approx(Vector2.RIGHT),"a quick guest dash retains the key-down direction on the host")
		else:
			key(KEY_D)
			tap(KEY_Q)
			key(KEY_D,false)
	elif not queue:
		while field.elapsed<1.7: await physics_frame
		if host:
			var guest: Pilot = field.actors[1]
			var initial := guest.hp
			aim_at(guest.center())
			tap(KEY_6)
			button(true)
			button(false)
			await step(1)
			check(is_equal_approx(initial-guest.hp,g.duel.DAMAGE[5]),"a short player input directly damages the opposing player")
		else:
			while field.elapsed<2.: await physics_frame
			check(field.actors[1].hp<=Pilot.LIFE-g.duel.DAMAGE[5],"direct PvP damage replicated on every guest")
			check(field.actors[1].hit_from.y>.9,"incoming direction replicated for the damage cue")
	if not link.active: return
	tap(KEY_6)
	button(true)
	while link.active and field.result<0:
		var target = field.closest(field.local,true)
		if target: aim_at(target.center())
		if queue and not finish_queue and field.elapsed>7.: break
		await physics_frame
	button(false)
	if queue:
		check(link.automatic and field.elapsed>=7. and field.scores[0]+field.scores[1]>0,"dedicated matchmaker simulates both teams")
		if not finish_queue: return
	await step(3)
	check(field.result>=0 and g.mode in [Game.Mode.DOWN,Game.Mode.WIN] and field.scores.max()>=field.limit,"score ends the match")
	await capture("result")
	if queue:
		await step(385)
		check(link.active and link.reconnecting==0. and link.idle<2.,"result heartbeat keeps the connection alive for more than six seconds")
		return
	if host:
		await step(24)
		tap(KEY_ENTER)
	while link.active and link.serial<2: await physics_frame
	check(link.active and link.field.scores==[0,0] and g.mode==Game.Mode.PLAY,"synchronized rematch")

func explore(field: Field):
	tap(KEY_M)
	await step(4)
	check(g.mode==Game.Mode.MAP,"map during co-op")
	await capture("atlas")
	tap(KEY_M)
	tap(KEY_6)
	button(true)
	key(KEY_W)
	while g.party.active and field.lit==0:
		var enemy = field.closest(field.local,true)
		if enemy and g.duel.remaining(0)>0: aim_at(enemy.center())
		else: aim_at(g.world.point(Island.SITES[0],1.))
		if g.pos.distance_to(Island.SITES[0])<8.:
			if g.keys.has(KEY_W): key(KEY_W,false)
			if g.can_light()>=0: tap(KEY_E)
		await physics_frame
	key(KEY_W,false)
	button(false)
	await step(12)
	check(field.lit==1 and g.progress.lit==[0] and g.duel.remaining(0)==0,"shared guardian damage and tower activation via controls")
	await capture("tower")
	tap(KEY_M)
	if not queue:
		if host:
			field.actors[1].recovery = 2.
		else:
			while field.local.recovery<=0.: await physics_frame
			g.pin = Island.SITES[2]
			field.local.recovery = 0.
			tap(KEY_HOME)
			check(g.party.pending_travel>0 and g.mode==Game.Mode.MAP,"client waits for host before dismissing the atlas")
			while g.party.pending_travel>0: await physics_frame
			check(g.mode==Game.Mode.MAP and g.pin==Island.SITES[2],"host refusal with stale client state keeps the route and atlas")
			await step(6)
	while field.local.recovery>0.: await physics_frame
	tap(KEY_HOME)
	await step(14)
	check(g.mode==Game.Mode.PLAY and not g.pin.is_finite() and g.pos.distance_to(Island.START)<.6,"server accepts unlocked fast travel")
	var boss := field.bots[15]
	check(not field.opponent(field.local,boss) and not boss.visible,"last island locked until all five towers are lit")
	if queue: return
	if host:
		while field.actors[1].pos.distance_to(Island.START)>1.: await physics_frame
	for site in range(1,Island.SITES.size()):
		if host:
			await step(26)
			for person in field.actors: person.place(g.world,Island.SITES[site]+Vector2(person.seat*2.-1.,4.))
		while g.pos.distance_to(Island.SITES[site])>9.: await physics_frame
		if site==5: check(field.opponent(field.local,boss),"fifth tower unlocks the final guardian")
		button(true)
		while g.duel.remaining(site)>0:
			var enemy = field.closest(field.local,true)
			if enemy: aim_at(enemy.center())
			await physics_frame
		button(false)
		while not site in g.progress.lit:
			if not host: tap(KEY_E)
			await physics_frame
		check(field.lit==(1<<(site+1))-1,"guest activation synchronized: "+Island.NAMES[site])
	await step(6)
	check(field.result==0 and g.mode==Game.Mode.WIN and g.progress.lit.size()==6 and field.actors[0].kills+field.actors[1].kills==18,"all guardians defeated through normal inputs; six-tower win on both peers")
	await capture("finale")
	if host:
		await step(24)
		tap(KEY_ENTER)
	while g.party.serial<2: await physics_frame
	check(g.mode==Game.Mode.PLAY and g.progress.lit.is_empty() and g.duel.remaining(0)==3,"new co-op journey resets the towers and guardians")
