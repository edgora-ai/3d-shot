extends Node3D

const Field = preload("res://games/arena_coop/expedition.gd")
const Island = preload("res://island.gd")
const Pilot = preload("res://pilot.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const LanDisc = preload("res://platform/net/lan_discovery.gd")
const VERSION = 4
const PORT = 24717
const GRACE = 30.
const INTERVAL = 1./20.
const RESULT_INTERVAL = 1.
const QUEUE_DELAY = 4.
const RULES = ["coop","pvp","world"]
var game: Node
var peer: ENetMultiplayerPeer
var hosting := false
var dedicated := false
var automatic := false
var active := false
var field: Field
var kind := 0
var serial := 0
var seat := -1
var profiles := []
var links: Array[int] = []
var passes: Array[String] = []
var grace: Array[float] = []
var address := ""
var port := PORT
var ticket := ""
var message := ""
var countdown := 0.
var closing := 0.
var reconnecting := 0.
var retry := 0.
var idle := 0.
var until_send := 0.
var edges := 0
var dash_input := Vector2.ZERO
var round_end := 0.
var travel_sequence := 0
var pending_travel := 0
var original_size := 3
var original_level := 1
var original_map := -1
var previous_stick := Vector2.ZERO
var previous_mask := 0
var previous_slot := -1
var sequence := 0
var accepted := PackedInt32Array()

func _ready():
	game = get_parent()
	multiplayer.connected_to_server.connect(connected)
	multiplayer.connection_failed.connect(lost)
	multiplayer.server_disconnected.connect(lost)
	multiplayer.peer_disconnected.connect(departed)

func capacity() -> int:
	return mini(game.arena.team_size,4) if kind==Field.Kind.ALLIES else 4

func profile() -> Vector4i:
	return Vector4i(game.hero.runner,game.hero.outfit,game.hero.finish,0)

func serve(args: PackedStringArray):
	var index := args.find("--match-server")
	dedicated = true
	kind = RULES.find(args[index+1]) if index+1<args.size() else -1
	var port_index := args.find("--port")
	if port_index>=0: port = int(args[port_index+1]) if port_index+1<args.size() else 0
	var size_index := args.find("--size")
	game.arena.team_size = int(args[size_index+1]) if size_index>=0 and size_index+1<args.size() else 3
	game.arena.difficulty = 1
	if kind<0 or port<1024 or port>65535 or not game.arena.team_size in Arena.SIZES:
		printerr("--match-server coop|pvp|world [--port 24717] [--size 3|5|10] [--public]")
		get_tree().quit(2)
		return
	if kind==Field.Kind.WORLD: game.world.build(false)
	original_size = game.arena.team_size
	original_level = game.arena.difficulty
	game.mode = game.Mode.PARTY
	host("--public" in args)
	if not peer:
		printerr(message)
		get_tree().quit(1)
	else: print("MATCH SERVER ",RULES[kind]," UDP ",port," seats=",capacity())

func host(public := false):
	if peer or game.mode!=game.Mode.PARTY: return
	if not dedicated: port = PORT
	var connection := ENetMultiplayerPeer.new()
	if game.headless_test and not public: connection.set_bind_ip("127.0.0.1")
	if connection.create_server(port,8)!=OK:
		message = "无法创建房间，请检查 UDP %d 是否被占用" % port
		return
	hosting = true
	automatic = dedicated
	peer = connection
	multiplayer.multiplayer_peer = null
	multiplayer.server_relay = false
	multiplayer.multiplayer_peer = peer
	if not dedicated:
		seat = 0
		add_player(1,profile())
		var addresses := PackedStringArray()
		for candidate in IP.get_local_addresses():
			if game.duo.local_ip(candidate) and not candidate.begins_with("127.") and not game.headless_test: addresses.append(candidate)
		if not addresses.is_empty():
			var rcode := LanDisc.encode_room_code(addresses[0])
			message = ("房间码 %s · " % rcode if not rcode.is_empty() else "") + "  /  ".join(addresses.slice(0,2))
		else:
			message = "127.0.0.1"
		game.hud.address.visible = false

func join(endpoint: String, matchmake: bool):
	if peer or game.mode!=game.Mode.PARTY: return
	var raw_ep := endpoint.strip_edges()
	var parts := raw_ep.split(":")
	address = parts[0]
	if not matchmake and not address.is_valid_ip_address():
		var dec := LanDisc.decode_room_code(address)
		if not dec.is_empty():
			address = dec
	port = int(parts[1]) if parts.size()==2 and parts[1].is_valid_int() else (PORT if parts.size()==1 else 0)
	if port<1024 or port>65535 or not address.is_valid_ip_address() or (not matchmake and not game.duo.local_ip(address)):
		message = "请输入匹配服 IPv4 或 IPv4:端口" if matchmake else "直连需要局域网 IPv4 或 7 位房间码"
		return
	automatic = matchmake
	message = "正在连接  ·  "+endpoint
	connect_peer()

func connect_peer():
	retry = 1.
	var connection := ENetMultiplayerPeer.new()
	if connection.create_client(address,port)!=OK:
		message = "连接失败，请检查地址后重试"
		return
	peer = connection
	idle = 0.
	multiplayer.multiplayer_peer = peer
	game.hud.address.visible = false

func connected():
	if peer and not hosting: request.rpc_id(1,VERSION,profile(),ticket,automatic,kind)

func add_player(id: int, look: Vector4i):
	links.append(id)
	profiles.append(look)
	passes.append(Crypto.new().generate_random_bytes(16).hex_encode())
	grace.append(0.)

@rpc("any_peer","call_remote","reliable")
func request(version: int, look: Vector4i, resume: String, queue: bool, rule: int):
	if not hosting or not peer: return
	var sender := multiplayer.get_remote_sender_id()
	if sender in links: return
	var rp := peer.get_peer(sender)
	if rp == null: return
	var source := rp.get_remote_address().trim_prefix("::ffff:")
	if closing>0.:
		decline.rpc_id(sender,"房主已关闭房间")
		return
	if (not dedicated and not game.duo.local_ip(source)) or queue!=dedicated or version!=VERSION or (dedicated and rule!=kind):
		decline.rpc_id(sender,"房间类型、玩法或游戏版本不一致")
		return
	if look.x<0 or look.x>=Avatar.RUNNERS.size() or look.y<0 or look.y>=Avatar.OUTFITS.size() or look.z<0 or look.z>=Avatar.FINISHES.size():
		decline.rpc_id(sender,"角色外观参数不一致，请更新版本后重试")
		return
	if active:
		var index := passes.find(resume)
		if resume.is_empty() or index<0 or (links[index]==0 and grace[index]<=0.):
			decline.rpc_id(sender,"对局进行中或重连保留期已过")
			return
		var previous := links[index]
		links[index] = sender
		accepted[index] = -1
		if previous>1: peer.disconnect_peer(previous)
		grace[index] = 0.
		field.actors[index].clear_input()
		field.actors[index].substitute = false
		if not dedicated: game.hud.queue_redraw()
		game.notify("行者 %d 已重连" % (index+1))
		send_launch(index)
		world_state.rpc_id(sender,serial,field.snapshot())
		for ward in game.duel.wards: restore_ward.rpc_id(sender,serial,ward.side,ward.node.position,ward.time)
		return
	if not resume.is_empty() or profiles.size()>=capacity():
		decline.rpc_id(sender,"房间已满或上一局已结束")
		return
	add_player(sender,look)
	if dedicated and profiles.size()==2: countdown = QUEUE_DELAY
	update_lobby()

@rpc("authority","call_remote","reliable")
func decline(reason: String):
	if not peer or hosting: return
	if active: leave(reason)
	else:
		stop()
		message = reason
		game.hud.edit_address()

func update_lobby():
	var mid: int = int(game.world.map_id) if (game and game.world) else 0
	for index in links.size():
		if links[index]>1 and game.peer_online(links[index]): waiting.rpc_id(links[index],index,kind,profiles,game.arena.team_size,game.arena.difficulty,countdown,mid)

func _sync_party_world_map(map_id: int, rebuild_subs := false) -> void:
	## Cleanly swaps Island for Party World clients WITHOUT touching campaign progress or leaving freed-world refs!
	if not game or not game.world or int(game.world.map_id) == map_id:
		return
	if original_map < 0:
		original_map = int(game.world.map_id)
	var old_diff: int = game.arena.difficulty if is_instance_valid(game.arena) else 1
	var old_size: int = game.arena.team_size if is_instance_valid(game.arena) else 3
	var old_world: Node = game.world
	if old_world:
		game.remove_child(old_world)
		old_world.queue_free()
	game.world = Island.new()
	game.world.map_id = posmod(map_id, Island.MAP_NAMES.size())
	game.arena = game.world.arena
	game.arena.difficulty = old_diff
	game.arena.team_size = old_size
	game.add_child(game.world)
	game.move_child(game.world, 0)
	game.world.build(not dedicated)
	game.world.set_meta("interiors_ref", game.interiors)
	game.world.set_meta("shrines_ref", game.shrines)
	game.world.set_meta("metropolis_ref", game.metropolis)
	game.world.set_meta("ecology_ref", game.world.ecology)
	game.world.set_meta("chemistry_ref", game.chemistry)
	if is_instance_valid(game.hero):
		game.hero.terrain = game.world
	if is_instance_valid(game.duel):
		game.duel.world = game.world
	if is_instance_valid(game.exploration):
		game.exploration.world = game.world
	for sub_name in ["metropolis", "interiors", "chemistry", "survival", "shrines", "missions", "wanted", "events"]:
		var sub: Variant = game.get(sub_name)
		if sub != null and is_instance_valid(sub):
			if "world" in sub:
				sub.world = game.world
			if rebuild_subs and sub.has_method("rebuild"):
				sub.rebuild()


@rpc("authority","call_remote","reliable")
func waiting(index: int, rule: int, roster: Array, players: int, level: int, clock: float, map_id := 0):
	if not peer or hosting or active: return
	seat = index
	kind = rule
	profiles = roster
	game.arena.team_size = players
	game.arena.difficulty = level
	countdown = clock
	if kind == Field.Kind.WORLD and game and game.world and int(game.world.map_id) != map_id:
		_sync_party_world_map(map_id)
	message = "等待匹配其他行者" if automatic else "已入队  ·  等待房主开始"

@rpc("any_peer","call_remote","reliable")
func abandon(round_id: int):
	if not hosting or not active or serial!=round_id: return
	var sender := multiplayer.get_remote_sender_id()
	if sender not in links: return
	if game.peer_online(sender): closed.rpc_id(sender)
	departed(sender,true)

func departed(id: int, voluntary := false):
	if not hosting: return
	var index := links.find(id)
	if index<0: return
	if active:
		links[index] = 0
		grace[index] = 0. if voluntary else GRACE
		field.actors[index].clear_input()
		field.actors[index].substitute = true
		if not dedicated: game.hud.queue_redraw()
		var detail := "离队  ·  AI 已接替" if voluntary else "暂离  ·  AI 接替，保留席位 30 秒"
		game.notify("行者 %d " % (index+1)+detail)
	else:
		links.remove_at(index)
		profiles.remove_at(index)
		passes.remove_at(index)
		grace.remove_at(index)
		if links.size()<2: countdown = 0.
		update_lobby()

func can_begin() -> bool:
	return hosting and closing<=0. and links.size()-links.count(0)>=2 and (not active or field.result>=0)

func begin():
	if not can_begin(): return
	serial += 1
	var mid: int = int(game.world.map_id) if (game and game.world) else 0
	launch(serial,seat,kind,profiles,game.arena.team_size,game.arena.difficulty,"",mid)
	accepted.resize(links.size())
	accepted.fill(-1)
	for index in links.size():
		if links[index]>1 and game.peer_online(links[index]): send_launch(index)
	for person in field.actors: person.substitute = links[person.seat]==0

func send_launch(index: int):
	var mid: int = int(game.world.map_id) if (game and game.world) else 0
	launch.rpc_id(links[index],serial,index,kind,profiles,game.arena.team_size,game.arena.difficulty,passes[index],mid)

@rpc("authority","call_remote","reliable")
func launch(round_id: int, index: int, rule: int, roster: Array, players: int, level: int, passcode: String, map_id := 0):
	if not peer: return
	pending_travel = 0
	idle = 0.
	reconnecting = 0.
	if active and serial==round_id and not hosting:
		for ward in game.duel.wards: ward.node.queue_free()
		game.duel.wards.clear()
		game.notify("已重连  ·  继续当前对局")
		return
	if active: field.dispose()
	serial = round_id
	seat = index
	kind = rule
	profiles = roster
	ticket = passcode
	game.arena.team_size = players
	game.arena.difficulty = level
	# Sync open-world map_id on Party World clients cleanly (ZERO double-build node leak or save mutation!)
	if kind == Field.Kind.WORLD and not hosting and game and game.world and int(game.world.map_id) != map_id:
		_sync_party_world_map(map_id)
	field = Field.new()
	active = true
	game.enter_party(kind==Field.Kind.WORLD)
	field.build(game,kind,profiles,seat)
	countdown = 0.
	until_send = 0.
	round_end = 0.
	edges = 0
	previous_slot = -1
	sequence = 0
	game.keys.clear()
	if dedicated: print("MATCH START ",serial," players=",profiles.size())

func lost():
	if not peer or hosting: return
	pending_travel = 0
	detach()
	if closing>0.: leave("已离开队伍  ·  返回原位")
	elif active and field.result<0 and not ticket.is_empty():
		if reconnecting<=0.: reconnecting = GRACE
		retry = .6
		game.release_controls()
	elif active: leave("房间已关闭")
	else:
		stop()
		message = "连接失败，请确认房间地址或匹配服务"
		game.hud.edit_address()

func detach():
	if not peer: return
	var old := peer
	peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	old.close()

func stop():
	detach()
	if field: field.dispose()
	field = null
	active = false
	hosting = false
	seat = -1
	ticket = ""
	links.clear()
	profiles = []
	passes.clear()
	grace.clear()
	port = PORT
	countdown = 0.
	closing = 0.
	reconnecting = 0.
	automatic = false
	message = ""
	game.arena.team_size = original_size
	game.arena.difficulty = original_level
	if original_map >= 0 and game and game.world and int(game.world.map_id) != original_map:
		var restore_m := original_map
		original_map = -1
		_sync_party_world_map(restore_m, true)
		if game.return_state.has("beacons"):
			game.return_state.erase("beacons")
		if game.return_state.has("progress"):
			for lit_i in game.return_state.progress.lit:
				if lit_i >= 0 and lit_i < game.world.beacons.size():
					game.mark_lit(lit_i)
	original_map = -1

func leave(reason := ""):
	if not active: return
	if reason.is_empty() and reconnecting<=0. and (hosting or game.peer_online(1)):
		if closing>0.: return
		closing = 1.
		if hosting:
			for id in links:
				if id>1 and game.peer_online(id): closed.rpc_id(id)
		else: abandon.rpc_id(1,serial)
		if peer and peer.host: peer.host.flush()
		return
	game.leave_battle()
	game.notify("已离开队伍  ·  返回原位" if reason.is_empty() else reason,4.)

@rpc("authority","call_remote","reliable")
func closed():
	if active and not hosting:
		leave("已离开队伍  ·  返回原位" if closing>0. else "房间已关闭  ·  已返回探索")

func valid_sender(round_id: int) -> int:
	if not hosting or not active or serial!=round_id or field.result>=0: return -1
	return links.find(multiplayer.get_remote_sender_id())

func apply_controls(round_id: int, seq: int, stick: Vector2, view: Vector2, gear: int, mask: int, dash := Vector2.ZERO):
	var index := valid_sender(round_id)
	if index<0 or field.actors[index].hp<=0.: return
	if seq<=accepted[index]:
		if seq<accepted[index] and mask & (Pilot.EDGES|Pilot.CANCEL): field.actors[index].merge_edges(gear,mask,dash)
		return
	accepted[index] = seq
	field.actors[index].control(stick,view,gear,mask,dash)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func controls(round_id: int, seq: int, stick: Vector2, view: Vector2, gear: int, mask: int):
	apply_controls(round_id,seq,stick,view,gear,mask & Pilot.HELD)

@rpc("any_peer","call_remote","reliable")
func action(round_id: int, seq: int, stick: Vector2, view: Vector2, gear: int, mask: int, dash: Vector2):
	apply_controls(round_id,seq,stick,view,gear,mask,dash)

func command(code: int):
	if not active or reconnecting>0.: return
	if not field.roaming and not field.can_order(field.local.side):
		game.notify("本队没有可指挥的机器人",1.5)
		return
	if hosting: field.act(field.local,code)
	elif game.peer_online(1): order.rpc_id(1,serial,code,0)

func request_travel(code: int):
	if pending_travel or reconnecting>0. or game.mode!=game.Mode.MAP: return
	if not hosting and not game.peer_online(1): return
	travel_sequence += 1
	pending_travel = travel_sequence
	if hosting: travel_result(serial,pending_travel,field.act(field.local,code))
	else: order.rpc_id(1,serial,code,pending_travel)

@rpc("authority","call_remote","reliable")
func travel_result(round_id: int, request_id: int, success: bool):
	if not active or round_id!=serial or not pending_travel or request_id!=pending_travel: return
	pending_travel = 0
	if not success or game.mode!=game.Mode.MAP: return
	game.pin = Vector2.INF
	game.switch(game.Mode.PLAY)

@rpc("any_peer","call_remote","reliable")
func order(round_id: int, code: int, request_id: int):
	var index := valid_sender(round_id)
	if index<0: return
	var success := field.act(field.actors[index],code)
	if field.roaming and code>=0:
		travel_result.rpc_id(links[index],serial,request_id,success)

func effect(source: int, slot: int, origin: Vector3, at: Vector3, amount: float):
	if not dedicated or slot==Avatar.BELL: field.show_effect(source,slot,origin,at,amount)
	for id in links:
		if id<=1 or not game.peer_online(id): continue
		if slot==Avatar.BELL: restore_ward.rpc_id(id,serial,field.actors[source].side,at,game.duel.WARD_DURATION)
		else: flash.rpc_id(id,serial,source,slot,origin,at,amount)

@rpc("authority","call_remote","unreliable",3)
func flash(round_id: int, source: int, slot: int, origin: Vector3, at: Vector3, amount: float):
	if active and serial==round_id and field.result<0: field.show_effect(source,slot,origin,at,amount)

@rpc("authority","call_remote","reliable")
func restore_ward(round_id: int, side: int, at: Vector3, left: float):
	if not active or serial!=round_id or field.result>=0: return
	game.duel.place_ward(at,side)
	game.duel.wards.back().time = left

@rpc("authority","call_remote","unreliable_ordered",2)
func world_state(round_id: int, packet: PackedFloat32Array):
	if not active or serial!=round_id: return
	idle = 0.
	field.receive(packet)

@rpc("authority","call_remote","reliable")
func final_state(round_id: int, packet: PackedFloat32Array):
	world_state(round_id,packet)

func send_input():
	var play: bool = game.mode==game.Mode.PLAY and field.local.hp>0.
	var axes: Vector2 = game.input_axes() if play else Vector2.ZERO
	var stick := axes.rotated(-game.yaw)
	var view := Vector2(game.yaw,game.pitch)
	var mask := edges & Pilot.CANCEL
	if play:
		mask = int(game.keys.has(KEY_SHIFT) or game.touch_sprint) | int(game.keys.has(KEY_SPACE))<<1 | int(game.aim)<<2 | int(game.fire)<<3 | edges
	var changed: bool = edges!=0 or mask!=previous_mask or axes!=previous_stick or previous_slot!=game.hero.selected
	var dash := dash_input if mask & Pilot.DASH else Vector2.ZERO
	if hosting: field.local.control(stick,view,game.hero.selected,mask,dash)
	elif not game.peer_online(1): return
	elif changed: action.rpc_id(1,serial,sequence,stick,view,game.hero.selected,mask,dash)
	elif until_send<=0.: controls.rpc_id(1,serial,sequence,stick,view,game.hero.selected,mask)
	else: return
	previous_mask = mask & Pilot.HELD
	previous_stick = axes
	previous_slot = game.hero.selected
	sequence += 1
	edges = 0

func tick(dt: float):
	if closing>0.:
		closing -= dt
		if closing<=0. or (hosting and (links.is_empty() or int(links.max())<=1)):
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
				leave("已离开队伍  ·  返回原位")
		return
	if reconnecting>0.:
		reconnecting -= dt
		retry -= dt
		if reconnecting<=0.:
			leave("重连超时  ·  已返回探索")
			return
		if not peer and retry<=0.: connect_peer()
	if not peer: return
	if not hosting and (seat<0 or active):
		idle += dt
		if idle>6.:
			lost()
			return
	if not active:
		if countdown>0.:
			countdown = maxf(0.,countdown-dt)
			if dedicated and countdown<=0.: begin()
		return
	if reconnecting>0.: return
	until_send -= dt
	if field.result<0:
		if not dedicated: send_input()
		game.duel.update_wards(dt)
		if hosting: field.advance(dt)
	var finished := field.result>=0
	var first_result := finished and round_end==0.
	if finished: round_end += dt
	if hosting:
		for index in grace.size(): grace[index] = maxf(0.,grace[index]-dt)
		if first_result or until_send<=0.:
			var packet := field.snapshot()
			for id in links:
				if id<=1 or not game.peer_online(id): continue
				if first_result: final_state.rpc_id(id,serial,packet)
				else: world_state.rpc_id(id,serial,packet)
		if dedicated and (round_end>9. or (links.all(func(id): return id==0) and (grace.is_empty() or float(grace.max())<=0.))):
			reset_queue()
			return
	if first_result: until_send = RESULT_INTERVAL
	elif until_send<=0.: until_send += RESULT_INTERVAL if finished else INTERVAL
	if not dedicated and (not finished or first_result): field.render(dt,hosting)

func reset_queue():
	for id in links:
		if id>1 and game.peer_online(id): closed.rpc_id(id)
	if peer and peer.host: peer.host.flush()
	field.dispose()
	field = null
	active = false
	links.clear()
	profiles = []
	passes.clear()
	grace.clear()
	game.clear_battle()
	game.arena.visible = false
	game.mode = game.Mode.PARTY
	print("MATCH READY ",serial)
