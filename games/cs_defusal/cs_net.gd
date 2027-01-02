class_name CSNet
extends Node
## Layer 3 CS 5v5 LAN ENet Multiplayer Session Manager (Host + Client, 2-10 players + AI Bot backfill).
## Uses an isolated SceneMultiplayer bound to this node's SceneTree path so:
##  - Single-player CS matches run with zero networking overhead when inactive
##  - Multiple CSNet hosts/clients can coexist cleanly in headless loopback tests
##  - Disconnecting humans hand their character slot seamlessly back to CSBotAI

const DEFAULT_PORT := 24895
const DISCOVERY_PORT := 24896
const DISCOVERY_MAGIC := "SKYWAKE_CS5V5"
const PROTOCOL_VERSION := 1
const MAX_CLIENTS := 9
const SNAPSHOT_INTERVAL := 1.0 / 30.0
const BEACON_INTERVAL := 1.0
const _LanDisc = preload("res://platform/net/lan_discovery.gd")

signal peer_roster_changed(peers: Dictionary)
signal net_status_changed(status: String)
signal rooms_discovered_changed(rooms: Array)

var cs_mode: CSMatchState
var peer: ENetMultiplayerPeer
var _mp: SceneMultiplayer
var _udp_beacon: PacketPeerUDP
var _udp_listen: PacketPeerUDP
var is_host := false
var active := false
var connected := false
var discovering := false
var room_port := DEFAULT_PORT
var target_ip := "127.0.0.1"
var host_lan_ip := "127.0.0.1"
var status_text := ""
var last_error := ""

# peer_id -> {name, team, slot_bot_id, xz, y, yaw, weapon_id, move_spd, alive}
var remote_peers := {}
# "ip:port" -> {ip, port, map_id, humans, host_name, seen_ms}
var discovered_rooms := {}
var local_slot_bot_id := -1
var _sync_acc := 0.0
var _beacon_acc := 0.0
var _local_name := "行者"


func bind_match(match_ctrl: CSMatchState) -> void:
	cs_mode = match_ctrl


func is_active() -> bool:
	return active and peer != null


func is_connected_session() -> bool:
	return is_active() and (is_host or connected)


func human_count() -> int:
	if not is_active():
		return 1
	return 1 + remote_peers.size()


func status_label() -> String:
	if not is_active():
		return "单机人机 5v5"
	if is_host:
		return "LAN %s:%d · %d人" % [host_lan_ip, room_port, human_count()]
	return ("LAN 已连 · %d人" % human_count()) if connected else "LAN 连接中..."


static func encode_beacon(port: int, map_id: String, humans: int, host_name: String) -> String:
	var clean_host := host_name.replace("|", "_").strip_edges().left(16)
	if clean_host.is_empty(): clean_host = "房主"
	return "%s|%d|%d|%s|%d|%s" % [DISCOVERY_MAGIC, PROTOCOL_VERSION, port, map_id, humans, clean_host]


static func parse_beacon(raw: String, sender_ip: String) -> Dictionary:
	var parts := raw.strip_edges().split("|")
	if parts.size() < 6 or parts[0] != DISCOVERY_MAGIC:
		return {}
	if int(parts[1]) != PROTOCOL_VERSION:
		return {}
	var p_num := int(parts[2])
	if p_num <= 0 or p_num > 65535 or not is_lan_ip(sender_ip):
		return {}
	return {
		"ip": sender_ip,
		"port": p_num,
		"map_id": String(parts[3]),
		"humans": clampi(int(parts[4]), 1, 10),
		"host_name": String(parts[5]).left(16),
		"seen_ms": Time.get_ticks_msec(),
	}


func start_discovery(listen_port := DISCOVERY_PORT) -> Error:
	if discovering and _udp_listen != null:
		return OK
	stop_discovery()
	var u := PacketPeerUDP.new()
	var err := u.bind(listen_port)
	if err != OK:
		return err
	_udp_listen = u
	discovering = true
	return OK


func stop_discovery() -> void:
	discovering = false
	if _udp_listen != null:
		_udp_listen.close()
		_udp_listen = null


func first_discovered_room() -> Dictionary:
	var best: Dictionary = {}
	var best_ms := -1
	for r in discovered_rooms.values():
		var sms := int(r.get("seen_ms", 0))
		if sms > best_ms:
			best_ms = sms
			best = r
	return best


func broadcast_beacon_once(dest_ip := "255.255.255.255", dest_port := DISCOVERY_PORT) -> bool:
	if not is_active() or not is_host:
		return false
	if _udp_beacon == null:
		_udp_beacon = PacketPeerUDP.new()
		_udp_beacon.set_broadcast_enabled(true)
	var mid := cs_mode.current_map_id if cs_mode != null else "de_dust2"
	var payload := encode_beacon(room_port, mid, human_count(), _local_name).to_utf8_buffer()
	var ok := false
	if _udp_beacon.set_dest_address(dest_ip, dest_port) == OK:
		ok = _udp_beacon.put_packet(payload) == OK
	# Also unicast subnet broadcast (.255) for Android Wi-Fi hotspots that filter 255.255.255.255!
	if dest_ip == "255.255.255.255":
		var parts := host_lan_ip.split(".")
		if parts.size() == 4:
			var sub_ip := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
			if _udp_beacon.set_dest_address(sub_ip, dest_port) == OK:
				_udp_beacon.put_packet(payload)
	return ok


func room_code() -> String:
	return _LanDisc.encode_room_code(host_lan_ip)


func join_by_code_or_ip(raw_input: String, port := DEFAULT_PORT) -> Error:
	var ip_str := _LanDisc.decode_room_code(raw_input)
	if ip_str.is_empty():
		last_error = "无效的局域网 IP 或 7 位房间码"
		return ERR_INVALID_PARAMETER
	return join_room(ip_str, port)


func poll_discovery() -> void:
	if not discovering or _udp_listen == null:
		return
	var changed := false
	while _udp_listen.get_available_packet_count() > 0:
		var pkt := _udp_listen.get_packet()
		var sender := _udp_listen.get_packet_ip()
		var parsed := parse_beacon(pkt.get_string_from_utf8(), sender)
		if parsed.is_empty():
			continue
		var key := "%s:%d" % [String(parsed.ip), int(parsed.port)]
		discovered_rooms[key] = parsed
		changed = true
	var now_ms := Time.get_ticks_msec()
	for k in discovered_rooms.keys():
		if now_ms - int(discovered_rooms[k].get("seen_ms", 0)) > 4500:
			discovered_rooms.erase(k)
			changed = true
	if changed:
		rooms_discovered_changed.emit(discovered_rooms.values())
		if cs_mode:
			cs_mode.mark_hud_dirty()


static func is_lan_ip(address: String) -> bool:
	var a := address.strip_edges()
	if not a.is_valid_ip_address() or a.contains(":"):
		return false
	var parts := a.split(".")
	if parts.size() != 4:
		return false
	return parts[0] in ["127", "10"] or a.begins_with("192.168.") or a.begins_with("169.254.") or (parts[0] == "172" and int(parts[1]) in range(16, 32))


func _ensure_multiplayer() -> void:
	if _mp == null:
		_mp = SceneMultiplayer.new()
		_mp.peer_connected.connect(_on_peer_connected)
		_mp.peer_disconnected.connect(_on_peer_disconnected)
		_mp.connected_to_server.connect(_on_connected_to_server)
		_mp.connection_failed.connect(_on_connection_failed)
		_mp.server_disconnected.connect(_on_server_disconnected)
	if is_inside_tree():
		get_tree().set_multiplayer(_mp, get_path())


func host_room(port := DEFAULT_PORT, bind_loopback := false) -> Error:
	close_room()
	_ensure_multiplayer()
	var enet := ENetMultiplayerPeer.new()
	if bind_loopback or (cs_mode and cs_mode.game and bool(cs_mode.game.headless_test)):
		enet.set_bind_ip("127.0.0.1")
	var err := enet.create_server(port, MAX_CLIENTS)
	if err != OK:
		last_error = "无法创建 CS 局域网房间 (端口 %d 不可用)" % port
		net_status_changed.emit(last_error)
		return err
	peer = enet
	_mp.multiplayer_peer = peer
	is_host = true
	active = true
	connected = true
	room_port = port
	remote_peers.clear()
	var ips := PackedStringArray()
	for ip in IP.get_local_addresses():
		if is_lan_ip(ip) and not ip.begins_with("127.") and not bind_loopback:
			ips.append(ip)
	host_lan_ip = ips[0] if not ips.is_empty() else "127.0.0.1"
	status_text = "LAN 房间已建立 · %s:%d" % [host_lan_ip, port]
	_beacon_acc = 0.0
	stop_discovery()
	last_error = ""
	if cs_mode and cs_mode.active:
		cs_mode._show_banner("CS 5v5 局域网房间已开启", "%s · AI 自动补足至 5v5" % status_text, Color("5ef6b8"), 3.2)
	net_status_changed.emit(status_text)
	return OK


func join_room(address: String, port := DEFAULT_PORT, player_name := "行者-客机") -> Error:
	var ip := address.strip_edges()
	if not is_lan_ip(ip):
		last_error = "请输入局域网 IPv4 地址 (如 192.168.x.x 或 127.0.0.1)"
		net_status_changed.emit(last_error)
		return ERR_INVALID_PARAMETER
	close_room()
	_ensure_multiplayer()
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_client(ip, port)
	if err != OK:
		last_error = "无法连接至 %s:%d" % [ip, port]
		net_status_changed.emit(last_error)
		return err
	peer = enet
	_mp.multiplayer_peer = peer
	is_host = false
	active = true
	connected = false
	target_ip = ip
	room_port = port
	_local_name = player_name
	remote_peers.clear()
	status_text = "正在连接 %s:%d..." % [ip, port]
	last_error = ""
	net_status_changed.emit(status_text)
	return OK


func close_room() -> void:
	stop_discovery()
	if _udp_beacon != null:
		_udp_beacon.close()
		_udp_beacon = null
	if cs_mode:
		for b in cs_mode.bots:
			b["remote_peer_id"] = 0
	remote_peers.clear()
	discovered_rooms.clear()
	local_slot_bot_id = -1
	if _mp:
		_mp.multiplayer_peer = null
	if peer:
		peer.close()
		peer = null
	is_host = false
	active = false
	connected = false
	status_text = ""


func _exit_tree() -> void:
	close_room()


func _physics_process(dt: float) -> void:
	## Keep main-game CS LAN rooms ticking even while Host opens Pause menu (standalone ticks us explicitly).
	if not is_active() or cs_mode == null or not cs_mode.active or cs_mode.game == null:
		return
	if cs_mode.game.get("cs_net") != null:
		return
	if cs_mode.game.mode != cs_mode.game.Mode.PLAY:
		cs_mode.tick(dt)


func tick(dt: float) -> void:
	if discovering:
		poll_discovery()
	if not is_active():
		return
	if _mp:
		_mp.poll()
	if is_host and cs_mode != null and (cs_mode.game == null or not bool(cs_mode.game.headless_test)):
		_beacon_acc += dt
		if _beacon_acc >= BEACON_INTERVAL:
			_beacon_acc = 0.0
			broadcast_beacon_once()
	if cs_mode == null or not cs_mode.active:
		return
	_sync_acc += dt
	if _sync_acc < SNAPSHOT_INTERVAL:
		return
	_sync_acc = 0.0
	if is_host:
		_host_broadcast_snapshot()
	elif connected:
		_client_send_pose()


func _on_peer_connected(peer_id: int) -> void:
	if not is_host or cs_mode == null:
		return
	# Assign joining player to a live bot slot on the team with fewer humans!
	var bot_slot := _claim_bot_slot_for_peer(peer_id)
	var team := int(bot_slot.get("team", CoreDefusalRules.Team.T)) if not bot_slot.is_empty() else CoreDefusalRules.Team.T
	var bot_id := int(bot_slot.get("id", -1)) if not bot_slot.is_empty() else -1
	remote_peers[peer_id] = {
		"name": "玩家-%d" % (peer_id % 100),
		"team": team,
		"slot_bot_id": bot_id,
		"xz": Vector2(bot_slot.get("local_xz", Vector2.ZERO)) if not bot_slot.is_empty() else Vector2.ZERO,
		"y": float(bot_slot.get("y", 0.0)) if not bot_slot.is_empty() else 0.0,
		"yaw": float(bot_slot.get("yaw", 0.0)) if not bot_slot.is_empty() else 0.0,
		"weapon_id": String(bot_slot.get("weapon_id", "usp")) if not bot_slot.is_empty() else "usp",
		"move_spd": 0.0,
		"alive": true,
	}
	peer_roster_changed.emit(remote_peers)
	var b_money := int(bot_slot.wallet.get("money", CoreTacticalEconomy.START_MONEY)) if (not bot_slot.is_empty() and bot_slot.has("wallet")) else CoreTacticalEconomy.START_MONEY
	_rpc_welcome.rpc_id(peer_id, PROTOCOL_VERSION, cs_mode.current_map_id, team, bot_id, cs_mode.rules.round_num, cs_mode.rules.ct_score, cs_mode.rules.t_score, cs_mode.match_format, b_money)
	if cs_mode.active:
		cs_mode._show_banner("局域网玩家加入 (%d人)" % human_count(), "已接管 1 名 AI 席位 · 保持 5v5 平衡", Color("5ef6ff"), 2.4)


func _on_peer_disconnected(peer_id: int) -> void:
	if not remote_peers.has(peer_id):
		return
	var info: Dictionary = remote_peers[peer_id]
	var slot_id := int(info.get("slot_bot_id", -1))
	remote_peers.erase(peer_id)
	if cs_mode:
		for b in cs_mode.bots:
			if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == peer_id:
				b["remote_peer_id"] = 0
				b["name"] = "AI-" + String(b.get("name", "补位"))
				break
	peer_roster_changed.emit(remote_peers)
	if is_host and cs_mode and cs_mode.active:
		cs_mode._show_banner("玩家断开连接", "AI 战术机器人已无缝接管该席位", Color("ffcf48"), 2.2)


func _on_connected_to_server() -> void:
	connected = true
	status_text = "已连接至房主 %s:%d" % [target_ip, room_port]
	_rpc_hello.rpc_id(1, PROTOCOL_VERSION, _local_name)
	net_status_changed.emit(status_text)


func _on_connection_failed() -> void:
	last_error = "连接 %s:%d 失败" % [target_ip, room_port]
	close_room()
	net_status_changed.emit(last_error)


func _on_server_disconnected() -> void:
	last_error = "与 CS 房主断开连接"
	close_room()
	net_status_changed.emit(last_error)


func _claim_bot_slot_for_peer(peer_id: int) -> Dictionary:
	if cs_mode == null or cs_mode.bots.is_empty():
		return {}
	var ct_humans := 1 if cs_mode.rules.player_team == CoreDefusalRules.Team.CT else 0
	var t_humans := 1 if cs_mode.rules.player_team == CoreDefusalRules.Team.T else 0
	for p in remote_peers.values():
		if int(p.get("team", -1)) == CoreDefusalRules.Team.CT: ct_humans += 1
		else: t_humans += 1
	var prefer_team := CoreDefusalRules.Team.CT if ct_humans <= t_humans else CoreDefusalRules.Team.T
	# Prefer alive bot on smaller-human team first, then any alive bot, then any unclaimed bot
	for pass_i in 3:
		for b in cs_mode.bots:
			if int(b.get("remote_peer_id", 0)) != 0:
				continue
			if pass_i == 0 and (int(b.get("team", -1)) != prefer_team or not bool(b.alive)):
				continue
			if pass_i == 1 and not bool(b.alive):
				continue
			b["remote_peer_id"] = peer_id
			b["name"] = "玩家-%d" % (peer_id % 100)
			return b
	return {}


func rebind_round_peers(is_halftime := false) -> void:
	## Preserves remote human peer -> canonical bot slot bindings across round resets & halftime swaps!
	if not is_active() or not is_host or cs_mode == null:
		return
	for pid in remote_peers.keys():
		var rec: Dictionary = remote_peers[pid]
		var slot_id := int(rec.get("slot_bot_id", -1))
		if is_halftime and slot_id >= 0:
			slot_id = (slot_id + 5) % 10
			rec["slot_bot_id"] = slot_id
			rec["team"] = CoreDefusalRules.Team.CT if slot_id < 5 else CoreDefusalRules.Team.T
		var bound := false
		for b in cs_mode.bots:
			if int(b.get("id", -1)) == slot_id:
				b["remote_peer_id"] = int(pid)
				b["name"] = String(rec.get("name", "玩家-%d" % (int(pid) % 100)))
				bound = true
				break
		if not bound:
			var nb := _claim_bot_slot_for_peer(int(pid))
			if not nb.is_empty():
				rec["slot_bot_id"] = int(nb.id)
				rec["team"] = int(nb.team)
				nb["name"] = String(rec.get("name", nb.name))
		var sync_m := CoreTacticalEconomy.START_MONEY
		var sync_k := 0
		var sync_d := 0
		for bs in cs_mode.bots:
			if int(bs.get("id", -1)) == int(rec.slot_bot_id):
				if bs.has("wallet"): sync_m = int(bs.wallet.get("money", sync_m))
				sync_k = int(bs.get("kills", 0))
				sync_d = int(bs.get("deaths", 0))
				break
		_rpc_match_sync.rpc_id(int(pid), cs_mode.current_map_id, cs_mode.rules.round_num, int(rec.team), int(rec.slot_bot_id), cs_mode.rules.ct_score, cs_mode.rules.t_score, cs_mode.match_format, is_halftime, sync_m, sync_k, sync_d)


func broadcast_map_change(new_map_id: String) -> void:
	if not is_active() or not is_host or cs_mode == null:
		return
	rebind_round_peers(false)


func _host_broadcast_snapshot() -> void:
	if remote_peers.is_empty() or cs_mode == null:
		return
	var r := cs_mode.rules
	var host_cid := 0 if r.player_team == CoreDefusalRules.Team.CT else 5
	# Compact positional array per actor keeps UDP snapshot ~460 bytes (well under 1392B Ethernet MTU!)
	var actors: Array = []
	actors.append([
		host_cid, 1, r.player_team, 1 if cs_mode.player_alive else 0, roundi(cs_mode.player_hp),
		cs_mode.player_local_xz, snappedf(cs_mode.player_y, 0.02), snappedf(cs_mode.player_yaw, 0.005),
		snappedf(cs_mode.player_speed, 0.05), cs_mode.active_weapon_id,
	])
	for b in cs_mode.bots:
		actors.append([
			int(b.id), int(b.get("remote_peer_id", 0)), int(b.team), 1 if bool(b.alive) else 0, roundi(float(b.hp)),
			Vector2(b.local_xz), snappedf(float(b.get("y", 0.0)), 0.02), snappedf(float(b.yaw), 0.005),
			snappedf(float(b.get("move_spd", 0.0)), 0.05), String(b.weapon_id),
		])
	var hdr := [
		r.round_num, r.phase, snappedf(r.phase_timer, 0.05), r.ct_score, r.t_score,
		1 if r.bomb_planted else 0, r.bomb_site, snappedf(r.bomb_timer, 0.05), r.bomb_pos,
	]
	_rpc_sync_snapshot.rpc(hdr, actors)


func send_local_utility(kind: String, pos: Vector3, vel: Vector3) -> void:
	if not is_active() or cs_mode == null:
		return
	if is_host:
		if not remote_peers.is_empty():
			_rpc_spawn_utility.rpc(kind, pos, vel, cs_mode.rules.player_team)
	elif connected:
		_rpc_client_utility.rpc_id(1, kind, pos, vel)


@rpc("any_peer", "reliable")
func _rpc_client_utility(kind: String, pos: Vector3, vel: Vector3) -> void:
	if not is_host or cs_mode == null or not cs_mode.active:
		return
	var sid := _mp.get_remote_sender_id()
	if not remote_peers.has(sid) or not (kind in ["he", "flash", "smoke", "molo"]):
		return
	var team := int(remote_peers[sid].get("team", CoreDefusalRules.Team.CT))
	CSCombat.spawn_network_utility(cs_mode, kind, pos, vel.limit_length(24.0), team)
	for pid in remote_peers.keys():
		if int(pid) != sid:
			_rpc_spawn_utility.rpc_id(int(pid), kind, pos, vel.limit_length(24.0), team)


@rpc("authority", "reliable")
func _rpc_spawn_utility(kind: String, pos: Vector3, vel: Vector3, team: int) -> void:
	if is_host or cs_mode == null or not cs_mode.active:
		return
	CSCombat.spawn_network_utility(cs_mode, kind, pos, vel, team)


func _client_send_pose() -> void:
	if cs_mode == null:
		return
	_rpc_client_pose.rpc_id(1, cs_mode.player_local_xz, cs_mode.player_y, cs_mode.player_yaw, cs_mode.active_weapon_id, cs_mode.player_speed, cs_mode.player_alive)


func send_local_shot(from_w: Vector3, dir_w: Vector3, weapon_id: String) -> void:
	if not is_active() or is_host or not connected:
		return
	_rpc_client_shot.rpc_id(1, from_w, dir_w.normalized(), weapon_id)


func send_local_melee(from_w: Vector3, dir_w: Vector3, heavy: bool) -> void:
	if not is_active() or is_host or not connected:
		return
	_rpc_client_melee.rpc_id(1, from_w, dir_w.normalized(), heavy)


func send_local_plant(site: String, world_pos: Vector3) -> void:
	if not is_active() or is_host or not connected:
		return
	_rpc_client_plant.rpc_id(1, site, world_pos)


func send_local_defuse() -> void:
	if not is_active() or is_host or not connected:
		return
	_rpc_client_defuse.rpc_id(1)


func broadcast_kill(killer: String, victim: String, wid: String, hs: bool, team: int) -> void:
	if not is_active() or not is_host or remote_peers.is_empty():
		return
	_rpc_kill_feed.rpc(killer, victim, wid, hs, team)


@rpc("any_peer", "reliable")
func _rpc_client_plant(site: String, world_pos: Vector3) -> void:
	if not is_host or cs_mode == null or not cs_mode.active or cs_mode.rules.bomb_planted or not cs_mode.rules.is_live_combat():
		return
	var sid := _mp.get_remote_sender_id()
	if not remote_peers.has(sid) or int(remote_peers[sid].get("team", -1)) != CoreDefusalRules.Team.T:
		return
	var slot_id := int(remote_peers[sid].get("slot_bot_id", -1))
	var pname := String(remote_peers[sid].get("name", "玩家"))
	for b in cs_mode.bots:
		if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == sid and bool(b.alive):
			if not bool(b.get("has_c4", false)):
				return
			var b_site := CSMapBuilder.site_at(Vector2(b.local_xz), cs_mode.map_data, float(b.get("y", 0.0)))
			if b_site.is_empty():
				return
			var auth_pos: Vector3 = cs_mode.map_data.origin + Vector3(float(b.local_xz.x), float(b.get("y", 0.0)), float(b.local_xz.y))
			if cs_mode.rules.step_plant(CoreDefusalRules.PLANT_DURATION + 0.1, true, b_site, auth_pos):
				b["has_c4"] = false
				var cb: Node3D = b.get("c4_back", null) as Node3D
				if is_instance_valid(cb): cb.visible = false
				cs_mode.on_c4_planted(b_site, auth_pos, pname, b.wallet)
			break


@rpc("any_peer", "reliable")
func _rpc_client_defuse() -> void:
	if not is_host or cs_mode == null or not cs_mode.active or not cs_mode.rules.bomb_planted or not cs_mode.rules.is_bomb_active():
		return
	var sid := _mp.get_remote_sender_id()
	if not remote_peers.has(sid) or int(remote_peers[sid].get("team", -1)) != CoreDefusalRules.Team.CT:
		return
	var slot_id := int(remote_peers[sid].get("slot_bot_id", -1))
	var pname := String(remote_peers[sid].get("name", "玩家"))
	for b in cs_mode.bots:
		if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == sid and bool(b.alive):
			var b_pos: Vector3 = cs_mode.map_data.origin + Vector3(float(b.local_xz.x), float(b.get("y", 0.0)) + 1.0, float(b.local_xz.y))
			if b_pos.distance_to(cs_mode.rules.bomb_pos) > 3.2:
				return
			if cs_mode.rules.step_defuse(12.0, true, true):
				cs_mode.on_c4_defused(pname, b.wallet)
			break


@rpc("authority", "reliable")
func _rpc_kill_feed(killer: String, victim: String, wid: String, hs: bool, team: int) -> void:
	if is_host or cs_mode == null or not cs_mode.active:
		return
	cs_mode._push_kill(killer, victim, wid, hs, team)


@rpc("authority", "reliable")
func _rpc_match_sync(map_id: String, round_num: int, my_team: int, my_slot_id: int, ct_sc: int, t_sc: int, fmt := 0, is_ht := false, my_money := -1, my_kills := -1, my_deaths := -1) -> void:
	if is_host or cs_mode == null or cs_mode.game == null:
		return
	local_slot_bot_id = my_slot_id
	cs_mode.match_format = clampi(fmt, 0, 2)
	if not cs_mode.active or cs_mode.current_map_id != map_id:
		cs_mode.start(cs_mode.game, my_team, -1, map_id)
	elif is_ht or cs_mode.rules.player_team != my_team:
		cs_mode.rules.player_team = my_team
		cs_mode.rules.sides_swapped = true
		CoreTacticalEconomy.reset_for_halftime(cs_mode.player_wallet, my_team)
		cs_mode._setup_round_entities(true)
	else:
		cs_mode._setup_round_entities()
	cs_mode.rules.round_num = round_num
	cs_mode.rules.ct_score = ct_sc
	cs_mode.rules.t_score = t_sc
	if my_money >= 0: cs_mode.player_wallet["money"] = my_money
	if my_kills >= 0: cs_mode.player_kills = my_kills
	if my_deaths >= 0: cs_mode.player_deaths = my_deaths
	cs_mode.mark_hud_dirty()


@rpc("any_peer", "reliable")
func _rpc_hello(ver: int, pname: String) -> void:
	if not is_host:
		return
	var sid := _mp.get_remote_sender_id()
	if ver != PROTOCOL_VERSION:
		peer.disconnect_peer(sid)
		return
	if remote_peers.has(sid):
		var clean_name := pname.strip_edges().left(16)
		if clean_name.is_empty(): clean_name = "玩家-%d" % (sid % 100)
		remote_peers[sid]["name"] = clean_name
		var slot_id := int(remote_peers[sid].get("slot_bot_id", -1))
		if cs_mode:
			for b in cs_mode.bots:
				if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == sid:
					b["name"] = clean_name
					break
		peer_roster_changed.emit(remote_peers)


@rpc("authority", "reliable")
func _rpc_welcome(ver: int, map_id: String, team: int, slot_bot_id: int, round_num: int, ct_sc: int, t_sc: int, fmt := 0, my_money := -1) -> void:
	if ver != PROTOCOL_VERSION:
		close_room()
		return
	local_slot_bot_id = slot_bot_id
	if cs_mode and cs_mode.game:
		cs_mode.match_format = clampi(fmt, 0, 2)
		cs_mode.start(cs_mode.game, team, -1, map_id)
		cs_mode.rules.round_num = round_num
		cs_mode.rules.ct_score = ct_sc
		cs_mode.rules.t_score = t_sc
		if my_money >= 0: cs_mode.player_wallet["money"] = my_money
		cs_mode._show_banner("已加入 CS 5v5 局域网战局", "地图 %s · CT %d : %d T" % [String(cs_mode.map_data.get("name_cn", map_id)), ct_sc, t_sc], Color("5ef6b8"), 2.8)
		cs_mode.mark_hud_dirty()


@rpc("any_peer", "unreliable_ordered")
func _rpc_client_pose(xz: Vector2, y: float, yaw: float, wid: String, spd: float, alive_flag: bool) -> void:
	if not is_host or cs_mode == null:
		return
	var sid := _mp.get_remote_sender_id()
	if not remote_peers.has(sid):
		return
	var rec: Dictionary = remote_peers[sid]
	rec["xz"] = xz
	rec["y"] = y
	rec["yaw"] = yaw
	rec["weapon_id"] = wid
	rec["move_spd"] = clampf(spd, 0.0, 9.0)
	var slot_id := int(rec.get("slot_bot_id", -1))
	for b in cs_mode.bots:
		if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == sid:
			if bool(b.alive) and alive_flag:
				# Anti-cheat per-packet displacement cap (blocks 1-tick blink hacks without permanent freeze on lag/reposition!)
				b.local_xz = Vector2(b.local_xz).move_toward(xz, 9.5)
				b["y"] = move_toward(float(b.get("y", 0.0)), y, 6.0)
				b.yaw = yaw
				b["move_spd"] = float(rec.move_spd)
				var owns_w := wid == String(b.wallet.get("primary", "")) or wid == String(b.wallet.get("secondary", "")) or wid in ["knife", "usp", "glock", "he", "flash", "smoke", "molo", "c4"]
				if owns_w and String(b.weapon_id) != wid and not wid.is_empty():
					CSBotAI.equip_bot_weapon(b, wid)
			break


@rpc("any_peer", "reliable")
func _rpc_client_shot(from_w: Vector3, dir_w: Vector3, wid: String) -> void:
	## Exact authoritative LOS raycast for remote human gunfire (ZERO 8-deg cone aimbot, ZERO wall-pierce, phase-gated!).
	if not is_host or cs_mode == null or not cs_mode.active:
		return
	if not (cs_mode.rules.is_live_combat() or cs_mode.rules.is_bomb_active() or cs_mode.match_format == 2):
		return
	var sid := _mp.get_remote_sender_id()
	if not remote_peers.has(sid) or dir_w.length_squared() < 0.001:
		return
	var rec: Dictionary = remote_peers[sid]
	var slot_id := int(rec.get("slot_bot_id", -1))
	var shooter_name := String(rec.get("name", "玩家"))
	for b in cs_mode.bots:
		if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == sid and bool(b.alive):
			# Authoritative fire-rate & weapon ownership anti-cheat guard!
			var now_ms := Time.get_ticks_msec()
			var use_wid := wid if (wid == String(b.wallet.get("primary", "")) or wid == String(b.wallet.get("secondary", "")) or wid == String(b.weapon_id)) else String(b.weapon_id)
			var wcfg: Dictionary = cs_mode.weapon_cfg(use_wid)
			var min_gap_ms := int(52000.0 / maxf(40.0, float(wcfg.get("rpm", 600.0))))
			if now_ms - int(rec.get("last_shot_ms", 0)) < min_gap_ms:
				return
			rec["last_shot_ms"] = now_ms
			var rd := dir_w.normalized()
			var origin: Vector3 = cs_mode.map_data.origin
			var auth_eye := origin + Vector3(float(b.local_xz.x), float(b.get("y", 0.0)) + 1.56, float(b.local_xz.y))
			var eff_from := from_w if from_w.distance_to(auth_eye) <= 1.15 else auth_eye
			var wall_r := CSMapBuilder.raycast_map(eff_from - origin, (eff_from - origin) + rd * 130.0, cs_mode.map_data)
			var max_d: float = float(wall_r.dist) if bool(wall_r.hit) else 130.0
			var best_d := max_d
			var hit_bot: Dictionary = {}
			var hit_host := false
			var hit_zone := "chest"
			var b_team := int(b.team)
			if cs_mode.player_alive and cs_mode.rules.player_team != b_team:
				var hp_pos := origin + Vector3(cs_mode.player_local_xz.x, cs_mode.player_y, cs_mode.player_local_xz.y)
				var h_chk := CSCombat.ray_hitbox_3d(eff_from, rd, best_d, hp_pos, cs_mode.player_crouching)
				if bool(h_chk.hit):
					best_d = float(h_chk.dist); hit_host = true; hit_zone = String(h_chk.zone)
			for ob in cs_mode.bots:
				if not bool(ob.alive) or int(ob.team) == b_team or not is_instance_valid(ob.node):
					continue
				var ob_chk := CSCombat.ray_hitbox_3d(eff_from, rd, best_d, (ob.node as Node3D).global_position, false)
				if bool(ob_chk.hit):
					best_d = float(ob_chk.dist); hit_bot = ob; hit_host = false; hit_zone = String(ob_chk.zone)
			cs_mode.push_gunfire_ping(Vector2(b.local_xz), b_team)
			var hit_end := eff_from + rd * best_d
			_rpc_shot_fx.rpc(eff_from, hit_end, use_wid, sid)
			if hit_host:
				var p_arm := float(cs_mode.player_wallet.get("armor", 0.0))
				var p_hlm := bool(cs_mode.player_wallet.get("helmet", false))
				var dres := CoreTacticalBallistics.compute_damage(wcfg, hit_zone, best_d, p_arm, p_hlm)
				cs_mode.player_wallet["armor"] = maxf(0.0, p_arm - float(dres.armor_damage))
				cs_mode.player_hp = maxf(0.0, cs_mode.player_hp - float(dres.hp_damage))
				cs_mode.push_damage_arc(Vector2(b.local_xz), bool(dres.headshot), bool(dres.armored))
				var lethal_h := cs_mode.player_hp <= 0.0
				_rpc_hit_confirm.rpc_id(sid, bool(dres.headshot), bool(dres.armored), lethal_h, hit_end)
				if lethal_h:
					b["kills"] = int(b.get("kills", 0)) + 1
					CoreTacticalEconomy.award_kill(b.wallet, wcfg)
					cs_mode._kill_player(shooter_name, use_wid, bool(dres.headshot), b_team, b, eff_from)
			elif not hit_bot.is_empty():
				var was_alive_ob := bool(hit_bot.alive)
				var w_arm := float(hit_bot.wallet.get("armor", 0.0))
				var w_hlm := bool(hit_bot.wallet.get("helmet", false))
				var dres2 := CoreTacticalBallistics.compute_damage(wcfg, hit_zone, best_d, w_arm, w_hlm)
				hit_bot.wallet["armor"] = maxf(0.0, w_arm - float(dres2.armor_damage))
				cs_mode._damage_bot(hit_bot, float(dres2.hp_damage), bool(dres2.headshot), bool(dres2.armored), use_wid, shooter_name, false, rd, false, false)
				var lethal_b := was_alive_ob and not bool(hit_bot.alive)
				_rpc_hit_confirm.rpc_id(sid, bool(dres2.headshot), bool(dres2.armored), lethal_b, hit_end)
				if lethal_b:
					b["kills"] = int(b.get("kills", 0)) + 1
					CoreTacticalEconomy.award_kill(b.wallet, wcfg)
			break


@rpc("authority", "unreliable")
func _rpc_hit_confirm(hs: bool, armored: bool, lethal: bool, hit_pt: Vector3) -> void:
	## Gives LAN clients crisp instant hitmarkers, headshot dinks, kill chimes & spark VFX!
	if is_host or cs_mode == null or not cs_mode.active:
		return
	cs_mode.hitmarker_t = 0.28
	cs_mode.hitmarker_hs = hs
	cs_mode.hitmarker_kill = lethal
	if cs_mode.game and cs_mode.game.sound:
		if hs: cs_mode.game.sound.play("cs_dink_helmet" if armored else "cs_hs_flesh", -6.5, 1.0)
		elif armored: cs_mode.game.sound.play("cs_kevlar_hit", -9.5, 1.0)
		if lethal: cs_mode.game.sound.play("cs_kill_1", -7.0, 1.0)
	if cs_mode.game and cs_mode.game.fx:
		cs_mode.game.fx.burst(hit_pt, "ff3828" if hs else "ffe488", 16 if hs else 8, 1.1)
	cs_mode.mark_hud_dirty()


@rpc("authority", "unreliable")
func _rpc_shot_fx(from_w: Vector3, to_w: Vector3, wid: String, shooter_pid: int) -> void:
	## Replicates remote 3D gunshots & tracers to LAN clients so battlefields are never silent!
	if is_host or cs_mode == null or not cs_mode.active:
		return
	if _mp != null and shooter_pid == _mp.get_unique_id():
		return
	if is_instance_valid(cs_mode.prop_root):
		CSFXHelper.spawn_tracer(cs_mode.prop_root, from_w, to_w, Color("ffe88c") if wid != "awp" else Color("76f6ff"), cs_mode.tracers)
	if cs_mode.game and cs_mode.game.sound:
		var sfx := String(CSCombat.WEAPON_SFX.get(wid, "cs_m4"))
		cs_mode.game.sound.play_3d(sfx, from_w, -6.5, 1.0, 95.0)


@rpc("any_peer", "reliable")
func _rpc_client_melee(from_w: Vector3, dir_w: Vector3, heavy: bool) -> void:
	if not is_host or cs_mode == null or not cs_mode.active:
		return
	if not (cs_mode.rules.is_live_combat() or cs_mode.rules.is_bomb_active() or cs_mode.match_format == 2):
		return
	var sid := _mp.get_remote_sender_id()
	if not remote_peers.has(sid) or dir_w.length_squared() < 0.001:
		return
	var rec: Dictionary = remote_peers[sid]
	var slot_id := int(rec.get("slot_bot_id", -1))
	var shooter_name := String(rec.get("name", "玩家"))
	for b in cs_mode.bots:
		if int(b.get("id", -1)) == slot_id and int(b.get("remote_peer_id", 0)) == sid and bool(b.alive):
			var rd := dir_w.normalized()
			var origin: Vector3 = cs_mode.map_data.origin
			var eye := origin + Vector3(float(b.local_xz.x), float(b.get("y", 0.0)) + 1.56, float(b.local_xz.y))
			var b_team := int(b.team)
			var wcfg := cs_mode.weapon_cfg("knife").duplicate()
			wcfg["damage"] = 68.0 if heavy else 38.0
			var max_r := 2.75
			if cs_mode.player_alive and cs_mode.rules.player_team != b_team:
				var pp := origin + Vector3(cs_mode.player_local_xz.x, cs_mode.player_y + 1.1, cs_mode.player_local_xz.y)
				if eye.distance_to(pp) <= max_r and rd.dot((pp - eye).normalized()) > 0.50:
					var dres := CoreTacticalBallistics.compute_damage(wcfg, CoreTacticalBallistics.HIT_CHEST, eye.distance_to(pp), float(cs_mode.player_wallet.get("armor", 0.0)), false)
					cs_mode.player_hp = maxf(0.0, cs_mode.player_hp - float(dres.hp_damage))
					cs_mode.push_damage_arc(Vector2(b.local_xz), false, bool(dres.armored))
					if cs_mode.player_hp <= 0.0:
						b["kills"] = int(b.get("kills", 0)) + 1
						CoreTacticalEconomy.award_kill(b.wallet, wcfg)
						cs_mode._kill_player(shooter_name, "knife", false, b_team, b, eye)
					break
			for ob in cs_mode.bots:
				if not bool(ob.alive) or int(ob.team) == b_team or not is_instance_valid(ob.node):
					continue
				var bp := (ob.node as Node3D).global_position + Vector3.UP * 1.1
				if eye.distance_to(bp) <= max_r and rd.dot((bp - eye).normalized()) > 0.50:
					var was_a := bool(ob.alive)
					var dres2 := CoreTacticalBallistics.compute_damage(wcfg, CoreTacticalBallistics.HIT_CHEST, eye.distance_to(bp), float(ob.wallet.get("armor", 0.0)), false)
					cs_mode._damage_bot(ob, float(dres2.hp_damage), false, bool(dres2.armored), "knife", shooter_name, false, rd, false, false)
					if was_a and not bool(ob.alive):
						b["kills"] = int(b.get("kills", 0)) + 1
						CoreTacticalEconomy.award_kill(b.wallet, wcfg)
					break
			break


@rpc("authority", "unreliable_ordered")
func _rpc_sync_snapshot(hdr: Array, actors: Array) -> void:
	if is_host or cs_mode == null or not cs_mode.active or hdr.size() < 9:
		return
	var r := cs_mode.rules
	var was_planted := r.bomb_planted
	r.round_num = int(hdr[0])
	r.phase = int(hdr[1])
	r.phase_timer = float(hdr[2])
	r.ct_score = int(hdr[3])
	r.t_score = int(hdr[4])
	r.bomb_planted = int(hdr[5]) != 0
	r.bomb_site = String(hdr[6])
	r.bomb_timer = float(hdr[7])
	r.bomb_pos = Vector3(hdr[8])
	if r.bomb_planted and not was_planted:
		if is_instance_valid(cs_mode.planted_c4_node): cs_mode.planted_c4_node.queue_free()
		var c4_r := CSFXHelper.spawn_planted_c4(cs_mode.prop_root, r.bomb_pos)
		cs_mode.planted_c4_node = c4_r.node
		cs_mode.planted_c4_led = c4_r.led
	elif not r.bomb_planted and was_planted:
		if is_instance_valid(cs_mode.planted_c4_node): cs_mode.planted_c4_node.queue_free()
		cs_mode.planted_c4_node = null
		cs_mode.planted_c4_led = null

	var my_pid := _mp.get_unique_id() if _mp else 0
	for a_v in actors:
		if not (a_v is Array) or (a_v as Array).size() < 10:
			continue
		var a: Array = a_v
		var aid := int(a[0])
		var apid := int(a[1])
		var alive_now := int(a[3]) != 0
		if aid == local_slot_bot_id or (apid == my_pid and my_pid > 0):
			var was_me_alive := cs_mode.player_alive
			cs_mode.player_hp = float(a[4])
			if was_me_alive and not alive_now:
				var opp_t := CoreDefusalRules.Team.T if r.player_team == CoreDefusalRules.Team.CT else CoreDefusalRules.Team.CT
				cs_mode._kill_player("敌方", String(a[9]), false, opp_t)
			continue
		for b in cs_mode.bots:
			if int(b.get("id", -1)) == aid:
				var was_b_alive := bool(b.alive)
				b["remote_peer_id"] = apid if apid > 0 else 1
				b.alive = alive_now
				b.hp = float(a[4])
				# Authoritative logical pose (visual 3D node interpolates smoothly in CSBotAI.tick!)
				b.local_xz = Vector2(a[5])
				b["y"] = float(a[6])
				b.yaw = float(a[7])
				if not was_b_alive and alive_now:
					var rn0: Node3D = b.get("node", null) as Node3D
					if is_instance_valid(rn0):
						rn0.position = cs_mode.map_data.origin + Vector3(float(b.local_xz.x), float(b.get("y", 0.0)), float(b.local_xz.y))
						rn0.rotation.y = float(b.yaw)
				b["move_spd"] = float(a[8])
				var w_str := String(a[9])
				if not w_str.is_empty() and String(b.weapon_id) != w_str:
					CSBotAI.equip_bot_weapon(b, w_str)
				if was_b_alive and not alive_now:
					b["death_t"] = 0.001
				elif not was_b_alive and alive_now:
					b["death_t"] = 0.0
					var rn: Node3D = b.get("node", null) as Node3D
					if is_instance_valid(rn): rn.visible = true
					var ci: Node3D = b.get("char_inst", null) as Node3D
					if is_instance_valid(ci): ci.rotation = Vector3.ZERO; ci.position = Vector3.ZERO
					var wh: Node3D = b.get("w_holder", null) as Node3D
					if is_instance_valid(wh): wh.visible = true
				break
	cs_mode.mark_hud_dirty()
