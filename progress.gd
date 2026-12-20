extends RefCounted

const PATH = "user://skywake-v1.cfg"
const MAX_LAP_SECONDS = 9223372036854775807 / 100.
var path := PATH
var lit: Array[int] = []
var shards: Array[int] = []
var checkpoint := -1
var best := 0.
var credits := 0
var weapon_tiers: Array[int] = []
var car_mods := {"nitro": 0, "drift": 0, "aero": 0}
var speed_best: Array[int] = [0, 0, 0, 0, 0, 0]
var core_build := 0
var achievements: Array[int] = []
var read_error: Error = OK

static func load_config(config: ConfigFile, source: String, fields: Dictionary) -> Error:
	if not FileAccess.file_exists(source): return OK
	var result := config.load(source)
	if result!=OK: return result
	for section in fields:
		for key in fields[section]:
			if config.has_section_key(section,key): return OK
	return ERR_FILE_CORRUPT

static func valid_ids(values: Variant, count: int) -> Array[int]:
	var ids: Array[int] = []
	if values is Array or values is PackedInt32Array or values is PackedInt64Array:
		for id in values:
			if id is int and id>=0 and id<count and not ids.has(id): ids.append(id)
	return ids

func read():
	var config := ConfigFile.new()
	read_error = load_config(config,path,{"island":["lit","shards","checkpoint"],"rally":["best"]})
	if read_error!=OK: return
	lit = valid_ids(config.get_value("island","lit",[]),6)
	if lit.size()<6: lit.erase(5)
	shards = valid_ids(config.get_value("island","shards",[]),24)
	var saved_site: Variant = config.get_value("island","checkpoint",-1)
	checkpoint = saved_site if saved_site is int and saved_site in lit else -1
	var record: Variant = config.get_value("rally","best",0.)
	best = record if (record is int or record is float) and is_finite(record) and record>0. and record<MAX_LAP_SECONDS else 0.
	var saved_credits: Variant = config.get_value("workshop","credits",0)
	credits = maxi(0, saved_credits) if saved_credits is int else 0
	weapon_tiers = valid_ids(config.get_value("workshop","weapons",[]),8)
	car_mods = {"nitro": 0, "drift": 0, "aero": 0}
	for mk in ["nitro", "drift", "aero"]:
		var mv: Variant = config.get_value("workshop","car_"+mk,0)
		if mv is int: car_mods[mk] = clampi(mv, 0, 1)
	speed_best = [0, 0, 0, 0, 0, 0]
	var sb: Variant = config.get_value("workshop","speed_best",[])
	if sb is Array:
		for si in mini(6, sb.size()):
			if sb[si] is int: speed_best[si] = clampi(sb[si], 0, 999)
	var cb: Variant = config.get_value("workshop","core_build",0)
	core_build = clampi(cb, 0, 3) if cb is int else 0
	achievements = valid_ids(config.get_value("workshop","achievements",[]),10)

func has_weapon_tier2(slot: int) -> bool:
	return slot in weapon_tiers

func car_mod(key: String) -> int:
	return int(car_mods.get(key, 0))

static func save_config(config: ConfigFile, destination: String) -> Error:
	var staging := "%s.%d-%d.tmp" % [destination,OS.get_process_id(),Time.get_ticks_usec()]
	if FileAccess.file_exists(staging): return ERR_ALREADY_EXISTS
	var file := FileAccess.open(staging,FileAccess.WRITE)
	if not file: return FileAccess.get_open_error()
	var bytes := config.encode_to_text().to_utf8_buffer()
	file.store_buffer(bytes)
	file.flush()
	var result := file.get_error()
	file.close()
	if result==OK and FileAccess.get_file_as_bytes(staging)!=bytes: result = ERR_FILE_CANT_WRITE
	if result==OK: result = DirAccess.rename_absolute(staging,destination)
	if result!=OK: DirAccess.remove_absolute(staging)
	return result

func save() -> Error:
	if read_error!=OK: return read_error
	var config := ConfigFile.new()
	config.set_value("island","lit",Array(lit))
	config.set_value("island","shards",Array(shards))
	config.set_value("island","checkpoint",checkpoint)
	config.set_value("rally","best",best)
	config.set_value("workshop","credits",credits)
	config.set_value("workshop","weapons",Array(weapon_tiers))
	for mk in ["nitro", "drift", "aero"]:
		config.set_value("workshop","car_"+mk,int(car_mods.get(mk, 0)))
	config.set_value("workshop","speed_best",Array(speed_best))
	config.set_value("workshop","core_build",core_build)
	config.set_value("workshop","achievements",Array(achievements))
	return save_config(config,path)
