class_name PlatformLanDiscovery
extends RefCounted
## Layer 2 Shared LAN Room Discovery, Short Room-Code Codec & Private-IP Guard.
## Reusable across CS 5v5, Duo Resonance, and Party Co-op without any upward games/* dependency.

const CODE_ALPHABET := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const DISCOVERY_MAGIC := "SKYWAKE_LAN_V2"

var _udp: PacketPeerUDP = null
var _listen_port := 0
var _rooms: Dictionary = {} # key "ip:port" -> {ip, port, mode, map, host, players, max_players, seen_ms}


static func is_lan_ip(ip: String) -> bool:
	var s := ip.strip_edges()
	if s == "127.0.0.1" or s == "localhost" or s == "::1":
		return true
	var parts := s.split(".")
	if parts.size() != 4:
		return false
	var nums: Array[int] = []
	for p in parts:
		if not p.is_valid_int():
			return false
		var v := int(p)
		if v < 0 or v > 255:
			return false
		nums.append(v)
	if nums[0] == 10:
		return true
	if nums[0] == 192 and nums[1] == 168:
		return true
	if nums[0] == 172 and nums[1] >= 16 and nums[1] <= 31:
		return true
	return false


static func local_lan_ip() -> String:
	for addr in IP.get_local_addresses():
		var s := String(addr)
		if ":" in s or s == "127.0.0.1":
			continue
		if is_lan_ip(s):
			return s
	return "127.0.0.1"


static func encode_room_code(ip: String) -> String:
	## Encodes a standard IPv4 LAN address into a short 6-character shareable room code (e.g. for mobile input!).
	var parts := ip.strip_edges().split(".")
	if parts.size() != 4:
		return ""
	var val := 0
	for p in parts:
		if not p.is_valid_int():
			return ""
		var b := clampi(int(p), 0, 255)
		val = (val << 8) | b
	var out := ""
	var base := CODE_ALPHABET.length()
	for _i in 7:
		out = CODE_ALPHABET[val % base] + out
		val = int(val / base)
	return out


static func decode_room_code(raw: String) -> String:
	## Accepts EITHER a direct IPv4 string ("192.168.1.12") OR a 7-char room code ("3K7P9A2") -> returns valid LAN IP or "".
	var s := raw.strip_edges().to_upper()
	if s.is_empty():
		return ""
	if is_lan_ip(s.to_lower()):
		return s.to_lower()
	var clean := s.replace("-", "").replace(" ", "")
	if clean.length() != 7:
		return ""
	var base := CODE_ALPHABET.length()
	var val := 0
	for i in clean.length():
		var idx := CODE_ALPHABET.find(clean[i])
		if idx < 0:
			return ""
		val = val * base + idx
	var b0 := (val >> 24) & 0xFF
	var b1 := (val >> 16) & 0xFF
	var b2 := (val >> 8) & 0xFF
	var b3 := val & 0xFF
	var ip := "%d.%d.%d.%d" % [b0, b1, b2, b3]
	return ip if is_lan_ip(ip) else ""


func start_listening(port: int) -> bool:
	stop()
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	if _udp.bind(port) != OK:
		_udp.close()
		_udp = null
		return false
	_listen_port = port
	return true


func stop() -> void:
	if _udp != null:
		_udp.close()
		_udp = null
	_listen_port = 0
	_rooms.clear()


func broadcast_room(broadcast_port: int, game_port: int, mode: String, map_name: String, host_name: String, players: int, max_players: int) -> void:
	var tx := PacketPeerUDP.new()
	tx.set_broadcast_enabled(true)
	var payload := JSON.stringify({
		"magic": DISCOVERY_MAGIC,
		"port": game_port,
		"mode": mode,
		"map": map_name,
		"host": host_name,
		"players": players,
		"max_players": max_players,
		"ip": local_lan_ip(),
	}).to_utf8_buffer()
	if tx.set_dest_address("255.255.255.255", broadcast_port) == OK:
		tx.put_packet(payload)
	# Also unicast subnet broadcast (.255) for Android hotspots that drop 255.255.255.255!
	var lip := local_lan_ip()
	var parts := lip.split(".")
	if parts.size() == 4:
		var sub_bcast := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
		if tx.set_dest_address(sub_bcast, broadcast_port) == OK:
			tx.put_packet(payload)
	tx.close()


func poll(mode_filter := "", ttl_ms := 4500) -> Array[Dictionary]:
	var now := Time.get_ticks_msec()
	if _udp != null:
		while _udp.get_available_packet_count() > 0:
			var pkt := _udp.get_packet()
			var src_ip := _udp.get_packet_ip()
			var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
			if typeof(parsed) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = parsed
			if String(d.get("magic", "")) != DISCOVERY_MAGIC:
				continue
			var ip_use := src_ip if is_lan_ip(src_ip) else String(d.get("ip", ""))
			if not is_lan_ip(ip_use):
				continue
			var gport := int(d.get("port", 0))
			if gport <= 0:
				continue
			var key := "%s:%d" % [ip_use, gport]
			_rooms[key] = {
				"ip": ip_use,
				"port": gport,
				"mode": String(d.get("mode", "")),
				"map": String(d.get("map", "")),
				"host": String(d.get("host", "LAN")),
				"players": int(d.get("players", 1)),
				"max_players": int(d.get("max_players", 2)),
				"seen_ms": now,
			}
	var out: Array[Dictionary] = []
	for k in _rooms.keys():
		var info: Dictionary = _rooms[k]
		if now - int(info.get("seen_ms", 0)) > ttl_ms:
			_rooms.erase(k)
			continue
		if not mode_filter.is_empty() and String(info.get("mode", "")) != mode_filter:
			continue
		out.append(info)
	return out
