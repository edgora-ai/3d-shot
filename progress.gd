extends RefCounted

const PATH = "user://skywake-v1.cfg"
const SCHEMA_VERSION := 2
const MAX_LAP_SECONDS = 9223372036854775807 / 100.
var path := PATH
var schema_version := SCHEMA_VERSION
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
var current_map := 0
var map_lit := {}      # map_id -> Array[int]
var map_shards := {}   # map_id -> Array[int]
var map_checkpoints := {} # map_id -> int
var map_speed_best := {}
var map_shrines := {}
var map_spirits := {}
var map_bosses := {}
var map_outer_beacons := {}
var map_terminals := {}
var map_opened_chests := {}
var map_sky_relics := {}
var map_city_chests := {}
var map_sky_rings := {}
var map_chem_puzzles := {}
var survival_bag := {}
var opened_chests: Array[int] = []
var car_paint := 0
var car_custom_paint := ""
var shrines_cleared: Array[int] = []
var spirits_found: Array[int] = []
var defeated_bosses: Array[int] = []
var unlocked_paints: Array[String] = []
var outer_beacons: Array[int] = []
var story_chapter := 0
var terminals_used: Array[int] = []
var sky_relics: Array[int] = []
var city_chests: Array[int] = []
var sky_rings: Array[int] = []
var chem_puzzles: Array[int] = []
var missions_done := 0
var br_wins := 0
var br_matches := 0
var br_kills := 0
var br_top10 := 0
var br_elo := 1000
var br_best_kills := 0
var arena_best_wave := 0
var boss_best_time := 0.0
var duo_clears := 0
var cs_matches := 0
var cs_wins := 0
var cs_kills := 0
var cs_hs_kills := 0
var cs_mvps := 0
var cs_elo := 1000
var cs_map_wins := {}
var cs_stattrak := {}
var unlocked_finishes: Array[int] = [0, 1, 2, 3]
var read_error: Error = OK

static func _try_load_config(config: ConfigFile, file_path: String, fields: Dictionary) -> Error:
	config.clear()
	var result := config.load(file_path)
	if result != OK: return result
	for section in fields:
		for key in fields[section]:
			if config.has_section_key(section, key): return OK
	return ERR_FILE_CORRUPT

static func load_config(config: ConfigFile, source: String, fields: Dictionary) -> Error:
	var backup := source + ".bak"
	if FileAccess.file_exists(source):
		var res := _try_load_config(config, source, fields)
		if res == OK: return OK
		if FileAccess.file_exists(backup) and _try_load_config(config, backup, fields) == OK:
			DirAccess.copy_absolute(backup, source)
			return OK
		return res
	if FileAccess.file_exists(backup):
		var bres := _try_load_config(config, backup, fields)
		if bres == OK:
			DirAccess.copy_absolute(backup, source)
			return OK
		return bres
	return OK

static func valid_ids(values: Variant, count: int) -> Array[int]:
	var ids: Array[int] = []
	if values is Array or values is PackedInt32Array or values is PackedInt64Array:
		for id in values:
			if id is int and id>=0 and id<count and not ids.has(id): ids.append(id)
	return ids

func total_shrines_cleared() -> int:
	map_shrines[current_map] = shrines_cleared.duplicate()
	var total := 0
	for k in map_shrines:
		var arr = map_shrines[k]
		if arr is Array: total += arr.size()
	return maxi(total, shrines_cleared.size())

static func _valid_speed_best(values: Variant) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0, 0, 0]
	if values is Array:
		for si in mini(6, values.size()):
			if values[si] is int: out[si] = clampi(values[si], 0, 999)
	return out

func _sync_current_to_maps():
	map_lit[current_map] = lit.duplicate()
	map_shards[current_map] = shards.duplicate()
	map_checkpoints[current_map] = checkpoint
	map_speed_best[current_map] = speed_best.duplicate()
	map_shrines[current_map] = shrines_cleared.duplicate()
	map_spirits[current_map] = spirits_found.duplicate()
	map_bosses[current_map] = defeated_bosses.duplicate()
	map_outer_beacons[current_map] = outer_beacons.duplicate()
	map_terminals[current_map] = terminals_used.duplicate()
	map_opened_chests[current_map] = opened_chests.duplicate()
	map_sky_relics[current_map] = sky_relics.duplicate()
	map_city_chests[current_map] = city_chests.duplicate()
	map_sky_rings[current_map] = sky_rings.duplicate()
	map_chem_puzzles[current_map] = chem_puzzles.duplicate()

func _load_map_slot(map_id: int):
	current_map = map_id
	lit = valid_ids(map_lit.get(map_id, []), 6)
	shards = valid_ids(map_shards.get(map_id, []), 24)
	var cp_m := int(map_checkpoints.get(map_id, -1))
	checkpoint = cp_m if cp_m in lit else -1
	speed_best = _valid_speed_best(map_speed_best.get(map_id, []))
	shrines_cleared = valid_ids(map_shrines.get(map_id, []), 8)
	spirits_found = valid_ids(map_spirits.get(map_id, []), 16)
	defeated_bosses = valid_ids(map_bosses.get(map_id, []), 8)
	outer_beacons = valid_ids(map_outer_beacons.get(map_id, []), 8)
	terminals_used = valid_ids(map_terminals.get(map_id, []), 8)
	opened_chests = valid_ids(map_opened_chests.get(map_id, []), 16)
	sky_relics = valid_ids(map_sky_relics.get(map_id, []), 16)
	city_chests = valid_ids(map_city_chests.get(map_id, []), 16)
	sky_rings = valid_ids(map_sky_rings.get(map_id, []), 16)
	chem_puzzles = valid_ids(map_chem_puzzles.get(map_id, []), 16)

func switch_map(map_id: int):
	_sync_current_to_maps()
	_load_map_slot(map_id)

func read():
	var config := ConfigFile.new()
	read_error = load_config(config,path,{"island":["lit","shards","checkpoint"],"rally":["best"],"workshop":["credits","weapons","core_build"]})
	if read_error!=OK: return
	var sv_v: Variant = config.get_value("meta", "schema_version", 1)
	schema_version = clampi(sv_v, 1, SCHEMA_VERSION) if sv_v is int else 1
	if schema_version < SCHEMA_VERSION:
		schema_version = SCHEMA_VERSION
	lit = valid_ids(config.get_value("island","lit",[]),6)
	if lit.size()<6: lit.erase(5)
	shards = valid_ids(config.get_value("island","shards",[]),24)
	map_lit[0] = lit.duplicate()
	map_shards[0] = shards.duplicate()
	for mid in [1, 2]:
		var ml := valid_ids(config.get_value("island", "lit_m%d" % mid, []), 6)
		if ml.size() < 6: ml.erase(5)
		map_lit[mid] = ml
		map_shards[mid] = valid_ids(config.get_value("island", "shards_m%d" % mid, []), 24)
		var cp_mid: Variant = config.get_value("island", "checkpoint_m%d" % mid, -1)
		map_checkpoints[mid] = cp_mid if (cp_mid is int and cp_mid in ml) else -1
	var saved_site: Variant = config.get_value("island","checkpoint",-1)
	checkpoint = saved_site if saved_site is int and saved_site in lit else -1
	map_checkpoints[0] = checkpoint
	var saved_map: Variant = config.get_value("island", "current_map", 0)
	var record: Variant = config.get_value("rally","best",0.)
	best = record if (record is int or record is float) and is_finite(record) and record>0. and record<MAX_LAP_SECONDS else 0.
	var saved_credits: Variant = config.get_value("workshop","credits",0)
	credits = maxi(0, saved_credits) if saved_credits is int else 0
	weapon_tiers = valid_ids(config.get_value("workshop","weapons",[]),8)
	car_mods = {"nitro": 0, "drift": 0, "aero": 0}
	for mk in ["nitro", "drift", "aero"]:
		var mv: Variant = config.get_value("workshop","car_"+mk,0)
		if mv is int: car_mods[mk] = clampi(mv, 0, 3)
	speed_best = _valid_speed_best(config.get_value("workshop","speed_best",[]))
	map_speed_best[0] = speed_best.duplicate()
	var cb: Variant = config.get_value("workshop","core_build",0)
	core_build = clampi(cb, 0, 3) if cb is int else 0
	achievements = valid_ids(config.get_value("workshop","achievements",[]),10)
	shrines_cleared = valid_ids(config.get_value("world","shrines",[]), 8)
	spirits_found = valid_ids(config.get_value("world","spirits",[]), 16)
	defeated_bosses = valid_ids(config.get_value("world","bosses",[]), 8)
	outer_beacons = valid_ids(config.get_value("world","outer_beacons",[]), 8)
	terminals_used = valid_ids(config.get_value("world","terminals",[]), 8)
	opened_chests = valid_ids(config.get_value("world", "opened_chests", []), 16)
	sky_relics = valid_ids(config.get_value("world", "sky_relics", []), 16)
	city_chests = valid_ids(config.get_value("world", "city_chests", []), 16)
	sky_rings = valid_ids(config.get_value("world", "sky_rings", []), 16)
	chem_puzzles = valid_ids(config.get_value("world", "chem_puzzles", []), 16)
	map_shrines[0] = shrines_cleared.duplicate()
	map_spirits[0] = spirits_found.duplicate()
	map_bosses[0] = defeated_bosses.duplicate()
	map_outer_beacons[0] = outer_beacons.duplicate()
	map_terminals[0] = terminals_used.duplicate()
	map_opened_chests[0] = opened_chests.duplicate()
	map_sky_relics[0] = sky_relics.duplicate()
	map_city_chests[0] = city_chests.duplicate()
	map_sky_rings[0] = sky_rings.duplicate()
	map_chem_puzzles[0] = chem_puzzles.duplicate()
	for mid in [1, 2]:
		var sfx := "_m%d" % mid
		map_speed_best[mid] = _valid_speed_best(config.get_value("workshop", "speed_best" + sfx, []))
		map_shrines[mid] = valid_ids(config.get_value("world", "shrines" + sfx, []), 8)
		map_spirits[mid] = valid_ids(config.get_value("world", "spirits" + sfx, []), 16)
		map_bosses[mid] = valid_ids(config.get_value("world", "bosses" + sfx, []), 8)
		map_outer_beacons[mid] = valid_ids(config.get_value("world", "outer_beacons" + sfx, []), 8)
		map_terminals[mid] = valid_ids(config.get_value("world", "terminals" + sfx, []), 8)
		map_opened_chests[mid] = valid_ids(config.get_value("world", "opened_chests" + sfx, []), 16)
		map_sky_relics[mid] = valid_ids(config.get_value("world", "sky_relics" + sfx, []), 16)
		map_city_chests[mid] = valid_ids(config.get_value("world", "city_chests" + sfx, []), 16)
		map_sky_rings[mid] = valid_ids(config.get_value("world", "sky_rings" + sfx, []), 16)
		map_chem_puzzles[mid] = valid_ids(config.get_value("world", "chem_puzzles" + sfx, []), 16)
	if saved_map is int and saved_map in [0, 1, 2] and saved_map != 0:
		_load_map_slot(saved_map)
	var up_v: Variant = config.get_value("world","paints",[])
	unlocked_paints.clear()
	if up_v is Array:
		for hx in up_v:
			if hx is String and not unlocked_paints.has(hx): unlocked_paints.append(hx)
	var sc_v: Variant = config.get_value("world","story_chapter",0)
	story_chapter = clampi(sc_v, 0, 6) if sc_v is int else 0
	var md_v: Variant = config.get_value("world","missions_done",0)
	missions_done = maxi(0, md_v) if md_v is int else 0
	var bw_v: Variant = config.get_value("world","br_wins",0)
	br_wins = maxi(0, bw_v) if bw_v is int else 0
	var brm_v: Variant = config.get_value("world","br_matches",0)
	br_matches = maxi(0, brm_v) if brm_v is int else 0
	var brk_v: Variant = config.get_value("world","br_kills",0)
	br_kills = maxi(0, brk_v) if brk_v is int else 0
	var brt_v: Variant = config.get_value("world","br_top10",0)
	br_top10 = maxi(0, brt_v) if brt_v is int else 0
	var bre_v: Variant = config.get_value("world","br_elo",1000)
	br_elo = clampi(bre_v, 600, 3000) if bre_v is int else 1000
	var bk_v: Variant = config.get_value("world","br_best_kills",0)
	br_best_kills = maxi(0, bk_v) if bk_v is int else 0
	var abw_v: Variant = config.get_value("world","arena_best_wave",0)
	arena_best_wave = maxi(0, abw_v) if abw_v is int else 0
	var bbt_v: Variant = config.get_value("world","boss_best_time",0.0)
	boss_best_time = maxf(0.0, float(bbt_v)) if (bbt_v is float or bbt_v is int) else 0.0
	var dc_v: Variant = config.get_value("world","duo_clears",0)
	duo_clears = maxi(0, dc_v) if dc_v is int else 0
	var csm_v: Variant = config.get_value("cs_career", "matches", 0)
	cs_matches = maxi(0, csm_v) if csm_v is int else 0
	var csw_v: Variant = config.get_value("cs_career", "wins", 0)
	cs_wins = maxi(0, csw_v) if csw_v is int else 0
	var csk_v: Variant = config.get_value("cs_career", "kills", 0)
	cs_kills = maxi(0, csk_v) if csk_v is int else 0
	var csh_v: Variant = config.get_value("cs_career", "hs_kills", 0)
	cs_hs_kills = maxi(0, csh_v) if csh_v is int else 0
	var csmvp_v: Variant = config.get_value("cs_career", "mvps", 0)
	cs_mvps = maxi(0, csmvp_v) if csmvp_v is int else 0
	var cse_v: Variant = config.get_value("cs_career", "elo", 1000)
	cs_elo = clampi(cse_v, 600, 2600) if cse_v is int else 1000
	var csmw_v: Variant = config.get_value("cs_career", "map_wins", {})
	cs_map_wins = csmw_v.duplicate() if csmw_v is Dictionary else {}
	var csst_v: Variant = config.get_value("cs_career", "stattrak", {})
	cs_stattrak = csst_v.duplicate() if csst_v is Dictionary else {}
	var uf_v: Variant = config.get_value("cs_career", "unlocked_finishes", [0, 1, 2, 3])
	unlocked_finishes = valid_ids(uf_v, 16)
	for base_f in [0, 1, 2, 3]:
		if not unlocked_finishes.has(base_f): unlocked_finishes.append(base_f)
	var cp_v: Variant = config.get_value("workshop", "car_paint", 0)
	car_paint = maxi(0, cp_v) if cp_v is int else 0
	var ccp_v: Variant = config.get_value("workshop", "car_custom_paint", "")
	car_custom_paint = String(ccp_v) if ccp_v is String else ""
	var bag_v: Variant = config.get_value("world", "survival_bag", {})
	survival_bag.clear()
	if bag_v is Dictionary:
		for bk in bag_v:
			if bk is String and (bag_v[bk] is int or bag_v[bk] is float):
				survival_bag[bk] = clampi(int(bag_v[bk]), 0, 99)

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
	if result==OK:
		var backup := destination + ".bak"
		if FileAccess.file_exists(destination):
			DirAccess.copy_absolute(destination, backup)
		result = DirAccess.rename_absolute(staging,destination)
		if result != OK and FileAccess.file_exists(destination):
			DirAccess.remove_absolute(destination)
			result = DirAccess.rename_absolute(staging, destination)
		if result != OK and FileAccess.file_exists(backup) and not FileAccess.file_exists(destination):
			DirAccess.rename_absolute(backup, destination)
		elif result == OK and FileAccess.file_exists(backup):
			DirAccess.remove_absolute(backup)
	if result!=OK: DirAccess.remove_absolute(staging)
	return result

func save() -> Error:
	if read_error!=OK: return read_error
	_sync_current_to_maps()
	var config := ConfigFile.new()
	schema_version = SCHEMA_VERSION
	config.set_value("meta", "schema_version", SCHEMA_VERSION)
	config.set_value("island","current_map",current_map)
	config.set_value("island","lit",Array(map_lit.get(0, lit)))
	config.set_value("island","shards",Array(map_shards.get(0, shards)))
	for mid in [1, 2]:
		var sfx := "_m%d" % mid
		config.set_value("island", "lit" + sfx, Array(map_lit.get(mid, [])))
		config.set_value("island", "shards" + sfx, Array(map_shards.get(mid, [])))
		config.set_value("island", "checkpoint" + sfx, int(map_checkpoints.get(mid, -1)))
		config.set_value("workshop", "speed_best" + sfx, Array(map_speed_best.get(mid, [0, 0, 0, 0, 0, 0])))
		config.set_value("world", "shrines" + sfx, Array(map_shrines.get(mid, [])))
		config.set_value("world", "spirits" + sfx, Array(map_spirits.get(mid, [])))
		config.set_value("world", "bosses" + sfx, Array(map_bosses.get(mid, [])))
		config.set_value("world", "outer_beacons" + sfx, Array(map_outer_beacons.get(mid, [])))
		config.set_value("world", "terminals" + sfx, Array(map_terminals.get(mid, [])))
		config.set_value("world", "opened_chests" + sfx, Array(map_opened_chests.get(mid, [])))
		config.set_value("world", "sky_relics" + sfx, Array(map_sky_relics.get(mid, [])))
		config.set_value("world", "city_chests" + sfx, Array(map_city_chests.get(mid, [])))
		config.set_value("world", "sky_rings" + sfx, Array(map_sky_rings.get(mid, [])))
		config.set_value("world", "chem_puzzles" + sfx, Array(map_chem_puzzles.get(mid, [])))
	config.set_value("island","checkpoint",int(map_checkpoints.get(0, checkpoint)))
	config.set_value("rally","best",best)
	config.set_value("workshop","credits",credits)
	config.set_value("workshop","weapons",Array(weapon_tiers))
	for mk in ["nitro", "drift", "aero"]:
		config.set_value("workshop","car_"+mk,int(car_mods.get(mk, 0)))
	config.set_value("workshop","speed_best",Array(map_speed_best.get(0, speed_best)))
	config.set_value("workshop","core_build",core_build)
	config.set_value("workshop","achievements",Array(achievements))
	config.set_value("world","shrines",Array(map_shrines.get(0, shrines_cleared)))
	config.set_value("world","spirits",Array(map_spirits.get(0, spirits_found)))
	config.set_value("world","bosses",Array(map_bosses.get(0, defeated_bosses)))
	config.set_value("world","outer_beacons",Array(map_outer_beacons.get(0, outer_beacons)))
	config.set_value("world","terminals",Array(map_terminals.get(0, terminals_used)))
	config.set_value("world","paints",Array(unlocked_paints))
	config.set_value("world","story_chapter",story_chapter)
	config.set_value("world","missions_done",missions_done)
	config.set_value("world","br_wins",br_wins)
	config.set_value("world","br_matches",br_matches)
	config.set_value("world","br_kills",br_kills)
	config.set_value("world","br_top10",br_top10)
	config.set_value("world","br_elo",br_elo)
	config.set_value("world","br_best_kills",br_best_kills)
	config.set_value("world","arena_best_wave",arena_best_wave)
	config.set_value("world","boss_best_time",boss_best_time)
	config.set_value("world","duo_clears",duo_clears)
	config.set_value("cs_career", "matches", cs_matches)
	config.set_value("cs_career", "wins", cs_wins)
	config.set_value("cs_career", "kills", cs_kills)
	config.set_value("cs_career", "hs_kills", cs_hs_kills)
	config.set_value("cs_career", "mvps", cs_mvps)
	config.set_value("cs_career", "elo", cs_elo)
	config.set_value("cs_career", "map_wins", cs_map_wins)
	config.set_value("cs_career", "stattrak", cs_stattrak)
	config.set_value("cs_career", "unlocked_finishes", Array(unlocked_finishes))
	config.set_value("workshop","car_paint",car_paint)
	config.set_value("workshop","car_custom_paint",car_custom_paint)
	config.set_value("world","opened_chests",Array(map_opened_chests.get(0, opened_chests)))
	config.set_value("world","sky_relics",Array(map_sky_relics.get(0, sky_relics)))
	config.set_value("world","city_chests",Array(map_city_chests.get(0, city_chests)))
	config.set_value("world","sky_rings",Array(map_sky_rings.get(0, sky_rings)))
	config.set_value("world","chem_puzzles",Array(map_chem_puzzles.get(0, chem_puzzles)))
	config.set_value("world","survival_bag",survival_bag)
	return save_config(config,path)
