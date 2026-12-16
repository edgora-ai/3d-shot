extends RefCounted

const PATH = "user://skywake-v1.cfg"
const MAX_LAP_SECONDS = 9223372036854775807 / 100.
var path := PATH
var lit: Array[int] = []
var shards: Array[int] = []
var checkpoint := -1
var best := 0.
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
	return save_config(config,path)
