extends Node3D

const Arena = preload("res://arena.gd")
const Avatar = preload("res://avatar.gd")
const Companion = preload("res://games/arena_coop/companion.gd")
const Trial = preload("res://games/arena_coop/resonance.gd")
const LanDisc = preload("res://platform/net/lan_discovery.gd")
const PORT = 24716
const VERSION = 2
const GRACE = 20.
const INTERVAL = 1./20.
const TIMEOUT = 8000
var game: Node
var peer: ENetMultiplayerPeer
var hosting := false
var bot_on_leave := false
var active := false
var message := ""
var partner_id := 0
var partner_runner := 0
var partner_outfit := 0
var partner_finish := 0
var reconnecting := 0.
var closing := 0.
var retry := 0.
var ticket := ""
var destination := ""
var serial := 0
var last_contact := 0
var until_send := 0.
var trial: Trial
var partner: Avatar
var bot: Companion
var shadow: Node3D
var next_at := Vector3.ZERO
var next_yaw := 0.
var flags := 0
var action := Vector4.ZERO
var combo := 0
var remote_recovery := 0.
var remote_bell := 0.
var remote_wind := 0.

func _ready():
	game = get_parent()
	multiplayer.connected_to_server.connect(connected)
	multiplayer.connection_failed.connect(lost)
	multiplayer.server_disconnected.connect(lost)
	multiplayer.peer_disconnected.connect(departed)

func local_ip(address: String) -> bool:
	if not address.is_valid_ip_address() or address.contains(":"): return false
	var parts := address.split(".")
	return parts[0] in ["127","10"] or address.begins_with("192.168.") or address.begins_with("169.254.") or (parts[0]=="172" and int(parts[1]) in range(16,32))

func connect_room(server: bool, address := ""):
	if peer or (game.mode!=game.Mode.LOBBY and reconnecting<=0.): return
	address = address.strip_edges()
	if not server and not local_ip(address):
		var dec := LanDisc.decode_room_code(address)
		if not dec.is_empty():
			address = dec
	if not server and not local_ip(address):
		message = "请输入房主局域网 IPv4 或 7 位房间码"
		return
	var connection := ENetMultiplayerPeer.new()
	if server and game.headless_test: connection.set_bind_ip("127.0.0.1")
	var result := connection.create_server(PORT,1) if server else connection.create_client(address,PORT)
	if result!=OK:
		message = "无法创建房间，请检查端口是否被占用" if server else "连接失败，请检查房主地址"
		return
	peer = connection
	hosting = server
	last_contact = Time.get_ticks_msec()
	multiplayer.multiplayer_peer = peer
	game.hud.address.release_focus()
	game.hud.address.visible = false
	if server:
		var addresses := PackedStringArray()
		for candidate in IP.get_local_addresses():
			if local_ip(candidate) and not candidate.begins_with("127.") and not game.headless_test: addresses.append(candidate)
		if not addresses.is_empty():
			var rcode := LanDisc.encode_room_code(addresses[0])
			message = ("房间码 %s · " % rcode if not rcode.is_empty() else "") + "  /  ".join(addresses.slice(0,2))
		else:
			message = "127.0.0.1  ·  仅本机"
	else:
		message = address
		destination = address

func connected():
	if peer and not hosting: hello.rpc_id(1,VERSION,game.party.profile(),ticket)

func departed(id: int):
	if hosting and id==partner_id: lost()

func toggle_backup():
	if not hosting: return
	bot_on_leave = not bot_on_leave
	game.sound.play("click",-14.)
	if game.mode==game.Mode.PLAY: game.notify("队友离开时 AI 接替  ·  "+("开" if bot_on_leave else "关"))

func lost():
	if not peer: return
	if closing>0.:
		game.leave_battle()
		return
	if active and game.mode in [game.Mode.PLAY,game.Mode.PAUSE] and not ticket.is_empty():
		if reconnecting<=0.: reconnecting = GRACE
		game.release_controls()
		if hosting:
			var previous := partner_id
			partner_id = 0
			if previous in multiplayer.get_peers(): peer.disconnect_peer(previous)
		else:
			detach()
			retry = .55
		return
	finish_departure()

@rpc("any_peer","call_remote","reliable")
func voluntary(round_id: int):
	if not valid(round_id): return
	partner_id = 0
	if closing>0.: game.leave_battle()
	else: finish_departure()

func finish_departure():
	reconnecting = 0.
	if active and hosting and bot_on_leave and game.mode in [game.Mode.PLAY,game.Mode.PAUSE]:
		close_room()
		bot = Companion.new()
		var ground: Vector2 = game.arena.approach(Vector2(next_at.x,next_at.z))
		bot.seal = int(ground.x>=Arena.CENTER.x)
		next_at = game.world.point(ground)
		partner.position = next_at
		partner.equip(Avatar.ORBIT)
		partner.reset_pose()
		partner.reset_physics_interpolation()
		flags = 0
		action = Vector4.ZERO
		combo = 0
		game.notify("队友已离开  ·  AI 已接替，本局转为离线",4.)
	elif active:
		game.leave_battle()
		game.notify("队友已离开  ·  已返回自由探索",4.)
	else:
		stop()
		message = "连接未成功，请确认地址、房间及游戏版本后重试"
		game.hud.edit_address()

func leave():
	if not active or closing>0.: return
	if not peer or reconnecting>0. or not game.peer_online(partner_id):
		game.leave_battle()
		return
	closing = 1.
	voluntary.rpc_id(partner_id,serial)
	if peer and peer.host: peer.host.flush()

func stop():
	active = false
	bot = null
	if is_instance_valid(trial): trial.queue_free()
	trial = null
	partner = null
	shadow = null
	close_room()

func close_room():
	hosting = false
	bot_on_leave = false
	partner_id = 0
	message = ""
	reconnecting = 0.
	closing = 0.
	ticket = ""
	destination = ""
	detach()

func detach():
	var old := peer
	peer = null
	if old:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		old.close()

func start_bot():
	if game.mode!=game.Mode.LOBBY or (peer and not hosting): return
	stop()
	partner_runner = 1-game.hero.runner
	partner_outfit = game.hero.outfit
	partner_finish = game.hero.finish
	begin_bot_round()

func begin_bot_round():
	bot = Companion.new()
	serial += 1
	begin()

func leads() -> bool:
	return hosting or bot!=null

@rpc("any_peer","call_remote","reliable")
func hello(version: int, look: Vector4i, resume: String):
	if not peer or not hosting: return
	var sender := multiplayer.get_remote_sender_id()
	var rp := peer.get_peer(sender)
	if rp == null: return
	var address := rp.get_remote_address().trim_prefix("::ffff:")
	if not local_ip(address) or version!=VERSION or not valid_look(look) or (active and (reconnecting<=0. or resume!=ticket)) or (not active and not resume.is_empty()):
		peer.disconnect_peer(sender)
		return
	partner_id = sender
	if active:
		reconnecting = 0.
		last_contact = Time.get_ticks_msec()
		reunite.rpc_id(sender,serial,game.mode==game.Mode.PAUSE)
		game.notify("队友已重连  ·  继续共鸣")
		return
	ticket = Crypto.new().generate_random_bytes(16).hex_encode()
	set_look(look)
	rematch()

func valid_look(look: Vector4i) -> bool:
	return look.x in range(Avatar.RUNNERS.size()) and look.y in range(Avatar.OUTFITS.size()) and look.z in range(Avatar.FINISHES.size())

func set_look(look: Vector4i):
	partner_runner = look.x
	partner_outfit = look.y
	partner_finish = look.z

@rpc("authority","call_remote","reliable")
func reunite(round_id: int, paused: bool):
	if not valid(round_id) or hosting: return
	reconnecting = 0.
	last_contact = Time.get_ticks_msec()
	apply_pause(serial,paused)
	game.notify("已重连  ·  继续共鸣")

func rematch():
	if bot:
		begin_bot_round()
		return
	if not hosting or not game.peer_online(partner_id): return
	serial += 1
	start_round.rpc_id(partner_id,serial,game.party.profile(),ticket)
	begin()

@rpc("authority","call_remote","reliable")
func start_round(round_id: int, look: Vector4i, passcode: String):
	if not peer or hosting or not valid_look(look): return
	serial = round_id
	partner_id = 1
	ticket = passcode
	set_look(look)
	begin()

func spawn_at(host: bool) -> Vector2:
	return Arena.START+Vector2(-1.55 if host else 1.55,0.)

func begin():
	if not active: game.switch(game.before_lobby)
	else: trial.queue_free()
	active = true
	game.battle(Arena.Match.DUO)
	trial = Trial.new()
	add_child(trial)
	trial.setup(game)
	partner = Avatar.new()
	partner.runner = partner_runner
	partner.outfit = partner_outfit
	partner.finish = partner_finish
	partner.terrain = game.world
	trial.add_child(partner)
	partner.equip(Avatar.ORBIT)
	next_at = game.world.point(spawn_at(not leads()))
	partner.position = next_at
	partner.animate(1./60.,0.,false,false,false,0.,0,0.,0.)
	shadow = game.world.art.blob(trial,Vector2(1.28,1.1))
	shadow.position = next_at+Vector3.UP*.058
	trial.reset_physics_interpolation()
	next_yaw = 0.
	flags = 0
	action = Vector4.ZERO
	combo = 0
	until_send = 0.
	remote_bell = 0.
	remote_recovery = 0.
	remote_wind = 0.
	last_contact = Time.get_ticks_msec()
	game.sound.play("gong",-10.)

func valid(round_id: int) -> bool:
	return peer!=null and active and round_id==serial and multiplayer.get_remote_sender_id()==partner_id

func send_state():
	var bits := int(not game.grounded) | int(game.gliding)<<1 | int(game.aim)<<2 | int(game.invulnerable>0.)<<3 | int(game.crouching)<<4 | int(game.hero.tier2_active)<<5
	var gesture := Vector4(game.duel.attack,game.dodge*4.,game.duel.charge,game.pitch)
	move_partner.rpc_id(partner_id,serial,game.hero.position,game.hero.rotation.y,game.velocity,game.hero.selected,bits,gesture,game.duel.combo)
	if hosting:
		var vitals := Vector4(game.hp,trial.boss.hp,game.arena.elapsed,trial.countdown)
		update_trial.rpc_id(partner_id,serial,vitals,trial.stage,trial.open,trial.fill,trial.occupied,trial.targets)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func move_partner(round_id: int, at: Vector3, yaw: float, motion: Vector2, slot: int, bits: int, gesture: Vector4, chain: int):
	if not valid(round_id) or slot<0 or slot>=Avatar.NAMES.size(): return
	if not at.is_finite() or not is_finite(yaw) or not motion.is_finite() or not gesture.is_finite(): return
	if Vector2(at.x,at.z).distance_to(Arena.CENTER)>Arena.RADIUS+.2 or at.y<Arena.FLOOR-.2 or at.y>Arena.FLOOR+25.: return
	last_contact = Time.get_ticks_msec()
	next_at = at
	next_yaw = yaw
	partner.motion = motion.limit_length(32.)
	partner.aim_pitch = clampf(gesture.w,-1.16,.71)
	if partner.selected!=slot: partner.equip(slot)
	partner.crouching = bool(bits & 16)
	partner.set_tier2(bool(bits & 32))
	flags = bits
	action = gesture.clampf(0.,1.)
	combo = clampi(chain,0,2)

@rpc("authority","call_remote","unreliable_ordered",2)
func update_trial(round_id: int, vitals: Vector4, phase: int, opened: bool, progress: float, mask: int, danger: PackedVector2Array):
	if not valid(round_id) or game.mode in [game.Mode.WIN,game.Mode.DOWN,game.Mode.PAUSE]: return
	if phase<0 or phase>=Trial.SEALS.size() or danger.size() not in [0,2]: return
	if vitals.x<game.hp: game.red_edge = .52
	game.hp = vitals.x
	trial.boss.hp = vitals.y
	game.arena.elapsed = vitals.z
	trial.countdown = vitals.w
	trial.stage = phase
	trial.open = opened
	trial.fill = progress
	trial.occupied = mask
	trial.targets = danger

func _physics_process(dt: float):
	if closing>0.:
		closing -= dt
		if closing<=0.:
			var left_to_menu: bool = game.mode == game.Mode.TITLE or (game.cs_mode != null and game.cs_mode.active) or (game.royale != null and game.royale.active)
			if left_to_menu:
				var keep_mode: int = game.mode
				if game.exploration != null:
					game.leave_battle()
					if game.mode != keep_mode and keep_mode == game.Mode.TITLE:
						game.portrait()
						game.frame_title()
						game.switch(game.Mode.TITLE)
				else:
					stop()
			else:
				game.leave_battle()
		return
	if reconnecting>0.:
		reconnecting -= dt
		retry -= dt
		if reconnecting<=0.: finish_departure()
		elif not hosting and not peer and retry<=0.:
			retry = 1.
			connect_room(false,destination)
		elif not hosting and peer and Time.get_ticks_msec()-last_contact>TIMEOUT: lost()
		return
	if peer and (active or not hosting) and Time.get_ticks_msec()-last_contact>TIMEOUT:
		lost()
		return
	if not active: return
	if peer:
		if not game.peer_online(partner_id): return
		until_send -= dt
		if until_send<=0.:
			until_send += INTERVAL
			send_state()
	if game.mode!=game.Mode.PLAY: return
	remote_bell = maxf(0.,remote_bell-dt)
	remote_recovery = maxf(0.,remote_recovery-dt)
	remote_wind = maxf(0.,remote_wind-dt)
	if bot:
		bot.tick(dt,trial,partner)
		next_at = partner.position
		flags = int(bot.aiming)<<2
		action.x = maxf(0.,action.x-dt/game.duel.DELAY[Avatar.ORBIT])
		if bot.aiming and remote_recovery<=0.: apply_partner_hit(Avatar.ORBIT,0.)
	else:
		var prev_py := partner.position.y
		var blend := 1.-exp(-dt*24.)
		partner.position = partner.position.lerp(next_at,blend)
		partner.rise = (partner.position.y - prev_py) / maxf(dt, 0.004)
		partner.rotation.y = lerp_angle(partner.rotation.y,next_yaw,blend)
		action.x = maxf(0.0, action.x - dt * 2.2)
	partner.animate(dt,partner.motion.length(),bool(flags&1),bool(flags&2),bool(flags&4),action.x,combo,action.y,action.z)
	partner.visible = not game.obscures_player(partner.position+Vector3.UP*1.18)
	var ground: float = game.world.footing(Vector2(partner.position.x,partner.position.z))
	shadow.position = Vector3(partner.position.x,ground+.058,partner.position.z)
	shadow.visible = partner.visible and absf(partner.position.y-ground)<4.
	if leads():
		trial.advance(dt,next_at,bool(flags&8))
		if trial.boss.hp<=0. or game.hp<=0. or game.arena.elapsed>=Trial.LIMIT:
			if bot: finish(serial,game.hp,trial.boss.hp,game.arena.elapsed)
			else: finish.rpc(serial,game.hp,trial.boss.hp,game.arena.elapsed)
			return
	trial.show_state(dt)

func set_paused(paused: bool):
	if reconnecting>0. or (not bot and not game.peer_online(partner_id)): return
	if bot: apply_pause(serial,paused)
	elif hosting: apply_pause.rpc(serial,paused)
	else: request_pause.rpc_id(1,serial,paused)

@rpc("any_peer","call_remote","reliable")
func request_pause(round_id: int, paused: bool):
	if hosting and valid(round_id): apply_pause.rpc(serial,paused)

@rpc("authority","call_local","reliable")
func apply_pause(round_id: int, paused: bool):
	if not active or round_id!=serial or game.mode not in [game.Mode.PLAY,game.Mode.PAUSE]: return
	game.keys.clear()
	game.switch(game.Mode.PAUSE if paused else game.Mode.PLAY)

@rpc("authority","call_local","reliable")
func finish(round_id: int, health: float, remaining: float, elapsed: float):
	if not active or round_id!=serial: return
	game.hp = health
	trial.boss.hp = remaining
	game.arena.elapsed = elapsed
	game.duel.defeated = int(remaining<=0.)
	if remaining <= 0. and game.progress and not game.headless_test:
		game.progress.duo_clears = int(game.progress.duo_clears) + 1
		game.award_credits(220, "双人共鸣通关奖励", true, Color("65ffec"), true)
		game.save()
	game.switch(game.Mode.WIN if remaining<=0. else game.Mode.DOWN)

func hit(slot: int, strength: float, power: float) -> bool:
	if not trial.open:
		if trial.deflection<=0.:
			trial.deflection = .34
			game.fx.pulse(trial.boss.center(),"98caff",5.6)
			game.sound.play("click",-14.,.66)
		return false
	if leads(): trial.register_hit(power)
	trial.boss.flash = .124
	var rep_strength := strength
	if (slot == 1 or slot >= 3) and slot < game.duel.DAMAGE.size():
		rep_strength = clampf(power / maxf(1.0, float(game.duel.DAMAGE[slot])), 0.35, 3.8)
	if peer and game.peer_online(partner_id): partner_hit.rpc_id(partner_id,serial,slot,rep_strength)
	return true

@rpc("any_peer","call_remote","reliable")
func partner_hit(round_id: int, slot: int, strength: float):
	if not valid(round_id) or not trial.open or game.mode!=game.Mode.PLAY: return
	if slot< -1 or slot>=Avatar.BELL or not is_finite(strength): return
	apply_partner_hit(slot,strength)

func apply_partner_hit(slot: int, strength: float):
	var origin := next_at+Vector3.UP*1.2
	var target := trial.boss.center()
	var distance := origin.distance_to(target)
	if not game.duel.unobstructed(origin,target):
		# Allow 0.9m lateral peek tolerance for 20Hz unreliable position jitter in Duo LAN!
		var side_v := (target - origin).cross(Vector3.UP).normalized() * 0.9
		if bot or (not game.duel.unobstructed(origin + side_v, target) and not game.duel.unobstructed(origin - side_v, target)):
			return
	var power := 98.
	var tint := "84ffff"
	if slot==-1:
		if remote_wind>0. or distance>14.: return
		remote_wind = 3.
		game.fx.tempest(origin)
	else:
		if (slot in [0,2] and distance>6.5) or remote_recovery>0.: return
		remote_recovery = game.duel.DELAY[slot]*(1.75 if bot else .45)
		if bot: action.x = 1.
		power = game.duel.DAMAGE[slot]
		if slot==1:
			power *= clampf(strength, 0.35, 3.8) if strength > 1.01 else (1.+1.85*clampf(strength,0.,1.))
		elif slot in [0,2] and strength==1.: power *= 1.6
		elif slot >= 3:
			if strength > 0.05:
				power *= clampf(strength, 0.35, 3.8)
			elif slot == 4:
				power *= lerpf(1.0, 0.35, clampf((distance - 6.0) / 16.0, 0.0, 1.0))
		tint = Avatar.COLORS[slot]
		if slot in [0,2]: game.fx.slash(origin,next_yaw,tint,combo,3.)
		else: game.fx.trace(origin,target,tint,.07)
	if leads(): trial.register_hit(power)
	trial.boss.flash = .124
	game.fx.burst(target,tint,6)

func share_ward(at: Vector3):
	if peer and game.peer_online(partner_id): partner_ward.rpc_id(partner_id,serial,at)

@rpc("any_peer","call_remote","reliable")
func partner_ward(round_id: int, at: Vector3):
	if not valid(round_id) or remote_bell>0. or not at.is_finite() or at.distance_to(next_at)>12.: return
	remote_bell = game.duel.WARD_RECHARGE-.3
	game.duel.place_ward(at)
	game.sound.play("bell",-16.)
