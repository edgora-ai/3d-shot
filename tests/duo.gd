extends "res://tests/session.gd"

const Arena = preload("res://arena.gd")
const Avatar = preload("res://avatar.gd")
var host := false
var guest_pid := -1
var deadline := 0
var holding := false
var attacking := false

func _initialize():
	play_duo.call_deferred()

func _process(_delta: float) -> bool:
	if deadline>0 and Time.get_ticks_msec()>deadline:
		printerr("FAIL: duo timeout host=",host," mode=",g.mode," active=",g.duo.active," elapsed=",g.arena.elapsed," at=",g.pos," error=",g.duo.message)
		quit(1)
	return false

func controls(walk: bool, cast: bool):
	if holding!=walk: key(KEY_W,walk)
	if attacking!=cast: button(cast)
	holding = walk
	attacking = cast

func play_duo():
	var args := OS.get_cmdline_user_args()
	var takeover := "takeover" in args
	var reconnect := "reconnect" in args
	host = args.is_empty() or args[0]!="guest"
	if host and DisplayServer.get_name()!="headless" and not args.is_empty() and args[0].is_absolute_path(): directory = args[0]
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://duo-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	g.progress.shards.append_array([0,1,2,3])
	check(g.progress.save()==OK,"seed isolated campaign")
	var original := FileAccess.get_file_as_bytes(g.progress.path)
	root.add_child(g)
	current_scene = g
	deadline = Time.get_ticks_msec()+45000
	await step(5)
	button(true,MOUSE_BUTTON_LEFT,g.hud.duo_rect().get_center())
	button(false)
	check(g.mode==Game.Mode.LOBBY and g.hud.address.visible,"open the lobby by clicking")
	await capture("lobby")
	g.hud.address.text = "invalid"
	tap(KEY_ENTER)
	check(g.duo.peer==null and not g.duo.message.is_empty(),"bad address stays in lobby")
	tap(KEY_ESCAPE)
	check(g.mode==Game.Mode.TITLE and not g.hud.address.visible,"cancel to title")
	if host:
		tap(KEY_ENTER)
		tap(KEY_2)
	else:
		tap(KEY_P)
		tap(KEY_Y)
		tap(KEY_R)
		tap(KEY_C)
		tap(KEY_ENTER)
	var initial := g.pos
	var prior := g.duel
	tap(KEY_O)
	if host:
		if takeover: tap(KEY_F2)
		tap(KEY_H)
		check(g.duo.peer!=null and g.duo.hosting,"host a loopback room")
		var guest_args := PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","tests/duo.gd","--","guest"])
		if reconnect: guest_args.append("reconnect")
		if takeover:
			check(not g.duo.bot_on_leave,"substitution is opt-in per room")
			button(true,MOUSE_BUTTON_LEFT,g.hud.lobby_button(5).get_center())
			button(false)
			check(g.duo.bot_on_leave,"host opts in from the waiting room")
			await capture("backup")
			guest_args.append("takeover")
		guest_pid = OS.create_process(OS.get_executable_path(),guest_args)
		check(guest_pid>0,"start an independent Godot peer")
	else:
		for digit in "127.0.0.1":
			var input := InputEventKey.new()
			input.unicode = digit.unicode_at(0)
			input.keycode = input.unicode
			input.pressed = true
			root.push_input(input,true)
			input.pressed = false
			root.push_input(input,true)
		check(g.hud.address.text=="127.0.0.1","type into the focused address field")
		button(true,MOUSE_BUTTON_LEFT,g.hud.lobby_button(1).get_center())
		button(false)
	while not g.duo.active: await physics_frame
	var link := g.duo
	var trial := link.trial
	check(link.hosting==host and link.partner.runner!=g.hero.runner and g.arena.visible,"join, exchange the selected actors and enter the arena")
	check(link.partner.outfit==int(host) and link.partner.finish==int(host),"synchronize co-op costumes and finishes")
	check(g.hp==trial.HEALTH and g.duel.foes.size()==1 and not trial.open,"one shared boss and no campaign advantage")
	check((trial.pad_for(trial.pads[0].position) | trial.pad_for(trial.pads[0].position))!=3,"stacking on the same seal cannot open the barrier")
	if host:
		button(true)
		await step(12)
		button(false)
		check(trial.boss.hp==trial.boss.max_hp,"closed barrier blocks attacks")
		while g.duel.wards.is_empty(): await physics_frame
		check(g.duel.ward_remaining(g.hero.position)>0.,"the guest ward protects the host")
		await step(8)
		check(link.partner.selected==Avatar.BELL,"remote gear sync")
		await capture("pair")
		tap(KEY_ESCAPE)
	else:
		tap(KEY_8)
		button(true)
		await step(2)
		button(false)
	while g.mode!=Game.Mode.PAUSE: await physics_frame
	await step(3)
	var frozen := g.arena.elapsed
	await step(9)
	check(g.arena.elapsed==frozen,"both peers pause the same trial")
	if reconnect:
		var previous := link.partner_id
		if host: link.peer.disconnect_peer(previous)
		while link.reconnecting<=0.: await physics_frame
		await capture("reconnect")
		while link.reconnecting>0.: await physics_frame
		check(link.active and link.trial==trial and g.mode==Game.Mode.PAUSE and link.serial==1 and (not host or previous!=link.partner_id),"reconnect in place while paused")
	if not host: tap(KEY_ESCAPE)
	while g.mode!=Game.Mode.PLAY: await physics_frame
	var completed := 0
	var remote_hit := false
	var shared_hit := false
	var saw_warning := false
	var turned := false
	var replaced := false
	tap(KEY_6)
	while link.active and (g.mode==Game.Mode.PLAY or (takeover and g.mode==Game.Mode.PAUSE)):
		if takeover and not host and trial.stage==1:
			controls(false,false)
			tap(KEY_ESCAPE)
			while g.mode==Game.Mode.PLAY: await physics_frame
			await step(8)
			tap(KEY_TAB)
			while link.active: await physics_frame
			check(not link.active and not link.peer and g.duel==prior and g.pos==initial,"departing guest returns to the campaign")
			check(original==FileAccess.get_file_as_bytes(g.progress.path),"guest save untouched by substitution")
			print("TAKEOVER guest ",checks-errors,"/",checks)
			quit(1 if errors else 0)
			return
		if takeover and host and g.mode==Game.Mode.PAUSE:
			controls(false,false)
			var started := Time.get_ticks_msec()
			var before := Vector4(g.hp,trial.boss.hp,g.arena.elapsed,trial.countdown)
			while link.active and not link.bot: await physics_frame
			check(Time.get_ticks_msec()-started<3000,"voluntary departure bypasses the reconnect grace period")
			if not link.active:
				printerr("FAIL: host lost the round on disconnect")
				quit(1)
				return
			check(link.trial==trial and trial.stage==1 and g.mode==Game.Mode.PAUSE and before==Vector4(g.hp,trial.boss.hp,g.arena.elapsed,trial.countdown),"AI takes over without resetting phase, health, storm or clock")
			check(not link.peer and not link.hosting and link.leads() and link.partner.selected==Avatar.ORBIT,"former guest slot is now local and controllable by AI")
			check(trial.difficulty==1 and g.arena.difficulty==2,"the original multiplayer storm tempo survives takeover")
			replaced = true
			tap(KEY_ESCAPE)
			await capture("takeover")
		if not trial.targets.is_empty() and not saw_warning:
			saw_warning = true
			await capture("warning")
		if g.hp<trial.HEALTH: shared_hit = true
		if trial.open:
			if trial.stage==2 and trial.boss.basis.z.z>.7: turned = true
			if completed<=trial.stage:
				completed += 1
				print("OPEN host=",host," stage=",completed," time=",g.arena.elapsed)
			if trial.boss.hp<trial.boss.max_hp: remote_hit = true
			var target := trial.boss.center()
			var offset := Vector2(target.x,target.z)-g.pos
			g.yaw = atan2(-offset.x,-offset.y)
			g.pitch = atan2(target.y-g.altitude-1.59,offset.length())
			controls(false,not host or remote_hit)
		else:
			var pad := trial.pad_at(0 if host else 1)
			var waypoint := g.arena.route(g.pos,pad)
			var offset := waypoint-g.pos
			g.yaw = atan2(-offset.x,-offset.y)
			controls(g.pos.distance_to(pad)>.55,false)
		await physics_frame
	controls(false,false)
	check(remote_hit and saw_warning and shared_hit,"guest damage, timed storm and shared health")
	check(turned,"boss turns to face the team behind it")
	check(completed==3 and g.mode==Game.Mode.WIN and trial.boss.hp==0.,"three cooperative breaks and win via ordinary actions")
	if takeover: check(replaced,"finish the original match alongside the substitute")
	if not link.active:
		quit(1)
		return
	await capture("duo-result")
	if host:
		await step(24)
		tap(KEY_ENTER)
	while link.serial<2: await physics_frame
	check(g.mode==Game.Mode.PLAY and link.trial.stage==0 and g.hp==link.trial.HEALTH and g.duel.wards.is_empty(),"host rematch resets both players")
	if host:
		await step(18)
		g.arena.elapsed = g.duo.trial.LIMIT-.02
	while g.mode==Game.Mode.PLAY: await physics_frame
	check(g.mode==Game.Mode.DOWN,"shared time limit ends the rematch")
	if not host or takeover:
		await step(8)
		tap(KEY_TAB)
	while link.active: await physics_frame
	check(g.mode==Game.Mode.PLAY and g.duel==prior and g.pos==initial and g.hero.selected==int(host),"leave or disconnect restores original game")
	check(not g.arena.visible and link.peer==null and original==FileAccess.get_file_as_bytes(g.progress.path),"network closed and campaign save untouched")
	if host and guest_pid>0:
		while OS.is_process_running(guest_pid): await process_frame
		check(OS.get_process_exit_code(guest_pid)==0,"duo client exited successfully")
	print("TAKEOVER " if takeover else "DUO ","host" if host else "guest"," ",checks-errors,"/",checks)
	quit(1 if errors else 0)
