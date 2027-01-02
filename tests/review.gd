extends "res://tests/session.gd"

const Arena = preload("res://arena.gd")
const Avatar = preload("res://avatar.gd")
const Field = preload("res://games/arena_coop/expedition.gd")
const Pilot = preload("res://pilot.gd")
const TICK = 1./60.

func _initialize():
	review.call_deferred()

func review():
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://review-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	check_saves()
	root.add_child(g)
	current_scene = g
	await step(3)
	g.set_physics_process(false)
	check_menus()
	var field := start_party(Field.Kind.ALLIES,3)
	tap(KEY_C)
	check(field.orders[0]==g.duel.Order.AUTO,"no phantom guard order on a fully human team")
	check_actions(field)
	g.party.leave("review")
	field = start_party(Field.Kind.VERSUS,2)
	check_wards(field)
	check_rebirth(field)
	check_finish(field)
	g.party.leave("review")
	field = start_party(Field.Kind.WORLD,2)
	check_navigation(field)
	g.party.leave("review")
	check(not FileAccess.file_exists(g.progress.path) and not g.party.peer and not g.duo.peer,"campaign and transports isolated")
	await process_frame
	print("REVIEW ",checks-errors,"/",checks)
	quit(1 if errors else 0)

func check_saves():
	var fixture := Progress.new()
	fixture.path = g.progress.path.get_basename()+"-fixture.cfg"
	var config := ConfigFile.new()
	config.set_value("island","lit",[5,2,2,7,-1,"1"])
	config.set_value("island","checkpoint",5)
	config.set_value("island","shards",[0,0,24,23])
	config.set_value("rally","best",INF)
	check(config.save(fixture.path)==OK,"write isolated mixed campaign fixture")
	fixture.read()
	check(fixture.lit==[2] and fixture.checkpoint==-1 and fixture.shards==[0,23],"an early finale cannot suppress the final guardian")
	check(fixture.best==0.,"non-finite race times are not displayed as records")
	config.set_value("island","lit",false)
	config.set_value("island","shards",[1,3])
	config.set_value("rally","best",102.5)
	check(config.save(fixture.path)==OK,"write non-array tower fixture")
	fixture.read()
	check(fixture.lit.is_empty() and fixture.shards==[1,3] and fixture.best==102.5,"bad tower data does not discard shards and lap time")
	config.set_value("island","lit",[2])
	config.set_value("island","checkpoint","2")
	config.set_value("rally","best","unknown")
	check(config.save(fixture.path)==OK,"write mixed scalar fixture")
	fixture.read()
	check(fixture.lit==[2] and fixture.checkpoint==-1 and fixture.best==0.,"invalid scalar fields fall back independently")
	config.set_value("island","checkpoint",2)
	config.set_value("island","shards",{"invalid":true})
	check(config.save(fixture.path)==OK,"write non-array shard fixture")
	fixture.read()
	check(fixture.shards.is_empty() and fixture.checkpoint==2 and fixture.best==0.,"bad shard and record types do not invalidate a real checkpoint")
	fixture.lit.assign([0,1,2,3,4,5])
	fixture.checkpoint = 5
	fixture.best = 123.45
	check(fixture.save()==OK,"save a complete campaign")
	var reader := FileAccess.open(fixture.path,FileAccess.READ)
	var original := FileAccess.get_file_as_bytes(fixture.path)
	fixture.best = 98.25
	check(fixture.save()==OK and reader.get_buffer(original.size())==original,"a replacement does not truncate the previous file in place")
	reader.close()
	fixture.read()
	check(fixture.lit.size()==6 and fixture.checkpoint==5 and fixture.best==98.25,"completed campaign and updated record round trip")
	var prior := FileAccess.get_file_as_bytes(fixture.path)
	fixture.read_error = ERR_FILE_CORRUPT
	fixture.lit.clear()
	check(fixture.save()==ERR_FILE_CORRUPT and FileAccess.get_file_as_bytes(fixture.path)==prior,"an unreadable campaign stays untouched by autosave")
	DirAccess.remove_absolute(fixture.path)

func check_menus():
	tap(KEY_Y)
	var preview := g.hero.selected
	button(true,MOUSE_BUTTON_RIGHT)
	button(false,MOUSE_BUTTON_RIGHT)
	check(g.hero.selected==preview,"right click does not cycle workshop gear")
	button(true,MOUSE_BUTTON_WHEEL_UP)
	check(g.hero.selected==preview-1,"the workshop wheel still cycles gear")
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	key(KEY_SPACE)
	for tick in 45: g.walk(TICK)
	check(g.gliding,"glide before opening the party lobby")
	tap(KEY_I)
	key(KEY_SPACE,false)
	g.hud.address.text = "127.0.0.1:24890"
	tap(KEY_ENTER)
	g.party.decline("review")
	check(g.hud.address.visible and g.hud.address.has_focus(),"rejected join returns keyboard focus to the party address")
	tap(KEY_ESCAPE)
	g.walk(TICK)
	check(not g.gliding and not g.space_held and not g.keys.has(KEY_SPACE),"releasing space in the party lobby folds the wings")
	tap(KEY_O)
	check(not g.hud.address.text.contains(":"),"duo address never inherits a party port")
	g.hud.address.text = "127.0.0.1"
	tap(KEY_ENTER)
	g.duo.lost()
	check(g.hud.address.visible and g.hud.address.has_focus(),"duo connection failure restores address focus")
	tap(KEY_ESCAPE)
	tap(KEY_I)
	check(g.hud.address.text=="127.0.0.1:24890","switching lobbies preserves both input drafts")
	tap(KEY_ESCAPE)
	g.relocate(Island.START)

func start_party(kind: int, count: int) -> Field:
	g.open_lobby(true)
	g.party.kind = kind
	g.party.host()
	for index in range(1,count): g.party.add_player(index+1,Vector4i.ZERO)
	g.party.begin()
	return g.party.field

func check_actions(field: Field):
	var player := field.local
	tap(KEY_Q)
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	g.party.send_input()
	player.advance(TICK,field)
	check(player.dodge==0. and player.stamina==100.,"opening and closing the menu before a tick cancels pending actions")
	player.dodge_cooldown = .11
	player.control(Vector2.RIGHT,Vector2.ZERO,0,Pilot.DASH)
	for tick in 8: player.advance(TICK,field)
	check(player.dodge==0.,"dash outside the pre-input window is not banked")
	player.place(g.world,player.home)
	player.dodge_cooldown = .08
	player.control(Vector2.RIGHT,Vector2.ZERO,0,Pilot.DASH)
	player.advance(TICK,field)
	player.control(Vector2.LEFT,Vector2.ZERO,0,0)
	for tick in 6: player.advance(TICK,field)
	check(player.dodge>0. and player.dash_dir==Vector2.RIGHT and player.stamina==100.-Game.DASH_COST,"multiplayer dash buffers the original direction once")
	player.place(g.world,player.home)
	player.dodge_cooldown = .09
	player.cooldown = .09
	player.control(Vector2.RIGHT,Vector2.ZERO,0,Pilot.DASH|Pilot.PRESS)
	player.advance(TICK,field)
	tap(KEY_ESCAPE)
	g.party.send_input()
	for tick in 8: player.advance(TICK,field)
	check(player.dodge==0. and player.swing==0. and player.direction==Vector2.ZERO,"an open menu cancels already buffered actions on the authority")
	tap(KEY_ESCAPE)
	player.place(g.world,player.home)
	player.cooldown = .085
	player.control(Vector2.ZERO,Vector2.ZERO,0,Pilot.PRESS|Pilot.RELEASE)
	for tick in 7: player.advance(TICK,field)
	check(player.swing>0. and player.cooldown>0.,"a late melee tap survives recovery in multiplayer")
	player.cooldown = 0.
	player.bell = .1
	player.control(Vector2.ZERO,Vector2.ZERO,Avatar.BELL,Pilot.PRESS|Pilot.RELEASE)
	for tick in 9: player.advance(TICK,field)
	check(g.duel.wards.size()==1 and player.bell>8.,"a late ward tap deploys once when ready")
	g.duel.update_wards(3.)
	player.cooldown = 0.
	player.control(Vector2.ZERO,Vector2.ZERO,1,Pilot.RELEASE)
	player.advance(TICK,field)
	check(player.swing==0. and player.cooldown==0.,"a release without a draw cannot trigger an action")
	player.cooldown = 0.
	player.bell = 0.
	tap(KEY_6)
	button(true)
	button(false)
	tap(KEY_8)
	g.party.send_input()
	player.advance(TICK,field)
	check(g.duel.wards.is_empty(),"a quick gear switch cannot redirect the preceding click to the bell")
	player.merge_edges(5,Pilot.PRESS|Pilot.RELEASE)
	player.advance(TICK,field)
	check(g.duel.wards.is_empty(),"late input cannot activate different gear")
	player.control(Vector2.ZERO,Vector2.ZERO,Avatar.BELL,Pilot.PRESS|Pilot.RELEASE)
	player.advance(TICK,field)
	check(g.duel.wards.size()==1,"a new tap on the selected gear still works")
	player.control(Vector2.RIGHT,Vector2.ZERO,1,Pilot.FIRE|Pilot.AIM)
	for tick in 27: player.advance(TICK,field)
	check(not player.aim and player.charge==0. and player.direction==Vector2.ZERO,"silent clients cannot keep holding controls")

func check_wards(field: Field):
	var player := field.local
	var rival := field.actors[1]
	player.protection = 0.
	g.duel.place_ward(player.feet()+Vector3.RIGHT*3.95+Vector3.UP*.12,player.side)
	check(g.duel.ward_remaining(player.feet())>0. and field.damage(rival,player,10.)==0.,"ward HUD and authority agree just inside the ring")
	player.pos.x -= .05
	check(field.damage(rival,player,10.)==0.,"the visible four metre boundary is protected")
	player.pos.x -= .2
	check(field.damage(rival,player,10.)==10.,"leaving the ring removes protection")
	g.duel.update_wards(3.)
	player.place(g.world,Arena.CENTER+Arena.COVER[0])
	field.cast(player,Avatar.BELL)
	check(is_equal_approx(g.duel.wards.back().node.position.y,player.altitude+.12),"an elevated ward sits on the supporting surface")
	g.duel.update_wards(3.)
	player.place(g.world,player.home)

func check_rebirth(field: Field):
	var player := field.local
	var rival := field.actors[1]
	rival.protection = 0.
	rival.aim = true
	rival.dodge_cooldown = .18
	field.damage(player,rival,500.)
	player.protection = 0.
	check(field.damage(rival,player,10.)==0.,"defeated seats cannot act during respawn")
	rival.advance(Field.REBIRTH+TICK,field)
	check(not rival.aim and rival.dodge_cooldown==0. and rival.hp==Pilot.LIFE,"respawn clears stale aim and movement lockout")
	var guard := field.bots[0]
	guard.hp = 40.
	guard.special(TICK,field.units,g.duel)
	check(guard.shield>0.,"arm the guard's temporary shield")
	field.damage(rival,guard,500.)
	field.elapsed += Field.REBIRTH
	field.advance(TICK)
	check(guard.hp==guard.max_hp and guard.shield==0. and guard.stagger==0. and guard.flash==0.,"respawn cannot carry shield, stagger or hit flash into a new life")
	check(is_equal_approx(field.damage(rival,guard,10.),10.),"respawned guard takes normal damage")

func check_finish(field: Field):
	var player := field.local
	var rival := field.actors[1]
	field.scores[0] = field.limit-1
	rival.place(g.world,player.pos+Vector2.UP*2.)
	rival.hp = 1.
	rival.protection = 0.
	player.control(Vector2.ZERO,Vector2.ZERO,0,Pilot.WIND)
	field.advance(TICK)
	check(field.result==0 and rival.respawn==Field.REBIRTH,"the winning action freezes even later seats within the same tick")

func check_navigation(field: Field):
	g.pin = Island.SITES[1]
	field.apply_towers(1)
	check(g.pin==Island.SITES[1],"a teammate lighting another tower preserves my destination")
	field.apply_towers(3)
	check(not g.pin.is_finite(),"lighting the tracked tower completes that waypoint")
	g.pin = field.local.pos
	field.render(TICK,true)
	check(not g.pin.is_finite(),"reaching a co-op waypoint resumes tower guidance")
