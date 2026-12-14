extends RefCounted

const PATH = "user://skywake-v1.cfg"
var path := PATH
var lit: Array[int] = []
var shards: Array[int] = []
var checkpoint := -1
var best := 0.

func read():
	if not FileAccess.file_exists(path): return
	var config := ConfigFile.new()
	var result := config.load(path)
	if result!=OK:
		push_warning("无法读取进度："+error_string(result))
		return
	lit.clear()
	shards.clear()
	for id in config.get_value("island","lit",[]):
		if id is int and id>=0 and id<6 and not lit.has(id): lit.append(id)
	for id in config.get_value("island","shards",[]):
		if id is int and id>=0 and id<24 and not shards.has(id): shards.append(id)
	checkpoint = config.get_value("island","checkpoint",-1)
	if not lit.has(checkpoint): checkpoint = -1
	best = maxf(0.,config.get_value("rally","best",0.))

func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("island","lit",Array(lit))
	config.set_value("island","shards",Array(shards))
	config.set_value("island","checkpoint",checkpoint)
	config.set_value("rally","best",best)
	var result := config.save(path)
	if result!=OK: push_error("存档失败："+error_string(result))
	return result
