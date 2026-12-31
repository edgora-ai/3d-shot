extends RefCounted
## Layer 3 Skywake Story World Lived-In Vignettes Builder (Cafes, Piers, Terminals & Mirror City Plaza).
## Extracted from story.gd to enforce the <= 1,200 LOC module ceiling with zero API change.


static func build_lived_in_vignettes(s) -> void:
	var world = s.world
	var art = s.art
	var rng: RandomNumberGenerator = s.rng
	if world.map_id != world.MapId.PACIFIC:
		var t1_alt: Vector2 = Vector2(-23.4, 566.6)
		s._place_terminal(
			0, "风铃湾黑匣子终端" if world.map_id == 0 else ("赤沙观测站黑匣子" if world.map_id == 1 else "霜镜前哨黑匣子"), 1, t1_alt, -2.45,
			[
				{"speaker": "领航员 · 沈岚", "role": "前哨塔台", "accent": "6ef4e8", "text": "信号接通了！黑匣子记录了来自轨道环的强制静默指令，请依次重连六座风塔。"},
				{"speaker": "机械师 · 阿哲", "role": "赤隼车队", "accent": "ffbe62", "text": "你的「赤隼 GT」已经加满涡轮液停在路边，随时可以启程驰骋全境！"},
			]
		)
		s._place_terminal(1, "西岸加密暗盒", 2, Vector2(-824.0, 324.0), 0.85, [{"speaker": "匿名频道 · ZERO", "role": "轨道环核心", "accent": "ff8a6b", "text": "「苍穹协议」并非封锁，而是平衡。重启全部六座风塔以稳定地壳共振。"}])
		s._place_terminal(2, "东境声纳终端", 3, Vector2(440.0, -140.0), -0.3, [{"speaker": "领航员 · 沈岚", "role": "前哨塔台", "accent": "6ef4e8", "text": "东境传感器与轨道环数据吻合——深层谐振正在汇向最高峰圣殿。"}])
		s._place_terminal(3, "高岭气象黑匣子", 4, Vector2(-978.0, -782.0), 2.35, [{"speaker": "研究员 · 林溪", "role": "气象观测点", "accent": "a6f082", "text": "高空气流正在向圣殿汇聚，全境气象都在呼应你的脚步。"}])
		return
	var cafe_xz: Vector2 = Vector2(-18.0, 564.0)
	var cafe_yaw := -2.85
	var deck_xz: Vector2 = cafe_xz + Vector2(0.8, 4.6)
	var cafe_max: float = float(world.height(cafe_xz))
	var cafe_min: float = cafe_max
	for cx_o: float in [-3.8, 3.8]:
		for cz_o: float in [-3.0, 3.0]:
			var rp_c := cafe_xz + Vector2(cx_o, cz_o).rotated(-cafe_yaw)
			var hc: float = float(world.height(rp_c))
			cafe_max = maxf(cafe_max, hc)
			cafe_min = minf(cafe_min, hc)
	var deck_max: float = float(world.height(deck_xz))
	var deck_min: float = deck_max
	for dx_o: float in [-3.0, 3.0]:
		for dz_o: float in [-2.2, 2.2]:
			var dh_c: float = float(world.height(deck_xz + Vector2(dx_o, dz_o)))
			deck_max = maxf(deck_max, dh_c)
			deck_min = minf(deck_min, dh_c)
	var cafe_h: float = maxf(cafe_max, deck_max) + 0.06
	var deck_y: float = cafe_h
	var cafe_pos := Vector3(cafe_xz.x, cafe_h, cafe_xz.y)
	var cafe_plinth_h := maxf(2.4, (cafe_h - cafe_min) + 2.0)
	art.stamp("box", Vector3(cafe_xz.x, cafe_h - cafe_plinth_h * 0.5 - 0.04, cafe_xz.y), Vector3(7.6, cafe_plinth_h, 5.8), "485664", Vector3(0.0, cafe_yaw, 0.0))
	art.stamp_glb("coastal_cafe", cafe_pos - Vector3.UP * 0.04, Vector3.ONE, Vector3(0.0, cafe_yaw, 0.0), 420.0, false)
	s._add_collider(cafe_xz, Vector2(3.85, 2.85), cafe_yaw, cafe_h - cafe_plinth_h, cafe_plinth_h + 3.72, "风铃湾海边咖啡亭")
	var perg_inst: Node3D = s.PERGOLA_SCENE.instantiate() as Node3D
	perg_inst.name = "CafePergolaPro"
	perg_inst.position = cafe_pos + Vector3.UP * 0.14
	perg_inst.rotation.y = cafe_yaw + PI
	for mn in perg_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.visibility_range_end = 260.0
	s.add_child(perg_inst)
	for p_post: Vector2 in [Vector2(-3.4, 3.4), Vector2(3.4, 3.4), Vector2(-3.4, 5.8), Vector2(3.4, 5.8)]:
		var post_w := cafe_xz + Vector2(p_post.x * cos(cafe_yaw + PI) + p_post.y * sin(cafe_yaw + PI), -p_post.x * sin(cafe_yaw + PI) + p_post.y * cos(cafe_yaw + PI))
		var post_gy: float = float(world.height(post_w))
		var drop_h := maxf(0.45, (cafe_h + 0.14 - post_gy) + 0.65)
		art.stamp("box", Vector3(post_w.x, cafe_h + 0.14 - drop_h * 0.5, post_w.y), Vector3(0.42, drop_h, 0.42), "3f4c5a", Vector3(0.0, cafe_yaw + PI, 0.0))
		s._add_collider(post_w, Vector2(0.26, 0.26), cafe_yaw + PI, post_gy - 0.3, drop_h + 3.4, "咖啡遮阳棚立柱")
	var deck_plinth_h := maxf(1.8, (deck_y - deck_min) + 1.6)
	art.stamp("box", Vector3(deck_xz.x, deck_y - deck_plinth_h * 0.5 - 0.02, deck_xz.y), Vector3(6.2, deck_plinth_h, 4.6), "485664", Vector3(0.0, cafe_yaw, 0.0))
	s._register_deck(deck_xz, Vector2(3.05, 2.25), cafe_yaw, deck_y + 0.14)
	s._add_collider(deck_xz, Vector2(3.05, 2.25), cafe_yaw, deck_y - deck_plinth_h, deck_plinth_h - 0.35, "海景木露台基座")
	var deck_inst: Node3D = s.OVERLOOK_DECK_SCENE.instantiate() as Node3D
	deck_inst.name = "OverlookDeckPro"
	deck_inst.position = Vector3(deck_xz.x, deck_y, deck_xz.y)
	deck_inst.rotation.y = cafe_yaw
	for mn in deck_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.visibility_range_end = 260.0
	s.add_child(deck_inst)
	s._add_warm_light(cafe_pos + Vector3(0.0, 2.8, 0.0), Color("ffcf7a"), 1.8, 16.0)
	s.cafes.append({"name": "风铃湾海边咖啡亭", "pos": cafe_pos + Vector3(0.0, 0.0, 1.5)})

	var vk1: Vector2 = cafe_xz + Vector2(6.0, 5.0)
	var cafe_avoid: Array = [cafe_xz, deck_xz, cafe_xz + Vector2(-5.4, 2.6), vk1, cafe_xz + Vector2(4.2, 2.3), cafe_xz + Vector2(-2.3, 4.2)]
	for p_off: Vector2 in [Vector2(6.4, -1.8), Vector2(-6.2, -3.2)]:
		var tp: Vector2 = cafe_xz + p_off
		cafe_avoid.append(tp)
		if world.road_distance(tp) >= 10.0 and world.height(tp) > world.SEA + 2.0:
			var tp_max: float = float(world.height(tp))
			var tp_min: float = tp_max
			for ox_p: float in [-1.5, 1.5]:
				for oz_p: float in [-1.5, 1.5]:
					var th_p: float = float(world.height(tp + Vector2(ox_p, oz_p)))
					tp_max = maxf(tp_max, th_p)
					tp_min = minf(tp_min, th_p)
			var tp_h: float = tp_max + 0.06
			var tp_yaw := rng.randf() * TAU
			var pat_h := maxf(1.8, (tp_max - tp_min) + 1.4)
			art.stamp("tube", Vector3(tp.x, tp_h - pat_h * 0.5 - 0.12, tp.y), Vector3(3.15, pat_h, 3.15), "6c7a88")
			art.stamp_glb("cafe_patio", Vector3(tp.x, tp_h, tp.y), Vector3.ONE, Vector3(0.0, tp_yaw, 0.0), 280.0, false)
			s._add_collider(tp, Vector2(1.62, 1.62), tp_yaw, tp_h - pat_h, pat_h + 3.05, "露天咖啡桌")
	if world.road_distance(vk1) >= 8.5:
		var vk1_h: float = maxf(world.height(vk1) + 0.14, maxf(world.height(vk1 + Vector2(0.7, 0.5)), world.height(vk1 - Vector2(0.7, 0.5))) + 0.06)
		art.stamp("box", Vector3(vk1.x, vk1_h - 0.55, vk1.y), Vector3(1.65, 1.10, 1.25), "485664", Vector3(0.0, cafe_yaw + 0.35, 0.0))
		art.stamp_glb("vending_kiosk", Vector3(vk1.x, vk1_h, vk1.y), Vector3.ONE, Vector3(0.0, cafe_yaw + 0.35, 0.0), 420.0, false)
		s._register_vending(vk1, vk1_h, cafe_yaw + 0.35, "风铃湾能量贩卖机")
	s._landscape_hub(cafe_xz, 6.2, 14.5, 16, false, cafe_avoid)

	var suhe_xz: Vector2 = cafe_xz + Vector2(0.8, 4.4)
	s._spawn_story_npc(
		"咖啡师 · 苏禾", "风铃咖啡亭", "ffcf7a",
		suhe_xz, cafe_yaw, 0, Color.WHITE,
		[
			"欢迎来到风铃湾咖啡亭！刚手冲好的海盐拿铁，上路前先喝一口提神吧。",
			"昨晚停电后，海面上的轨道环突然发出一阵低鸣，连咖啡机里的豆子都在跟着震动。",
			"露台边上那台加密终端是林溪早上留下的，她说只有行者权限能接通塔台频道。"
		],
		deck_y + 0.14
	)
	s.story_npcs[s.story_npcs.size() - 1]["barista_buff"] = true

	var t1_xz: Vector2 = cafe_xz + Vector2(-5.4, 2.6)
	s._place_terminal(
		0, "风铃湾黑匣子终端", 1, t1_xz, cafe_yaw + 0.4,
		[
			{"speaker": "领航员 · 沈岚", "role": "镜海塔台", "accent": "6ef4e8", "text": "信号接通了！干得漂亮，行者。黑匣子记录了昨晚 02:14 来自轨道环的强制静默指令。"},
			{"speaker": "研究员 · 林溪", "role": "风铃湾观测点", "accent": "a6f082", "text": "六座风塔的声学谐振被分批切断了……第一段异常回波正指向西岸的丹枫渡旧港。"},
			{"speaker": "机械师 · 阿哲", "role": "环海补给站", "accent": "ffbe62", "text": "你的「赤隼 GT」已经加满涡轮液停在坡顶啦！开上环海公路按 X 还能切电台，我在前面 24H 补给站等你！"},
		]
	)

	var pit: Dictionary = s._snap_road_side(280.0, 1.0, 14.5, 16)
	if pit.ok:
		var pit_max: float = float(pit.pos.y)
		var pit_min: float = pit_max
		var pca := cos(float(pit.yaw))
		var psa := sin(float(pit.yaw))
		for px_o: float in [-5.8, 5.8]:
			for pz_o: float in [-3.8, 3.8]:
				var rp_pit: Vector2 = (pit.p as Vector2) + Vector2(px_o * pca + pz_o * psa, -px_o * psa + pz_o * pca)
				var ph_c: float = float(world.height(rp_pit))
				pit_max = maxf(pit_max, ph_c)
				pit_min = minf(pit_min, ph_c)
		var pit_elev: float = pit_max + 0.12
		var pit_pad := Vector3(pit.pos.x, pit_elev, pit.pos.z)
		var pit_plinth_h := maxf(2.4, (pit_max - pit_min) + 2.2)
		art.stamp("box", Vector3(pit.pos.x, pit_elev - pit_plinth_h * 0.5 - 0.06, pit.pos.z), Vector3(11.9, pit_plinth_h, 7.9), "485664", Vector3(0.0, pit.yaw, 0.0))
		art.stamp_glb("roadside_diner", pit_pad - Vector3.UP * 0.06, Vector3.ONE, Vector3(0.0, pit.yaw, 0.0), 480.0, false)
		s._add_collider(pit.p, Vector2(5.85, 3.85), pit.yaw, pit_pad.y - pit_plinth_h, pit_plinth_h + 4.50, "环海 24H 补给站")
		s._add_warm_light(pit_pad + Vector3.UP * 3.8, Color("66f4ee"), 2.0, 22.0)
		var vk2: Vector2 = pit.p + pit.fwd * 6.8
		if world.road_distance(vk2) >= 10.0:
			var vk2_h: float = float(world.height(vk2)) + 0.24
			art.stamp_glb("vending_kiosk", Vector3(vk2.x, vk2_h, vk2.y), Vector3.ONE, Vector3(0.0, pit.yaw, 0.0), 460.0, false)
			s._register_vending(vk2, vk2_h, pit.yaw, "环海补给贩卖机")
		s._landscape_hub(pit.p, 8.2, 15.5, 14, false, [pit.p, vk2])
		s.cafes.append({"name": "环海 24H 补给站", "pos": pit_pad, "front": -pit.right})
		s._spawn_story_npc(
			"机械师 · 阿哲", "赤隼车库", "ffbe62",
			pit.p - pit.fwd * 4.2 - pit.right * 5.2, pit.yaw, 1, Color.WHITE,
			[
				"哟，赤隼开起来顺手吧？双涡轮和海面滑翔翼我都给你调到巅峰状态了！",
				"沿着这条 9 公里环海公路一路向北就能直穿镜海跨海大桥，开车时按 X 可以调频听镜海夜航电台。",
				"最近路上的通勤车都在议论轨道环的蓝光，要是飙到 120 码记得别吓着人家！"
			]
		)

	var wb_shore: Dictionary = s._find_shoreline(Vector2(-20.0, 460.0), Vector2(0.0, -1.0), 160)
	if wb_shore.ok:
		var pier_p := Vector3(wb_shore.p.x, world.SEA + 1.32, wb_shore.p.y)
		art.stamp_glb("harbor_pier", pier_p, Vector3.ONE, Vector3(0.0, wb_shore.yaw, 0.0), 1150.0, false)
		s._register_pier(wb_shore.p, wb_shore.dir, wb_shore.yaw, world.SEA + 1.38)
		s._add_warm_light(pier_p + Vector3(wb_shore.dir.x * 12.0, 1.8, wb_shore.dir.y * 12.0), Color("ffd27d"), 1.6, 18.0)
		var side_v := Vector2(-wb_shore.dir.y, wb_shore.dir.x)
		s._spawn_boat(s.YACHT_SCENE, wb_shore.p + wb_shore.dir * 20.5 + side_v * 7.6, wb_shore.yaw + 0.10, 1.0, true)
		s._spawn_boat(s.SKIFF_SCENE, wb_shore.p + wb_shore.dir * 11.5 - side_v * 5.2, wb_shore.yaw - 0.15, 1.0, false)
		s._landscape_hub(wb_shore.p - wb_shore.dir * 4.0, 4.5, 16.0, 12, true)

	var mh_shore: Dictionary = s._find_shoreline(Vector2(500.0, -160.0), Vector2(-0.85, 0.50), 210)
	if mh_shore.ok:
		var mh_pier := Vector3(mh_shore.p.x, world.SEA + 1.32, mh_shore.p.y)
		art.stamp_glb("harbor_pier", mh_pier, Vector3.ONE, Vector3(0.0, mh_shore.yaw, 0.0), 1250.0, false)
		s._register_pier(mh_shore.p, mh_shore.dir, mh_shore.yaw, world.SEA + 1.38)
		s._add_warm_light(mh_pier + Vector3(mh_shore.dir.x * 14.0, 2.0, mh_shore.dir.y * 14.0), Color("70f4ee"), 1.8, 22.0)
		var side_m := Vector2(-mh_shore.dir.y, mh_shore.dir.x)
		s._spawn_boat(s.YACHT_SCENE, mh_shore.p + mh_shore.dir * 21.0 + side_m * 7.6, mh_shore.yaw, 1.08, true)
		s._spawn_boat(s.YACHT_SCENE, mh_shore.p + mh_shore.dir * 23.0 - side_m * 10.2, mh_shore.yaw + 0.25, 0.94, true)
		s._spawn_boat(s.SKIFF_SCENE, mh_shore.p + mh_shore.dir * 11.5 - side_m * 5.2, mh_shore.yaw + 0.1, 1.0, false)

		var mh_cafe_xz: Vector2 = mh_shore.p - mh_shore.dir * 12.0 + side_m * 6.0
		if world.height(mh_cafe_xz) > world.SEA + 1.0 and world.road_distance(mh_cafe_xz) >= 10.0:
			var mc_max: float = float(world.height(mh_cafe_xz))
			var mc_min: float = mc_max
			var mca := cos(float(mh_shore.yaw))
			var msa := sin(float(mh_shore.yaw))
			for mcx: float in [-3.8, 3.8]:
				for mcz: float in [-2.9, 2.9]:
					var rp_mc := mh_cafe_xz + Vector2(mcx * mca + mcz * msa, -mcx * msa + mcz * mca)
					var mhc_s: float = float(world.height(rp_mc))
					mc_max = maxf(mc_max, mhc_s)
					mc_min = minf(mc_min, mhc_s)
			var mch: float = mc_max + 0.08
			var mc_plinth_h := maxf(2.4, (mc_max - mc_min) + 2.2)
			art.stamp("box", Vector3(mh_cafe_xz.x, mch - mc_plinth_h * 0.5 - 0.04, mh_cafe_xz.y), Vector3(7.8, mc_plinth_h, 5.9), "485664", Vector3(0.0, mh_shore.yaw, 0.0))
			art.stamp_glb("coastal_cafe", Vector3(mh_cafe_xz.x, mch - 0.04, mh_cafe_xz.y), Vector3.ONE, Vector3(0.0, mh_shore.yaw, 0.0), 420.0, false)
			s._add_collider(mh_cafe_xz, Vector2(3.85, 2.85), mh_shore.yaw, mch - mc_plinth_h, mc_plinth_h + 4.4, "镜海游艇码头咖啡吧")
			var mh_avoid: Array = [mh_cafe_xz, mh_cafe_xz + Vector2(5.5, 2.0), mh_cafe_xz + Vector2(-5.5, 2.0), mh_cafe_xz + side_m * 6.5]
			s._landscape_hub(mh_cafe_xz, 6.8, 18.5, 16, true, mh_avoid)
			s.cafes.append({"name": "镜海游艇码头咖啡吧", "pos": Vector3(mh_cafe_xz.x, mch, mh_cafe_xz.y)})
			for off_m: Vector2 in [Vector2(5.5, 2.0), Vector2(-5.5, 2.0)]:
				var pp: Vector2 = mh_cafe_xz + off_m
				if world.height(pp) > world.SEA + 1.0:
					var pm_max: float = float(world.height(pp))
					var pm_min: float = pm_max
					for ox_m: float in [-1.5, 1.5]:
						for oz_m: float in [-1.5, 1.5]:
							var mh_p: float = float(world.height(pp + Vector2(ox_m, oz_m)))
							pm_max = maxf(pm_max, mh_p)
							pm_min = minf(pm_min, mh_p)
					var pp_h: float = pm_max + 0.06
					var pp_yaw := rng.randf() * TAU
					var pat_m_h := maxf(1.8, (pm_max - pm_min) + 1.4)
					art.stamp("tube", Vector3(pp.x, pp_h - pat_m_h * 0.5 - 0.12, pp.y), Vector3(3.15, pat_m_h, 3.15), "6c7a88")
					art.stamp_glb("cafe_patio", Vector3(pp.x, pp_h, pp.y), Vector3.ONE, Vector3(0.0, pp_yaw, 0.0), 480.0, false)
					s._add_collider(pp, Vector2(1.48, 1.48), pp_yaw, pp_h - pat_m_h, pat_m_h + 2.4, "码头露台座")
			s._spawn_story_npc(
				"游艇船长 · 陈澜", "镜海游艇港", "7ee8ff",
				mh_cafe_xz - mh_shore.dir * 2.5 - side_m * 3.8, mh_shore.yaw, 2, Color.WHITE,
				[
					"镜海港的潮汐比往年静得反常——我的「白鲸号」声纳昨晚测到海底有一股极深的低频脉动。",
					"海面上那些发光的荧光鳐鱼和鲸灵都往圣殿方向聚集，它们比人类更早听见了风塔的呼唤。",
					"沿着镜海大道往北就是垂星高地，等你点亮所有风塔，我免费带你出海兜风！"
				]
			)
			s._place_terminal(
				2, "镜海港声纳终端", 3, mh_cafe_xz + side_m * 6.5, mh_shore.yaw - 0.3,
				[
					{"speaker": "领航员 · 沈岚", "role": "镜海塔台", "accent": "6ef4e8", "text": "镜海港声纳和轨道环数据对上了！匿名频道 ZERO 没撒谎——深海海沟正在积蓄地壳共振。"},
					{"speaker": "匿名频道 · ZERO", "role": "轨道环核心", "accent": "ff8a6b", "text": "「苍穹协议」并非封锁，而是平衡。重启全部六座风塔，才能将海沟的过载潮汐安全泄向平流层。"},
					{"speaker": "游艇船长 · 陈澜", "role": "镜海游艇港", "accent": "7ee8ff", "text": "怪不得昨晚海面浮起那么多水母光带……行者，去唤醒雪山与圣殿的风塔吧，全岛都在等你！"},
				]
			)

	var mp_shore: Dictionary = s._find_shoreline(Vector2(-30.0, 440.0), Vector2(-0.50, -0.86), 160)
	if mp_shore.ok:
		var mp_pier := Vector3(mp_shore.p.x, world.SEA + 1.32, mp_shore.p.y)
		art.stamp_glb("harbor_pier", mp_pier, Vector3.ONE, Vector3(0.0, mp_shore.yaw, 0.0), 1050.0, false)
		s._register_pier(mp_shore.p, mp_shore.dir, mp_shore.yaw, world.SEA + 1.38)
		var side_mp := Vector2(-mp_shore.dir.y, mp_shore.dir.x)
		s._spawn_boat(s.SKIFF_SCENE, mp_shore.p + mp_shore.dir * 10.5 + side_mp * 4.5, mp_shore.yaw + 0.3, 1.0, false)
		s._spawn_boat(s.SKIFF_SCENE, mp_shore.p + mp_shore.dir * 14.5 - side_mp * 5.2, mp_shore.yaw - 0.4, 0.92, false)

	var t2_xz := Vector2(-824.0, 324.0)
	s._landscape_hub(t2_xz, 3.6, 10.5, 10, false)
	s._place_terminal(
		1, "丹枫渡加密暗盒", 2, t2_xz, 0.85,
		[
			{"speaker": "匿名频道 · ZERO", "role": "未知加密源", "accent": "ff8a6b", "text": "……终于有人绕过守卫抵达丹枫渡了。听好，风屿的轨道环并不是为了攻击你们而启动。"},
			{"speaker": "领航员 · 沈岚", "role": "镜海塔台", "accent": "6ef4e8", "text": "等等，是谁切进了我的加密频道？！信号源就在头顶三千米高空的巨型轨道环里！"},
			{"speaker": "匿名频道 · ZERO", "role": "轨道环残响", "accent": "ff8a6b", "text": "去镜海游艇港核对海底声纳日志吧，行者。真相藏在潮汐之下。"},
		]
	)
	s._spawn_story_npc(
		"电台主播 · 陆明", "FM 104.2 采风", "ff9676",
		t2_xz + Vector2(4.2, 2.8), -1.1, 3, Color.WHITE,
		[
			"我正在给「FM 104.2 镜海夜航」录秋风穿过枫林的采样，结果录进了一段神秘的轨道摩斯电码！",
			"开车时按 X 切到 104.2，能听见我混音的环海合成器夜航精选。",
			"听说你正在解开六座风塔的秘密？等风平浪静那天，我请你来直播间做一期专访！"
		]
	)

	var t4_xz := Vector2(-978.0, -782.0)
	s._landscape_hub(t4_xz, 3.6, 10.5, 10, false)
	s._place_terminal(
		3, "霜冠气象站黑匣子", 4, t4_xz, 2.35,
		[
			{"speaker": "研究员 · 林溪", "role": "风铃湾观测点", "accent": "a6f082", "text": "霜冠岭的气象数据同步完成了！高空气流正在向垂星圣殿汇聚，全岛的天气都在呼应你的脚步。"},
			{"speaker": "机械师 · 阿哲", "role": "赤隼车库", "accent": "ffbe62", "text": "最后一段路坡度很陡，可以开飞翼直冲，也可以用滑翔翼乘瀑布上升气流翻过去——祝你一路顺风！"},
		]
	)

	var c_heart: Vector2 = world.CITY
	var c_h: float = world.height(c_heart)
	const PLAZA_DECK_Y := 0.19
	if c_h > world.SEA + 1.0:
		var fnt_xz := c_heart + Vector2(-30.0, -30.0)
		var fnt_h: float = float(world.height(fnt_xz)) + PLAZA_DECK_Y
		s._add_collider(fnt_xz, Vector2(5.25, 5.25), 0.0, fnt_h - 0.15, 5.5, "镜海喷泉")
		s._add_warm_light(Vector3(fnt_xz.x, fnt_h + 4.2, fnt_xz.y), Color("62f6ff"), 2.1, 26.0)
		var mc_cafe := c_heart + Vector2(-30.0, 30.0)
		var mc_ch: float = float(world.height(mc_cafe)) + PLAZA_DECK_Y
		art.stamp_glb("coastal_cafe", Vector3(mc_cafe.x, mc_ch, mc_cafe.y), Vector3.ONE, Vector3(0.0, -2.35, 0.0), 420.0, false)
		s._add_collider(mc_cafe, Vector2(3.85, 2.85), -2.35, mc_ch - 0.1, 3.76, "镜海霓虹咖啡馆")
		s._add_warm_light(Vector3(mc_cafe.x, mc_ch + 3.2, mc_cafe.y), Color("ffd07a"), 1.9, 18.0)
		s.cafes.append({"name": "镜海霓虹咖啡馆", "pos": Vector3(mc_cafe.x, mc_ch, mc_cafe.y)})
		for mp_off: Vector2 in [Vector2(6.4, -4.8), Vector2(-4.8, -6.4)]:
			var mpp := mc_cafe + mp_off
			var mpph: float = float(world.height(mpp)) + PLAZA_DECK_Y + 0.02
			art.stamp_glb("cafe_patio", Vector3(mpp.x, mpph, mpp.y), Vector3.ONE, Vector3(0.0, 0.6, 0.0), 520.0, false)
			s._add_collider(mpp, Vector2(1.62, 1.62), 0.6, mpph - 0.1, 3.05, "镜海露天座")
		var mvk1 := mc_cafe + Vector2(6.5, 4.8)
		var mvk1_h: float = float(world.height(mvk1)) + PLAZA_DECK_Y
		art.stamp_glb("vending_kiosk", Vector3(mvk1.x, mvk1_h, mvk1.y), Vector3.ONE, Vector3(0.0, -2.35, 0.0), 480.0, false)
		s._register_vending(mvk1, mvk1_h, -2.35, "镜海广场能量贩卖机")
		var mc_diner := c_heart + Vector2(30.0, 30.0)
		var mc_dh: float = float(world.height(mc_diner)) + PLAZA_DECK_Y
		art.stamp_glb("roadside_diner", Vector3(mc_diner.x, mc_dh, mc_diner.y), Vector3.ONE, Vector3(0.0, 2.35, 0.0), 480.0, false)
		s._add_collider(mc_diner, Vector2(5.85, 3.85), 2.35, mc_dh - 0.1, 4.45, "镜海 24H 霓虹餐吧")
		s._add_warm_light(Vector3(mc_diner.x, mc_dh + 3.8, mc_diner.y), Color("5ef6ee"), 2.1, 22.0)
		s.cafes.append({"name": "镜海 24H 霓虹餐吧", "pos": Vector3(mc_diner.x, mc_dh, mc_diner.y)})
		var mvk2 := mc_diner + Vector2(-7.8, -5.2)
		var mvk2_h: float = float(world.height(mvk2)) + PLAZA_DECK_Y
		art.stamp_glb("vending_kiosk", Vector3(mvk2.x, mvk2_h, mvk2.y), Vector3.ONE, Vector3(0.0, 2.35, 0.0), 480.0, false)
		s._register_vending(mvk2, mvk2_h, 2.35, "镜海餐吧特调贩卖机")
		var bs_p := c_heart + Vector2(30.0, -30.0)
		var bs_h: float = float(world.height(bs_p)) + PLAZA_DECK_Y
		art.stamp_glb("bus_shelter", Vector3(bs_p.x, bs_h, bs_p.y), Vector3.ONE, Vector3(0.0, 0.75, 0.0), 680.0, false)
		s._add_collider(bs_p, Vector2(2.85, 1.25), 0.75, bs_h - 0.1, 3.2, "镜海公交站")
		for side_x: float in [-1.0, 1.0]:
			var bb_p := c_heart + Vector2(side_x * 42.0, -40.0)
			var bb_h: float = float(world.height(bb_p)) + PLAZA_DECK_Y
			var bb_yaw := -0.75 if side_x < 0.0 else 0.75
			art.stamp_glb("neon_billboard", Vector3(bb_p.x, bb_h - 0.06, bb_p.y), Vector3.ONE, Vector3(0.0, bb_yaw, 0.0), 1400.0, false)
			s._add_collider(bb_p, Vector2(5.06, 1.50), bb_yaw, bb_h - 0.1, 10.25, "镜海霓虹广告牌")
		s._spawn_story_npc(
			"街头车神 · 夜影", "镜海霓虹巡回赛", "ffbe58",
			c_heart + Vector2(-13.5, 13.5), -2.35, 3, Color.WHITE,
			[
				"哟，终于来镜海都会了！敢不敢挑战「镜海霓虹巡回赛」？七道发光霓虹门绕城一圈，开车滑翔都行！",
				"广场周边藏着 6 座天际弹射跳台，踩上去能直接飞上摩天大楼楼顶——楼顶还有 6 个金色宝箱等你拿！"
			],
			c_h + PLAZA_DECK_Y
		)
		s.story_npcs[s.story_npcs.size() - 1]["city_race"] = true
		s._spawn_story_npc(
			"咖啡主理人 · 露西", "镜海商业广场", "6ef8f0",
			mc_cafe + Vector2(4.4, -4.6), -2.35, 0, Color.WHITE,
			[
				"欢迎光临镜海广场！这杯「都市特调海盐拿铁」送你提神，60 秒内跑酷与滑翔都附带疾风加速！",
				"街头驶过的每一辆通勤跑车都能按 E 瞬间征用并同步专属车漆，去逛逛整座镜海都会吧！"
			],
			mc_ch
		)
		s.story_npcs[s.story_npcs.size() - 1]["barista_buff"] = true


static func landscape_hub(s, center_xz: Vector2, inner_r: float, outer_r: float, count := 14, include_shore_rocks := false, avoid_pts: Array = []) -> void:
	var world = s.world
	var art = s.art
	var rng: RandomNumberGenerator = s.rng
	for i in count:
		var ang := float(i) * (TAU / float(count)) + rng.randf_range(-0.22, 0.22)
		var rad := rng.randf_range(inner_r, outer_r)
		var p := center_xz + Vector2(cos(ang), sin(ang)) * rad
		if world.road_distance(p) < 9.8:
			continue
		var blocked := false
		for ap in avoid_pts:
			if p.distance_to(ap as Vector2) < 4.2:
				blocked = true
				break
		if blocked:
			continue
		var h: float = world.height(p)
		if h < world.SEA + 0.35:
			continue
		var yaw := rng.randf() * TAU
		var kind := i % 5
		if world.map_id == 1:
			if kind in [0, 4]:
				art.stamp_glb("boulder", Vector3(p.x, h - 0.38, p.y), Vector3.ONE * rng.randf_range(0.95, 1.75), Vector3(0.0, yaw, 0.0), 480.0, false)
		elif world.map_id == 2:
			if kind in [0, 4]:
				art.stamp_glb("boulder", Vector3(p.x, h - 0.38, p.y), Vector3.ONE * rng.randf_range(0.95, 1.75), Vector3(0.0, yaw, 0.0), 480.0, false)
		elif kind == 0:
			art.stamp_glb("rock_moss", Vector3(p.x, h - 0.34, p.y), Vector3.ONE * rng.randf_range(1.05, 1.85), Vector3(0.0, yaw, 0.0), 520.0, false)
		elif kind == 1:
			art.stamp_glb("fern", Vector3(p.x, h - 0.06, p.y), Vector3.ONE * rng.randf_range(0.55, 0.92), Vector3(0.0, yaw, 0.0), 280.0, false)
		elif kind == 2:
			art.stamp_glb("tropical_plant", Vector3(p.x, h - 0.06, p.y), Vector3.ONE * rng.randf_range(0.38, 0.64), Vector3(0.0, yaw, 0.0), 260.0, false)
		elif kind == 3:
			var ssc := rng.randf_range(1.05, 1.65)
			if i % 2 == 0:
				art.stamp_glb("shrub_a", Vector3(p.x, h - 0.08, p.y), Vector3(ssc * 0.34, ssc * 0.90, ssc * 1.15), Vector3(0.0, yaw, 0.0), 280.0, false)
			else:
				art.stamp_glb("shrub_b", Vector3(p.x, h - 0.08, p.y), Vector3.ONE * ssc, Vector3(0.0, yaw, 0.0), 280.0, false)
		else:
			art.stamp_glb("boulder", Vector3(p.x, h - 0.38, p.y), Vector3.ONE * rng.randf_range(0.90, 1.55), Vector3(0.0, yaw, 0.0), 480.0, false)
	if include_shore_rocks:
		for j in 8:
			var s_ang := rng.randf() * TAU
			var sp := center_xz + Vector2(cos(s_ang), sin(s_ang)) * rng.randf_range(outer_r * 0.75, outer_r * 1.65)
			if world.road_distance(sp) < 10.5:
				continue
			var s_blocked := false
			for ap in avoid_pts:
				if sp.distance_to(ap as Vector2) < 4.5:
					s_blocked = true
					break
			if s_blocked:
				continue
			var sh: float = world.height(sp)
			if sh >= world.SEA - 0.55 and sh <= world.SEA + 2.4:
				art.stamp_glb("rock_moss" if (j % 2 == 0 and world.map_id == 0) else "boulder", Vector3(sp.x, sh - 0.38, sp.y), Vector3.ONE * rng.randf_range(1.6, 2.9), Vector3(0.0, rng.randf() * TAU, 0.0), 750.0, false)
			elif sh > world.SEA + 2.4 and sh < world.SEA + 9.0 and j < 4:
				var shore_tree := "snow_pine" if world.map_id == 2 else "palm"
				var st_sc := rng.randf_range(9.5, 13.5)
				art.stamp_glb(shore_tree, Vector3(sp.x, sh - 0.35, sp.y), Vector3.ONE * st_sc, Vector3(0.0, rng.randf() * TAU, 0.0), 1600.0, false)
				if world.has_method("_register_tree"):
					world._register_tree(Vector3(sp.x, sh, sp.y), sh + clampf(st_sc * 0.55, 5.0, 8.5), 0.46, 3 if world.map_id == 2 else 4)


static func spawn_boat(s, scene: PackedScene, pos_xz: Vector2, yaw: float, scale_v := 1.0, is_yacht := true) -> void:
	var world = s.world
	var rng: RandomNumberGenerator = s.rng
	var fwd_b := Vector2(-sin(yaw), -cos(yaw))
	var half_l := (7.4 if is_yacht else 3.0) * scale_v
	var p_b := pos_xz
	for _push in 8:
		var h_bow: float = world.height(p_b + fwd_b * half_l)
		var h_stn: float = world.height(p_b - fwd_b * half_l)
		var h_mid: float = world.height(p_b)
		if maxf(h_mid, maxf(h_bow, h_stn)) <= world.SEA - 0.85:
			break
		p_b += fwd_b * 2.5
	pos_xz = p_b
	var inst := scene.instantiate() as Node3D
	inst.position = Vector3(pos_xz.x, world.SEA + (0.04 if is_yacht else 0.02), pos_xz.y)
	inst.rotation = Vector3(0.0, yaw, 0.0)
	inst.scale = Vector3.ONE * scale_v
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 480.0 if is_yacht else 340.0
		if m.mesh:
			for surf in m.mesh.get_surface_count():
				var bm := m.mesh.surface_get_material(surf)
				if bm is StandardMaterial3D:
					var bkey := bm.resource_name + ":" + str(bm.albedo_color.to_rgba32())
					if not s._boat_mats.has(bkey):
						var sm := bm.duplicate() as StandardMaterial3D
						sm.vertex_color_use_as_albedo = true
						var sn := sm.resource_name.to_lower()
						if "gelcoat" in sn or "hullnavy" in sn or "glass" in sn or "outboardcowl" in sn:
							sm.clearcoat_enabled = true
							sm.clearcoat = 0.92
							sm.clearcoat_roughness = 0.06
						s._boat_mats[bkey] = sm
					m.set_surface_override_material(surf, s._boat_mats[bkey])
	s.add_child(inst)
	var b_half := (Vector2(2.45, 7.2) if is_yacht else Vector2(1.45, 3.6)) * scale_v
	s._add_collider(pos_xz, b_half, yaw, world.SEA - 1.0, (2.25 if is_yacht else 1.45) * scale_v, "港湾游艇" if is_yacht else "港湾渔船")
	s.boats.append({
		"node": inst,
		"base_y": inst.position.y,
		"yaw": yaw,
		"phase": rng.randf() * TAU,
		"amp": 0.14 if is_yacht else 0.10,
	})
