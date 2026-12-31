class_name CSClassicMaps
extends RefCounted
## Layer 3 Classic CS 5v5 Map Catalog & Dispatcher.
## Dispatches to dedicated multi-elevation map builders: CSMapDust2, CSMapMirage, CSMapInferno!

const MAPS := [
	{"id": "de_dust2",   "code": "de_dust2",   "name_cn": "炙热沙城 II", "short": "Dust2",   "tag": "经典沙漠爆破", "accent": Color("f0bc68"), "desc": "沙漠高地 · 中门X箱 · A小高架桥下通道", "subtitle": "沙漠高地 · 中门X箱 · A小高架桥下通道"},
	{"id": "de_mirage",  "code": "de_mirage",  "name_cn": "荒漠迷城",    "short": "Mirage",  "tag": "中路枢纽控图", "accent": Color("e88454"), "desc": "中路VIP窗 · A跳台二楼 · B公寓货车位", "subtitle": "中路VIP窗 · A跳台二楼 · B公寓货车位"},
	{"id": "de_inferno", "code": "de_inferno", "name_cn": "炼狱小镇",    "short": "Inferno", "tag": "香蕉道巷战",   "accent": Color("e06042"), "desc": "香蕉道石板坡 · B喷泉广场 · A大坑阳台", "subtitle": "香蕉道石板坡 · B喷泉广场 · A大坑阳台"},
	{"id": "de_skyport", "code": "de_skyport", "name_cn": "晴港沙城",    "short": "Skyport", "tag": "原创地中海港", "accent": Color("5ef6ff"), "desc": "风屿原创地中海晴港三线要塞",         "subtitle": "风屿原创地中海晴港三线要塞"},
]


static func meta(map_id: String) -> Dictionary:
	for m in MAPS:
		if String(m.id) == map_id:
			return m
	return MAPS[0]


static func map_info(map_id: String) -> Dictionary:
	return meta(map_id)


static func next_map_id(cur_id: String, step := 1) -> String:
	for i in MAPS.size():
		if String(MAPS[i].id) == cur_id:
			return String(MAPS[(i + step + MAPS.size()) % MAPS.size()].id)
	return String(MAPS[0].id)


static func build_map(parent: Node3D, map_id := "de_skyport") -> Dictionary:
	return build_classic_map(parent, map_id)


static func build_classic_map(parent: Node3D, map_id: String) -> Dictionary:
	match map_id:
		"de_dust2":   return CSMapDust2.build(parent)
		"de_mirage":  return CSMapMirage.build(parent)
		"de_inferno": return CSMapInferno.build(parent)
		_:            return CSMapBuilder.build_skyport(parent)
