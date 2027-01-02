class_name DressUpMain
extends Node3D

## Layer 3 Master Controller for 《星梦换装乐园 · Starlight Dress-Up》
## Independent shared-architecture children's 3D dress-up & playground game.
## Reuses Layer 1 core/ (CoreModeStateController, CoreDataSchemas, CoreSocketContract,
## CoreSocketArmIK, CoreGeometryInvariants, CoreGroundingPlacer) and Layer 2 platform/.

const GRAVITY := 24.5
const ToysCls := preload("res://games/dress_up/dress_up_toys.gd")
const SessionCls := preload("res://games/dress_up/dress_up_session.gd")
const RhythmCls := preload("res://games/dress_up/dress_up_rhythm.gd")
const RUN_SPEED := 6.6
const SPRINT_SPEED := 10.2
const JUMP_SPEED := 9.8
const DOUBLE_JUMP_SPEED := 9.4
const TRAMPOLINE_SPEED := 15.8

var headless_test := false
var in_wardrobe := true
var dancing := false
var contracts_verified := false

var catalog := DressUpCatalog.new()
var session := SessionCls.new()
var selection := {}
var mode_ctrl: CoreModeStateController = null

var world: DressUpWorld = null
var avatar: DressUpAvatar = null
var audio: DressUpAudio = null
var toys: ToysCls = null
var rhythm: RhythmCls = null
var ui: DressUpUI = null
var camera: Camera3D = null
var _drop_shadow: MeshInstance3D = null
var _warmup := PlatformWarmupOverlay.new()
var _warmup_canvas: Node2D = null

# Movement & Jump state
var pos_xz := Vector2.ZERO
var alt_y := DressUpWorld.STAGE_TOP_Y
var vel_xz := Vector2.ZERO
var vel_y := 0.0
var grounded := true
var air_jumps_left := 1
var coyote_t := 0.0
var jump_buf_t := 0.0
var hero_yaw := 0.0
var _double_spin_t := 0.0
var _step_acc := 0.0
var _sparkle_acc := 0.0

# Camera state (Character faces -Z natively, so preview_yaw = PI - 0.26 faces +Z toward Wardrobe camera!)
var preview_yaw := PI - 0.26
var wardrobe_zoom := 1.0
var wardrobe_closeup_mode := -1 # -1=auto, 0=full, 1=closeup
var cam_yaw := 0.0
var cam_pitch := 0.24
var _drag_orbit := false
var joy_vec := Vector2.ZERO
var joy_anchor := Vector2(-1.0, -1.0)
var _joy_active := false
var _joy_touch_idx := -1
var _orbit_touch_idx := -1
var _scroll_touch_idx := -1
var _touch_pts := {}
var _pinch_prev_dist := -1.0
var touch_ui_active := false
var _emu_touch_until_ms := 0
var _last_haptic_ms := 0
var _tap_target_xz := Vector2.ZERO
var _has_tap_target := false
var _tap_stall_t := 0.0
var _tap_prev_dist := 999.0
var _press_pos := Vector2.ZERO
var _pending_touch_hit: Dictionary = {}
var _scroll_touch_moved := false
var bubble_text := ""
var bubble_timer := 0.0
var polaroid_tex: ImageTexture = null
var polaroid_timer := 0.0
var showtime_t := 0.0
var showtime_rating := {}
var _arch_burst_done := {}
var _keys := {}
var _clock := 0.0
var _rng := RandomNumberGenerator.new()


static func create_platform_mode(cbs: Dictionary = {}) -> PlatformGameMode:
	var mode := PlatformGameMode.new("starlight_dressup", "星梦换装乐园", "dress_up", false)
	mode.bind_callbacks(cbs)
	return mode


func _ready() -> void:
	_rng.randomize()
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or "--headless-test" in args:
		headless_test = true
	if OS.has_feature("mobile"):
		touch_ui_active = true

	contracts_verified = catalog.load_and_validate()
	session.persist_enabled = not headless_test
	session.load_slots()
	selection = catalog.default_selection()
	_init_state_controller()

	world = DressUpWorld.new(); world.name = "DressUpWorld"; add_child(world)
	world.build()
	avatar = DressUpAvatar.new(); avatar.name = "DressUpAvatar"; add_child(avatar)
	avatar.apply_selection(catalog, selection)
	avatar.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y, 0.0)
	avatar.rotation.y = preview_yaw
	audio = DressUpAudio.new(); audio.name = "DressUpAudio"; add_child(audio)
	toys = ToysCls.new(); toys.name = "DressUpToys"; add_child(toys)
	toys.build(world, audio)
	rhythm = RhythmCls.new()
	_sync_toy_palette()

	camera = Camera3D.new()
	camera.name = "DressUpCamera"
	camera.fov = 40.0
	camera.near = 0.12
	camera.far = 280.0
	camera.current = true
	add_child(camera)

	# Soft feathered contact drop-shadow oval so grounded shoes & jump height read softly in 3D
	_drop_shadow = MeshInstance3D.new()
	_drop_shadow.name = "HeroDropShadow"
	var sh_plane := PlaneMesh.new()
	sh_plane.size = Vector2(1.06, 1.06)
	_drop_shadow.mesh = sh_plane
	_drop_shadow.material_override = DressUpWorld.build_soft_shadow_material()
	_drop_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drop_shadow)

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = DressUpUI.new()
	ui.name = "DressUpUI"
	ui.game = self
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)

	_warmup_canvas = Node2D.new()
	_warmup_canvas.draw.connect(_draw_warmup)
	layer.add_child(_warmup_canvas)
	if not headless_test:
		_warmup.trigger("正在点亮星梦换装乐园...", 0.45)

	_snap_wardrobe_camera(0.0)


func _exit_tree() -> void:
	DressUpAvatar.clear_caches(); DressUpWorld.clear_caches()


func _draw_warmup() -> void:
	if not _warmup.is_active() or ui == null: return
	var vs := get_viewport().get_visible_rect().size
	var r := Rect2(vs.x * 0.5 - minf(420.0, vs.x - 40.0) * 0.5, 24.0, minf(420.0, vs.x - 40.0), 46.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(DressUpUI.COL_CREAM, 0.96); box.border_color = DressUpUI.COL_PINK
	box.set_border_width_all(2); box.set_corner_radius_all(23)
	_warmup_canvas.draw_style_box(box, r)
	var fnt := ThemeDB.fallback_font
	var msg := "✨ 正在为小可爱铺好星梦花路..."
	_warmup_canvas.draw_string(fnt, Vector2(r.get_center().x - fnt.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5, r.position.y + 29.0), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DressUpUI.COL_PINK_DEEP)


func _init_state_controller() -> void:
	mode_ctrl = session.build_state_controller(self)
	contracts_verified = contracts_verified and mode_ctrl.is_valid()


func _reset_input_state() -> void:
	joy_vec = Vector2.ZERO; joy_anchor = Vector2(-1.0, -1.0); _joy_active = false
	_joy_touch_idx = -1; _orbit_touch_idx = -1; _scroll_touch_idx = -1; _touch_pts.clear()
	_pinch_prev_dist = -1.0; _has_tap_target = false; _pending_touch_hit = {}; _scroll_touch_moved = false


func enter_wardrobe() -> void:
	if in_wardrobe: return
	set_dancing(false); in_wardrobe = true
	if mode_ctrl != null: mode_ctrl.dispatch("enter_wardrobe")
	pos_xz = Vector2.ZERO; alt_y = DressUpWorld.STAGE_TOP_Y; vel_xz = Vector2.ZERO; vel_y = 0.0; grounded = true
	preview_yaw = PI - 0.26; _reset_input_state(); wardrobe_closeup_mode = -1
	if avatar != null: avatar.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y, 0.0); avatar.rotation.y = preview_yaw
	_snap_wardrobe_camera(0.0); bubble_timer = 0.0
	if ui != null: ui.clear_toast()
	if audio != null: audio.play("du_chime")
	ui.queue_redraw()


func exit_wardrobe_to_play() -> void:
	if not in_wardrobe: return
	set_dancing(false); in_wardrobe = false
	if mode_ctrl != null: mode_ctrl.dispatch("exit_wardrobe")
	pos_xz = Vector2.ZERO; alt_y = DressUpWorld.STAGE_TOP_Y; vel_xz = Vector2.ZERO; vel_y = 0.0; grounded = true; air_jumps_left = 1
	hero_yaw = 0.0; cam_yaw = 0.0; cam_pitch = 0.22; _reset_input_state(); _arch_burst_done.clear()
	if ui != null: ui.panel_scroll_y = 0.0
	if audio != null: audio.play("du_fanfare")
	ui.show_toast("好漂亮！拖左拇指摇杆或点草地跑起来！" if touch_ui_active else "好漂亮！拖左下角圆盘跑起来，或点草地走过去吧！", DressUpUI.COL_PINK, 2.8)
	show_speech_bubble("✨ 出发去游乐园咯！", 2.2)
	ui.queue_redraw()


func _haptic(dur_ms := 10) -> void:
	if headless_test or not OS.has_feature("mobile"):
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_haptic_ms < 38:
		return
	_last_haptic_ms = now_ms
	Input.vibrate_handheld(dur_ms)


func show_speech_bubble(msg: String, dur := 2.4) -> void:
	bubble_text = msg
	bubble_timer = dur


func _sync_toy_palette() -> void:
	if toys == null or catalog == null or catalog.palettes.is_empty():
		return
	var pi := clampi(int(selection.get("palette_idx", 0)), 0, catalog.palettes.size() - 1)
	toys.sync_pet_palette(catalog.palettes[pi])


func _try_pet_avatar(screen_pos: Vector2) -> bool:
	if camera == null or avatar == null or camera.is_position_behind(avatar.position + Vector3.UP * 1.0):
		return false
	var head_sp := camera.unproject_position(avatar.position + Vector3.UP * 1.25)
	var body_sp := camera.unproject_position(avatar.position + Vector3.UP * 0.72)
	var hit_r := 92.0 if in_wardrobe else 68.0
	var pet_hit := false
	if toys != null and is_instance_valid(toys.pet_root) and not camera.is_position_behind(toys.pet_root.position + Vector3.UP * 0.3):
		pet_hit = screen_pos.distance_to(camera.unproject_position(toys.pet_root.position + Vector3.UP * 0.32)) <= 64.0
	if screen_pos.distance_to(head_sp) > hit_r and screen_pos.distance_to(body_sp) > hit_r and not pet_hit:
		return false
	if pet_hit and world != null and toys != null:
		toys.pet_taps += 1
		toys.trigger_pet_celebrate()
		world.spawn_sparkles(toys.pet_root.position + Vector3.UP * 0.45, "ff9ac6", 12, 0.45)
		if audio != null: audio.play("du_giggle")
		_haptic(10)
		show_speech_bubble("🐾 小可爱转圈讨抱抱！💗", 2.0)
		if ui != null: ui.queue_redraw()
		return true
	avatar.trigger_giggle_pose()
	if world != null:
		world.spawn_sparkles(avatar.position + Vector3.UP * 1.15, "ff7eb8", 14, 0.65)
		world.spawn_sparkles(avatar.position + Vector3.UP * 1.35, "ffd86b", 10, 0.55)
		world.trigger_deer_reaction()
	if toys != null:
		toys.pet_taps += 1
		toys.trigger_pet_celebrate()
	if audio != null:
		audio.play("du_giggle")
	_haptic(10)
	var lines := ["嘻嘻，好开心呀！💗", "要不要换件漂亮裙子呀？✨", "最喜欢和你一起玩啦！🌸", "看我的闪耀魔法！🌟"]
	show_speech_bubble(lines[_rng.randi_range(0, lines.size() - 1)], 2.2)
	if ui != null:
		ui.queue_redraw()
	return true


func open_mystery_box() -> void:
	selection = catalog.randomize_selection(_rng, false, int(selection.get("char_idx", 0)))
	if int(selection.get("hair_acc_idx", 0)) == 0:
		selection["hair_acc_idx"] = _rng.randi_range(1, maxi(1, catalog.hair_accessories.size() - 1))
	if int(selection.get("wing_idx", 0)) == 0:
		selection["wing_idx"] = _rng.randi_range(1, maxi(1, catalog.back_wings.size() - 1))
	for k in ["outfit_idx", "palette_idx", "hair_acc_idx"]:
		if not catalog.is_unlocked(k, int(selection.get(k, 0))):
			catalog.try_unlock(k, int(selection[k]), false)
	if avatar != null:
		avatar.apply_selection(catalog, selection)
		avatar.trigger_twirl()
	if toys != null:
		toys.outfit_changes += 1
		toys.trigger_pet_celebrate()
		_sync_toy_palette()
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_transform")
	_haptic(16)
	if ui != null:
		var o_name := String(catalog.outfits[clampi(int(selection.get("outfit_idx", 0)), 0, catalog.outfits.size() - 1)].get("name", ""))
		var score: int = toys.charm_score() if toys != null else 100
		ui.show_toast("🎁 拆出惊喜造型：%s！💖 魅力 %d 分！" % [o_name, score], DressUpUI.COL_PINK, 2.8)
	_check_wish_progress()
	if ui != null: ui.queue_redraw()
	show_speech_bubble("🎁 哇！闪耀魔法大变身！✨", 2.6)


func apply_preset_look(idx: int) -> void:
	selection = catalog.apply_preset(selection, idx)
	if avatar != null:
		avatar.apply_selection(catalog, selection)
		avatar.trigger_twirl()
	if toys != null:
		toys.outfit_changes += 1
		toys.trigger_pet_celebrate()
		_sync_toy_palette()
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_sparkle")
	if idx >= 0 and idx < catalog.presets.size() and ui != null:
		var pname := String(catalog.presets[idx].get("name", ""))
		ui.show_toast("换上一键套装：" + pname + " ✨", DressUpUI.COL_PINK)
		show_speech_bubble("好喜欢" + pname + "！✨", 2.4)
	_check_wish_progress()
	if ui != null: ui.queue_redraw()


func spin_stage(dir: float) -> void:
	preview_yaw = wrapf(preview_yaw + dir * PI * 0.25, -PI, PI)
	if audio != null:
		audio.play("du_tap")


func toggle_wardrobe_closeup() -> void:
	wardrobe_closeup_mode = 0 if wardrobe_closeup_mode == 1 else 1
	if audio != null:
		audio.play("du_tap")
	if ui != null:
		ui.queue_redraw()


func trigger_magic_burst() -> void:
	if avatar != null:
		avatar.trigger_twirl()
	if toys != null:
		toys.trigger_pet_celebrate()
		if not in_wardrobe and avatar != null:
			var pop_n: int = toys.cast_magic_wave(avatar.position)
			if pop_n > 0 and ui != null:
				ui.show_toast("✨ 魔法冲击波戳破 %d 个泡泡！🫧" % pop_n, DressUpUI.COL_LILAC, 1.8)
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_transform")
	show_speech_bubble("✨ 魔法闪耀变身秀！", 2.2)


func set_dancing(on: bool) -> void:
	dancing = on
	if audio != null: audio.set_bgm_mode(on)
	if avatar != null:
		if audio != null: avatar.dance_bpm = audio.current_song_bpm()
		avatar.set_dancing(on)
	if toys != null: toys.set_dancing(on)
	if on:
		_haptic(14)
		if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
		if not in_wardrobe and rhythm != null:
			vel_xz = Vector2.ZERO; _has_tap_target = false
			if absf(wrapf(cam_yaw - hero_yaw, -PI, PI)) < 0.7: cam_yaw = wrapf(hero_yaw + PI * 0.88, -PI, PI)
			rhythm.start(true, audio)
			bubble_timer = 0.0
			if ui != null: ui.clear_toast()
		else:
			if ui != null: ui.show_toast("♪ %s · 小可爱开心跳舞中～ ★" % (audio.current_song_name() if audio != null else "偶像舞曲"), DressUpUI.COL_PINK, 2.6)
			show_speech_bubble("♪ 啦啦啦~ 一起跳舞吧！ ♪", 2.6)
	else:
		if rhythm != null and rhythm.active:
			var sum: Dictionary = rhythm.build_summary()
			rhythm.stop()
			if not sum.is_empty():
				catalog.star_bank += int(sum.get("bonus", 0))
				if ui != null: ui.show_toast(String(sum["msg"]), DressUpUI.COL_GOLD, 3.2)
		elif rhythm != null:
			rhythm.stop()
		if ui != null: ui.queue_redraw()


func trigger_twirl_action() -> void:
	if dancing: set_dancing(false)
	if not in_wardrobe and not grounded:
		trigger_jump()
		return
	if mode_ctrl != null:
		if mode_ctrl.state() == "TWIRL":
			mode_ctrl.dispatch("stop")
		mode_ctrl.dispatch("twirl")


func _celebrate_look(sfx: String, toast_msg: String, col: Color, bubble := "") -> void:
	if avatar != null: avatar.trigger_twirl()
	if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
	if audio != null: audio.play(sfx)
	if ui != null and not toast_msg.is_empty(): ui.show_toast(toast_msg, col)
	if not bubble.is_empty(): show_speech_bubble(bubble, 2.4)
	if ui != null: ui.queue_redraw()


func replay_star_hunt() -> void:
	if world != null: world.reset_stars()
	_celebrate_look("du_fanfare", "星星糖重新藏好啦！再去寻找吧！ ✨", DressUpUI.COL_GOLD, "✨ 再次出发收集星星！")


func set_wardrobe_option(key: String, idx: int) -> void:
	selection[key] = idx
	if avatar != null:
		avatar.apply_selection(catalog, selection)
		if key in ["hair_acc_idx", "hairstyle_idx", "eye_color_idx", "hair_color_idx"]: avatar.trigger_head_nod()
		else: avatar.trigger_happy_bounce()
	if toys != null:
		toys.outfit_changes += 1
		if key == "palette_idx": _sync_toy_palette()
		toys.trigger_pet_hop()
	if world != null and avatar != null:
		world.spawn_sparkles(avatar.position + Vector3.UP * 0.45, "ffd86b" if key == "hair_acc_idx" else "ff9ec8", 10, 0.72)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_chime" if key in ["hair_acc_idx", "hairstyle_idx"] else ("du_sparkle" if key in ["outfit_idx", "char_idx"] else "du_tap"))
	var desc: Dictionary = session.describe_change(catalog, key, idx)
	if ui != null and not desc.is_empty():
		ui.show_toast(String(desc.get("toast", "")), Color(String(desc.get("col", "ff6fa5"))))
		if desc.has("bubble"): show_speech_bubble(String(desc["bubble"]), float(desc.get("dur", 1.8)))
	_check_wish_progress()
	if ui != null: ui.queue_redraw()


func _check_wish_progress() -> void:
	var wish_res: Dictionary = session.check_wish_fulfilled(selection)
	if wish_res.is_empty(): return
	var rw := int(wish_res.get("reward", 4))
	catalog.star_bank += rw
	if toys != null: toys.trigger_pet_celebrate()
	_haptic(18)
	_celebrate_look("du_transform", "🌟 达成心愿！⭐+%d！下一轮新心愿来啦！" % rw, DressUpUI.COL_GOLD, "🎉 心愿完成 ⭐+%d！" % rw)


func save_custom_slot(slot_i: int) -> void:
	var oc := clampi(int(selection.get("outfit_idx", 0)), 0, maxi(0, catalog.outfits.size() - 1))
	var tag := String(catalog.outfits[oc].get("tag", "套装%d" % (slot_i + 1))) if not catalog.outfits.is_empty() else "搭配"
	session.save_slot(slot_i, selection, tag)
	if audio != null: audio.play("du_sparkle")
	_haptic(12)
	if ui != null:
		ui.show_toast("💾 已把【%s】存进我的衣柜 %d！" % [tag, slot_i + 1], DressUpUI.COL_PINK, 2.2)
		ui.queue_redraw()


func load_custom_slot(slot_i: int) -> void:
	if not session.has_slot(slot_i):
		save_custom_slot(slot_i)
		return
	selection = session.get_slot_sel(slot_i)
	if avatar != null: avatar.apply_selection(catalog, selection)
	if toys != null:
		toys.trigger_pet_celebrate()
		_sync_toy_palette()
	_celebrate_look("du_sparkle", "✨ 换回我保存的搭配 %d！" % (slot_i + 1), DressUpUI.COL_LILAC)


func randomize_look() -> void:
	selection = catalog.randomize_selection(_rng, false, int(selection.get("char_idx", 0)), true)
	if avatar != null: avatar.apply_selection(catalog, selection)
	_check_wish_progress()
	_celebrate_look("du_sparkle", "随机星梦搭配完成！超可爱！", DressUpUI.COL_LILAC)


func trigger_jump() -> void:
	if in_wardrobe:
		return
	if dancing: set_dancing(false)
	jump_buf_t = 0.16
	_try_consume_jump()


func _try_consume_jump() -> bool:
	if jump_buf_t <= 0.0:
		return false
	if grounded or coyote_t > 0.0:
		_haptic(12)
		vel_y = JUMP_SPEED
		grounded = false
		coyote_t = 0.0
		jump_buf_t = 0.0
		air_jumps_left = 1
		if mode_ctrl != null:
			mode_ctrl.dispatch("jump")
		return true
	if air_jumps_left > 0:
		vel_y = DOUBLE_JUMP_SPEED
		air_jumps_left -= 1
		jump_buf_t = 0.0
		if mode_ctrl != null:
			mode_ctrl.dispatch("jump")
		return true
	return false


const SELECT_KEY_MAP := {
	"char": "char_idx",
	"hairstyle": "hairstyle_idx",
	"outfit": "outfit_idx",
	"hair_acc": "hair_acc_idx",
	"palette": "palette_idx",
	"hair_color": "hair_color_idx",
	"eye_color": "eye_color_idx",
	"wing": "wing_idx",
	"prop": "prop_idx",
}


func start_runway_show() -> void:
	showtime_t = 2.8
	showtime_rating = catalog.rate_look(selection)
	if avatar != null:
		avatar.trigger_twirl()
	if toys != null:
		toys.trigger_pet_celebrate()
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_transform")
	_haptic(16)
	var grade := String(showtime_rating.get("grade", "SSS"))
	var title := String(showtime_rating.get("title", "梦幻小公主"))
	if ui != null:
		ui.show_toast("✨ T台走秀评价：【%s】%s！" % [grade, title], DressUpUI.COL_GOLD, 2.8)
		ui.queue_redraw()
	show_speech_bubble("✨ %s %s" % [grade, title], 2.6)


func _try_select_wardrobe(act: String, idx: int) -> void:
	var sel_key := String(SELECT_KEY_MAP.get(act, ""))
	if sel_key.is_empty():
		return
	if not catalog.is_unlocked(sel_key, idx):
		var res := catalog.try_unlock(sel_key, idx, true)
		if not bool(res.get("ok", false)):
			if audio != null: audio.play("du_tap")
			_haptic(6)
			if ui != null:
				ui.show_toast("⭐ 还差 %d 颗星星糖！完成上方心愿或去草地收集解锁～" % int(res.get("need", 1)), DressUpUI.COL_GOLD, 2.5)
			return
		if world != null and avatar != null:
			world.spawn_magic_transform(avatar.position)
		if audio != null:
			audio.play("du_transform")
		_haptic(16)
		if ui != null:
			ui.show_toast("🔓 花费 %d⭐ 解锁新宝贝！好闪耀！✨" % int(res.get("cost", 0)), DressUpUI.COL_GOLD, 2.5)
	set_wardrobe_option(sel_key, idx)


func _handle_ui_action(hit: Dictionary) -> void:
	var act := String(hit.get("action", ""))
	var idx := int(hit.get("idx", 0))
	if ui != null:
		ui.pulse_card(act, idx)
	if SELECT_KEY_MAP.has(act):
		_try_select_wardrobe(act, idx)
		return
	match act:
		"tab":
			ui.active_tab = idx
			ui.panel_scroll_y = 0.0
			wardrobe_closeup_mode = -1
			if audio != null: audio.play("du_tap")
			_haptic(8)
			ui.queue_redraw()
		"preset":
			_haptic(12)
			apply_preset_look(idx)
		"mystery_box": open_mystery_box()
		"runway_show": start_runway_show()
		"pet_select":
			if toys != null:
				toys.set_pet_type(idx)
				if audio != null: audio.play("du_giggle")
				_haptic(10)
				if ui != null:
					var pnames := ["云朵垂耳兔", "星月小精灵", "草莓布丁猫"]
					ui.show_toast("🐾 带上小可爱：" + pnames[idx % pnames.size()], DressUpUI.COL_PINK, 2.0)
					ui.queue_redraw()
		"slot_use": load_custom_slot(idx)
		"slot_save": save_custom_slot(idx)
		"random": randomize_look()
		"dance", "play_dance": set_dancing(not dancing)
		"twirl": trigger_twirl_action()
		"wave":
			if dancing: set_dancing(false)
			if mode_ctrl != null: mode_ctrl.dispatch("pose")
		"spin_left": spin_stage(-1.0)
		"spin_right": spin_stage(1.0)
		"toggle_closeup": toggle_wardrobe_closeup()
		"magic_burst": trigger_magic_burst()
		"replay_stars": replay_star_hunt()
		"go_play": exit_wardrobe_to_play()
		"open_wardrobe": enter_wardrobe()
		"sky":
			if world != null:
				world.apply_sky_mood(world.sky_mood + 1)
				if audio != null: audio.play("du_chime")
				ui.queue_redraw()
		"mute":
			if audio != null:
				if audio.toggle_mute() and dancing: set_dancing(false)
				ui.queue_redraw()
		"photo":
			_take_photo()
		"play_jump": trigger_jump()
		"play_twirl": trigger_twirl_action()
		"play_wave":
			if dancing: set_dancing(false)
			if mode_ctrl != null: mode_ctrl.dispatch("pose")
		"rhythm_lane":
			if rhythm != null: rhythm.hit_lane(idx, avatar, toys, world, audio, catalog, ui, self)
		"rhythm_song":
			if audio != null and rhythm != null:
				audio.cycle_dance_track()
				if avatar != null: avatar.dance_bpm = audio.current_song_bpm()
				rhythm.start(false, audio)
				if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
				ui.show_toast("♪ 切换舞曲：《%s》 (%d BPM)" % [audio.current_song_name(), int(audio.current_song_bpm())], DressUpUI.COL_PINK, 2.0)
				ui.queue_redraw()
		"rhythm_showtime":
			if rhythm != null: rhythm.trigger_showtime_action(avatar, toys, world, audio, catalog, ui, self)
		"rhythm_diff":
			if rhythm != null:
				var df: int = rhythm.toggle_difficulty()
				ui.show_toast("♪ 音游难度：" + ("劲乐挑战 ★" if df == 1 else "甜心入门 🌸"), DressUpUI.COL_PINK, 1.8)
				ui.queue_redraw()
		"rhythm_exit": set_dancing(false)


func _take_photo() -> void:
	if audio != null:
		audio.play("du_star")
	if is_inside_tree() and get_viewport() != null and not headless_test:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		var p := "user://starlight_dressup_%s.png" % stamp
		img.save_png(p)
		var thumb := img.duplicate() as Image
		thumb.resize(312, 192, Image.INTERPOLATE_BILINEAR)
		polaroid_tex = ImageTexture.create_from_image(thumb)
		polaroid_timer = 3.2
		ui.show_toast("咔嚓！纪念照片已保存！", DressUpUI.COL_GOLD)
		ui.queue_redraw()


func _update_joy_from_pos(pos: Vector2) -> void:
	if ui == null:
		return
	var base := joy_anchor if joy_anchor.x >= 0.0 else ui.joystick_center()
	var rad: float = maxf(38.0, ui.joystick_radius() * 0.72)
	var d := (pos - base) / rad
	joy_vec = d.normalized() if d.length() > 1.0 else d
	_has_tap_target = false
	ui.queue_redraw()


func _raycast_play_target(screen_pos: Vector2) -> bool:
	if camera == null or world == null:
		return false
	var ray_o := camera.project_ray_origin(screen_pos)
	var ray_d := camera.project_ray_normal(screen_pos)
	var prev_p := ray_o
	for i in range(1, 88):
		var t := float(i) * 0.45
		var pt := ray_o + ray_d * t
		var fy := world.floor_height_at(Vector2(pt.x, pt.z), prev_p.y + 0.5)
		if pt.y <= fy + 0.08:
			var xz := Vector2(pt.x, pt.z)
			if xz.length() > DressUpWorld.PLAY_BOUNDS_R:
				xz = xz.normalized() * DressUpWorld.PLAY_BOUNDS_R
			_tap_target_xz = xz
			_has_tap_target = true
			_tap_stall_t = 0.0
			_tap_prev_dist = pos_xz.distance_to(xz)
			world.spawn_sparkles(Vector3(xz.x, fy + 0.15, xz.y), "ff8ec6", 10, 0.35)
			return true
		prev_p = pt
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		touch_ui_active = true
		_emu_touch_until_ms = Time.get_ticks_msec() + 900
		if st.pressed:
			_touch_pts[st.index] = st.position
			if _touch_pts.size() == 2 and in_wardrobe:
				var vals := _touch_pts.values()
				_pinch_prev_dist = (vals[0] as Vector2).distance_to(vals[1] as Vector2)
				_scroll_touch_idx = -1
				_pending_touch_hit = {}
				_orbit_touch_idx = -1
				return
			if ui != null:
				var hit := ui.hit_test(st.position)
				if in_wardrobe and ui.wardrobe_panel_rect().has_point(st.position):
					_scroll_touch_idx = st.index
					_press_pos = st.position
					_pending_touch_hit = hit
					_scroll_touch_moved = false
					return
				if not hit.is_empty():
					_haptic(8)
					_handle_ui_action(hit)
					return
				var vp := ui.size if ui.size.x > 10.0 else get_viewport().get_visible_rect().size
				var in_joy_zone := not in_wardrobe and (rhythm == null or not rhythm.active) and (ui.joystick_rect().has_point(st.position) or (st.position.x < vp.x * 0.40 and st.position.y > vp.y * 0.36))
				if in_joy_zone and _joy_touch_idx < 0:
					_joy_touch_idx = st.index
					_joy_active = true
					var jc := ui.joystick_center()
					joy_anchor = jc if st.position.distance_to(jc) <= 64.0 else Vector2(clampf(st.position.x, 76.0, vp.x * 0.36), clampf(st.position.y, vp.y * 0.45, vp.y - 84.0))
					_update_joy_from_pos(st.position)
					return
			_orbit_touch_idx = st.index
			_press_pos = st.position
			_drag_orbit = true
		else:
			_touch_pts.erase(st.index)
			if _touch_pts.size() < 2:
				_pinch_prev_dist = -1.0
			if st.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_joy_active = false
				joy_vec = Vector2.ZERO
				joy_anchor = Vector2(-1.0, -1.0)
				if ui != null: ui.queue_redraw()
			elif st.index == _scroll_touch_idx:
				if not _scroll_touch_moved and not _pending_touch_hit.is_empty():
					_haptic(8)
					_handle_ui_action(_pending_touch_hit)
				_scroll_touch_idx = -1
				_pending_touch_hit = {}
				_scroll_touch_moved = false
			elif st.index == _orbit_touch_idx:
				if _drag_orbit and _press_pos.distance_to(st.position) < 14.0:
					if in_wardrobe: _try_pet_avatar(st.position)
					elif not _try_pet_avatar(st.position) and (rhythm == null or not rhythm.active): _raycast_play_target(st.position)
				_orbit_touch_idx = -1
				_drag_orbit = false
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touch_ui_active = true
		_emu_touch_until_ms = Time.get_ticks_msec() + 900
		_touch_pts[sd.index] = sd.position
		if in_wardrobe and _touch_pts.size() >= 2:
			var vals := _touch_pts.values()
			var cur_d := (vals[0] as Vector2).distance_to(vals[1] as Vector2)
			if _pinch_prev_dist > 10.0:
				wardrobe_zoom = clampf(wardrobe_zoom - (cur_d - _pinch_prev_dist) * 0.0028, 0.72, 1.38)
			_pinch_prev_dist = cur_d
			return
		if _joy_active and sd.index == _joy_touch_idx:
			_update_joy_from_pos(sd.position)
		elif sd.index == _scroll_touch_idx and ui != null:
			if sd.position.distance_to(_press_pos) >= 10.0 * ui.virtual_scale():
				_scroll_touch_moved = true
				_pending_touch_hit = {}
			if _scroll_touch_moved:
				ui.scroll_panel(-sd.relative.y)
		elif _drag_orbit and sd.index == _orbit_touch_idx:
			if in_wardrobe:
				preview_yaw += sd.relative.x * 0.011
			else:
				cam_yaw = wrapf(cam_yaw - sd.relative.x * 0.0075, -PI, PI)
				cam_pitch = clampf(cam_pitch + sd.relative.y * 0.0055, -0.05, 0.72)
		return

	if event is InputEventPanGesture:
		if in_wardrobe and ui != null and ui.wardrobe_panel_rect().has_point(event.position):
			ui.scroll_panel(event.delta.y * 18.0)
			return

	if event is InputEventMouseMotion:
		if event.device == -1 or Time.get_ticks_msec() < _emu_touch_until_ms:
			return
		if ui != null:
			ui.update_hover(event.position)
		if _joy_active and not in_wardrobe:
			_update_joy_from_pos(event.position)
		elif _drag_orbit:
			if in_wardrobe:
				preview_yaw += event.relative.x * 0.010
			else:
				cam_yaw = wrapf(cam_yaw - event.relative.x * 0.007, -PI, PI)
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.005, -0.05, 0.72)
		return

	if event is InputEventMouseButton:
		if event.device == -1 or Time.get_ticks_msec() < _emu_touch_until_ms:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				if _joy_active:
					_joy_active = false
					joy_vec = Vector2.ZERO
					joy_anchor = Vector2(-1.0, -1.0)
					if ui != null: ui.queue_redraw()
				elif _drag_orbit and _press_pos.distance_to(mb.position) < 10.0:
					if in_wardrobe:
						_try_pet_avatar(mb.position)
					elif not _try_pet_avatar(mb.position):
						_raycast_play_target(mb.position)
				_drag_orbit = false
				return
			if ui != null:
				var hit := ui.hit_test(mb.position)
				if not hit.is_empty():
					_handle_ui_action(hit)
					return
				if in_wardrobe and ui.wardrobe_panel_rect().has_point(mb.position):
					return
				if not in_wardrobe and (rhythm == null or not rhythm.active) and ui.joystick_rect().has_point(mb.position):
					_joy_active = true
					joy_anchor = ui.joystick_center()
					_update_joy_from_pos(mb.position)
					return
			if rhythm != null and rhythm.active: return
			_press_pos = mb.position
			_drag_orbit = true
			return
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if in_wardrobe:
				if ui != null and ui.wardrobe_panel_rect().has_point(mb.position):
					ui.scroll_panel(-28.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 28.0)
				else:
					wardrobe_zoom = clampf(wardrobe_zoom + (-0.08 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08), 0.72, 1.38)
			return

	if event is InputEventKey:
		var ek := event as InputEventKey
		var key := ek.physical_keycode if ek.physical_keycode else ek.keycode
		if not ek.pressed:
			_keys.erase(key)
			return
		if ek.echo:
			return
		if not in_wardrobe and rhythm != null and rhythm.active:
			var r_lane := RhythmCls.key_to_lane(key)
			if r_lane >= 0:
				rhythm.hit_lane(r_lane, avatar, toys, world, audio, catalog, ui, self)
				return
			if key == KEY_SPACE and rhythm.fever >= 0.55:
				rhythm.trigger_showtime_action(avatar, toys, world, audio, catalog, ui, self)
				return
			if key == KEY_ESCAPE:
				set_dancing(false); return
		_keys[key] = true
		if key == KEY_TAB or (key == KEY_C and not in_wardrobe):
			if in_wardrobe: exit_wardrobe_to_play()
			else: enter_wardrobe()
			return
		if in_wardrobe:
			if key == KEY_ENTER or key == KEY_KP_ENTER: exit_wardrobe_to_play()
			elif key == KEY_R: randomize_look()
			return
		if key == KEY_SPACE: trigger_jump()
		elif key == KEY_Q or key == KEY_F: trigger_twirl_action()
		elif key == KEY_M: set_dancing(not dancing)
		elif key == KEY_E and mode_ctrl != null: mode_ctrl.dispatch("pose")


func _physics_process(dt: float) -> void:
	_clock += dt
	if bubble_timer > 0.0:
		bubble_timer = maxf(0.0, bubble_timer - dt)
	if polaroid_timer > 0.0:
		polaroid_timer = maxf(0.0, polaroid_timer - dt)
	if showtime_t > 0.0:
		showtime_t = maxf(0.0, showtime_t - dt)
		if showtime_t > 0.9 and showtime_t < 1.05 and avatar != null and avatar._wave_t <= 0.05:
			avatar.trigger_wave()
	if _warmup.tick(dt) and _warmup_canvas != null:
		_warmup_canvas.queue_redraw()
	if ui != null:
		ui.tick(dt)

	if in_wardrobe:
		_step_wardrobe(dt)
		if toys != null and avatar != null:
			toys.tick(dt, true, avatar.position, preview_yaw, true, 0.0)
	else:
		_step_playground(dt)

	if world != null:
		var p_pos := avatar.position if avatar != null else Vector3.ZERO
		world.tick(dt, p_pos)


func _step_wardrobe(dt: float) -> void:
	if avatar == null:
		return
	avatar.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y, 0.0)
	avatar.rotation.y = preview_yaw
	avatar.animate(dt, 0.0, true, 0.0, true, 0.0)
	if _drop_shadow != null:
		_drop_shadow.visible = true
		_drop_shadow.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y + 0.014, 0.0)
		_drop_shadow.scale = Vector3(0.78, 1.0, 0.78)
		var w_sm := _drop_shadow.material_override as StandardMaterial3D
		if w_sm != null:
			w_sm.albedo_color.a = 0.68
	_snap_wardrobe_camera(dt)


func _snap_wardrobe_camera(dt: float) -> void:
	if camera == null or avatar == null:
		return
	var focus_head := (wardrobe_closeup_mode == 1) or (wardrobe_closeup_mode == -1 and ui != null and ui.active_tab in [2, 4])
	var is_port := ui != null and ui.is_portrait()
	var tgt_fov := ((35.0 if focus_head else 42.0) if is_port else (34.0 if focus_head else 39.0)) * wardrobe_zoom
	var tgt_y := (1.16 if focus_head else 0.34) if is_port else (1.38 if focus_head else 0.90)
	var dist := ((2.38 if focus_head else 4.75) if is_port else (2.15 if focus_head else 3.55)) * wardrobe_zoom
	var side_shift := 0.0 if is_port else (-0.34 if focus_head else -0.62)
	var goal_pos := avatar.position + Vector3(side_shift, tgt_y + (0.04 if focus_head else 0.22), dist)
	var look_at := avatar.position + Vector3(side_shift, tgt_y, 0.0)
	if dt <= 0.0:
		camera.fov = tgt_fov
		camera.look_at_from_position(goal_pos, look_at, Vector3.UP)
	else:
		var k := 1.0 - exp(-dt * 7.5)
		camera.fov = lerpf(camera.fov, tgt_fov, k)
		camera.position = camera.position.lerp(goal_pos, k)
		var cur_basis := camera.basis
		var want_basis := Basis.looking_at((look_at - camera.position).normalized(), Vector3.UP)
		camera.basis = cur_basis.slerp(want_basis, k).orthonormalized()


func _input_wish_xz() -> Vector2:
	if rhythm != null and rhythm.active: return Vector2.ZERO
	var ix := float(_keys.has(KEY_D) or _keys.has(KEY_RIGHT)) - float(_keys.has(KEY_A) or _keys.has(KEY_LEFT))
	var iz := float(_keys.has(KEY_S) or _keys.has(KEY_DOWN)) - float(_keys.has(KEY_W) or _keys.has(KEY_UP))
	var v := Vector2(ix, iz)
	if v.length_squared() >= 0.001:
		_has_tap_target = false
		return v.normalized().rotated(-cam_yaw)
	if joy_vec.length_squared() >= 0.02:
		_has_tap_target = false
		var jcl := joy_vec.normalized() if joy_vec.length() > 1.0 else joy_vec
		return jcl.rotated(-cam_yaw)
	if _has_tap_target:
		var delta := _tap_target_xz - pos_xz
		if delta.length() < 0.42:
			_has_tap_target = false
			return Vector2.ZERO
		return delta.normalized()
	return Vector2.ZERO


func _step_playground(dt: float) -> void:
	var wish := _input_wish_xz()
	var sprinting := bool(_keys.has(KEY_SHIFT))
	var top_spd := SPRINT_SPEED if sprinting else RUN_SPEED
	if toys != null and toys.rainbow_trail_t > 0.0:
		top_spd += 1.6
	var resp := 28.0 if grounded else 14.0
	vel_xz = vel_xz.move_toward(wish * top_spd, resp * dt)

	var next_xz := pos_xz + vel_xz * dt
	if next_xz.length() > DressUpWorld.PLAY_BOUNDS_R:
		next_xz = next_xz.normalized() * DressUpWorld.PLAY_BOUNDS_R
	# Smooth push-out collision respecting obstacle top_y (so standing ON platforms works!)
	if world != null:
		for obs in world.obstacles:
			if alt_y >= float(obs.get("top_y", 99.0)) - 0.15:
				continue
			var o_xz: Vector2 = obs["xz"]
			var min_d := float(obs["r"]) + 0.42
			var delta := next_xz - o_xz
			if delta.length_squared() < min_d * min_d:
				var d_len := delta.length()
				var nrm := delta / d_len if d_len > 1e-4 else Vector2(1.0, 0.0)
				next_xz = o_xz + nrm * min_d
	pos_xz = next_xz
	if _has_tap_target:
		var now_d := pos_xz.distance_to(_tap_target_xz)
		if now_d < _tap_prev_dist - 0.015:
			_tap_prev_dist = now_d
			_tap_stall_t = 0.0
		else:
			_tap_stall_t += dt
			if _tap_stall_t >= 0.55:
				_has_tap_target = false
				_tap_stall_t = 0.0

	var floor_y := world.floor_height_at(pos_xz, alt_y) if world != null else 0.0
	var was_grounded := grounded
	coyote_t = 0.14 if grounded else maxf(0.0, coyote_t - dt)
	jump_buf_t = maxf(0.0, jump_buf_t - dt)
	_try_consume_jump()

	vel_y = maxf(-36.0, vel_y - GRAVITY * dt)
	alt_y += vel_y * dt

	if alt_y <= floor_y + 0.02 and vel_y <= 0.0:
		alt_y = floor_y
		vel_y = 0.0
		grounded = true
		air_jumps_left = 1
		if not was_grounded and mode_ctrl != null:
			mode_ctrl.dispatch("land")
	else:
		grounded = false

	# Trampoline spring launch check!
	if world != null and vel_y <= 2.0:
		for tr in world.trampolines:
			var tc: Vector3 = tr["center"]
			if pos_xz.distance_to(Vector2(tc.x, tc.z)) <= 1.20 and absf(alt_y - tc.y) < 0.55:
				vel_y = TRAMPOLINE_SPEED
				grounded = false
				air_jumps_left = 1
				tr["squish"] = 1.0
				world.spawn_sparkles(tc + Vector3.UP * 0.2, "ffe278", 18)
				_haptic(18)
				if audio != null: audio.play("du_boing")
				ui.show_toast("花朵弹跳垫！飞高高啦！", DressUpUI.COL_GOLD, 1.8)
				break

	# Collectible Stars pickup!
	if world != null:
		var hero_center := Vector3(pos_xz.x, alt_y + 0.9, pos_xz.y)
		for s in world.stars:
			if bool(s["collected"]):
				continue
			if hero_center.distance_to(Vector3(s["pos"])) < 1.35:
				s["collected"] = true
				var sn := s["node"] as Node3D
				if is_instance_valid(sn):
					sn.visible = false
				world.spawn_sparkles(Vector3(s["pos"]), "ffe278", 16)
				world.trigger_deer_reaction()
				var cnt := world.collected_star_count()
				catalog.star_bank += 1
				_haptic(14)
				if audio != null:
					var penta := [1.0, 1.122, 1.26, 1.498, 1.682, 2.0]
					audio.play("du_star", -5.0, float(penta[cnt % penta.size()]))
				if cnt >= world.stars.size():
					ui.show_toast("太棒啦！集齐全部 %d 颗星星糖！✨" % cnt, DressUpUI.COL_GOLD, 3.5)
				else:
					ui.show_toast("星星糖 +1  (%d / %d)" % [cnt, world.stars.size()], DressUpUI.COL_GOLD, 1.5)
				ui.queue_redraw()

	var spd := vel_xz.length()
	if dancing and spd > 0.45: set_dancing(false)
	# Auto-release finished TWIRL / POSE back to IDLE / RUN so action buttons never lock up!
	if grounded and mode_ctrl != null:
		var st_now := mode_ctrl.state()
		if (st_now == "TWIRL" and avatar._twirl_t <= 0.01) or (st_now == "POSE" and avatar._wave_t <= 0.01):
			mode_ctrl.dispatch("move" if spd > 0.25 else "stop")

	# Floral garden arch magic petal shower when running beneath arches!
	if world != null:
		for az in [-7.8, -24.5]:
			var ak := str(az)
			if pos_xz.distance_to(Vector2(0.0, az)) < 1.9:
				if not bool(_arch_burst_done.get(ak, false)):
					_arch_burst_done[ak] = true
					world.spawn_sparkles(Vector3(pos_xz.x, alt_y + 2.1, az), "ffb8dc", 16, 0.85)
					world.trigger_deer_reaction()
					if audio != null: audio.play("du_chime")
					show_speech_bubble("🌸 穿过花门啦！", 1.8)
			elif pos_xz.distance_to(Vector2(0.0, az)) > 3.5:
				_arch_burst_done[ak] = false

	# Character orientation & movement state sync
	var turn_rate := 0.0
	if spd > 0.25:
		var tgt_yaw := atan2(-vel_xz.x, -vel_xz.y)
		var diff := angle_difference(hero_yaw, tgt_yaw)
		hero_yaw = lerp_angle(hero_yaw, tgt_yaw, 1.0 - exp(-dt * 14.0))
		turn_rate = clampf(diff * 2.0, -1.5, 1.5)
		if grounded and mode_ctrl != null and mode_ctrl.state() == "IDLE":
			mode_ctrl.dispatch("move")
		# Gentle kid-friendly camera lazy follow when moving sideways without manual drag
		if not _drag_orbit and not _joy_active:
			var lat := absf(vel_xz.rotated(cam_yaw).x) / maxf(spd, 0.1)
			if lat > 0.35:
				cam_yaw = lerp_angle(cam_yaw, tgt_yaw, dt * 0.65)
	elif grounded and mode_ctrl != null and mode_ctrl.state() == "RUN":
		mode_ctrl.dispatch("stop")

	if _double_spin_t > 0.0:
		_double_spin_t = maxf(0.0, _double_spin_t - dt)
		var p := 1.0 - (_double_spin_t / 0.45)
		avatar.rotation.y = hero_yaw + smoothstep(0.0, 1.0, p) * TAU
	else:
		avatar.rotation.y = hero_yaw

	avatar.position = Vector3(pos_xz.x, alt_y, pos_xz.y)
	avatar.animate(dt, spd, grounded, vel_y, false, turn_rate)
	if rhythm != null and rhythm.active:
		rhythm.tick(dt, avatar, toys, world, audio, catalog, ui, self)
	if toys != null:
		var toy_ev: Dictionary = toys.tick(dt, false, avatar.position, hero_yaw, grounded, vel_y)
		if bool(toy_ev.get("bubble_pop", false)):
			_haptic(10)
			ui.show_toast("🫧 啵！戳破彩虹泡泡 ×%d ✨" % toys.bubbles_popped, DressUpUI.COL_LILAC, 1.4)
			ui.queue_redraw()
		if bool(toy_ev.get("gift_open", false)):
			_haptic(18)
			var rw: Dictionary = catalog.unlock_random_reward(_rng)
			if not rw.is_empty():
				ui.show_toast("🎁 礼盒开出新收藏！且获得🌈彩虹加速！", DressUpUI.COL_GOLD, 2.8)
				show_speech_bubble("🎁 解锁新珍藏啦！✨", 2.5)
			else:
				catalog.star_bank += 3
				ui.show_toast("🎁 拆开魔法礼盒！⭐+3 并开启🌈彩虹光环！", DressUpUI.COL_GOLD, 2.5)
				show_speech_bubble("🎁 好耶！我有彩虹尾巴啦！", 2.4)
			ui.queue_redraw()
		if bool(toy_ev.get("hoop_pass", false)):
			_haptic(18)
			catalog.star_bank += 3
			ui.show_toast("🌈 哇！穿过空中彩虹圈！⭐+3！✨", DressUpUI.COL_PINK, 2.4)
			show_speech_bubble("🌈 飞过彩虹圈啦！！", 2.2)
			ui.queue_redraw()
		if bool(toy_ev.get("party", false)):
			_haptic(22)
			ui.show_toast("🎉 贴纸全集齐！开启星梦彩虹烟花派对！🎆", DressUpUI.COL_GOLD, 3.6)
			show_speech_bubble("🎆 太棒啦！你是星梦小公主！", 3.0)
			ui.queue_redraw()
	var air_h := maxf(0.0, alt_y - floor_y)
	if _drop_shadow != null:
		_drop_shadow.visible = true
		var sh_sc := clampf(1.0 - air_h * 0.10, 0.56, 1.0)
		_drop_shadow.position = Vector3(pos_xz.x, floor_y + 0.018, pos_xz.y)
		_drop_shadow.scale = Vector3(sh_sc, 1.0, sh_sc)
		var sm := _drop_shadow.material_override as StandardMaterial3D
		if sm != null:
			sm.albedo_color.a = clampf(0.95 - air_h * 0.10, 0.42, 0.95)

	# Footsteps & sprint sparkles
	if grounded and spd > 1.2:
		_step_acc += spd * dt
		if _step_acc >= 1.65:
			_step_acc = 0.0
			if audio != null: audio.play("du_step", -14.0)
	if sprinting and spd > 5.0 and world != null:
		_sparkle_acc += dt
		if _sparkle_acc >= 0.09:
			_sparkle_acc = 0.0
			world.spawn_sparkles(avatar.position + Vector3.UP * 0.25, "ffb3d9", 2)

	# Smooth 3rd-person spring camera (with gentle musical concert dolly sway in Rhythm Mode!)
	var r_on := rhythm != null and rhythm.active
	var r_port := ui != null and ui.is_portrait()
	var eff_yaw := cam_yaw + (sin(rhythm.song_t * 0.95) * 0.14 if r_on else 0.0)
	var cam_back := Vector3(sin(eff_yaw) * cos(cam_pitch), sin(cam_pitch), cos(eff_yaw) * cos(cam_pitch))
	var r_fy := avatar.position.y + (0.58 if r_port else 0.68)
	var focus_y := r_fy if r_on else (lerpf(floor_y + 0.85, avatar.position.y + 1.05, 0.58) if air_h > 0.25 else (avatar.position.y + 1.18))
	var focus := Vector3(avatar.position.x, focus_y, avatar.position.z)
	var cam_dist := ((4.75 if r_port else 4.95) + sin(rhythm.song_t * 1.9) * 0.10) if r_on else (4.6 + clampf(air_h * 0.85, 0.0, 2.2))
	var desired_cam := focus + cam_back * cam_dist
	var ground_floor := (world.height_at(desired_cam.x, desired_cam.z) if world != null else 0.0) + 0.45
	desired_cam.y = maxf(desired_cam.y, ground_floor)
	camera.position = camera.position.lerp(desired_cam, 1.0 - exp(-dt * 12.0))
	camera.fov = lerpf(camera.fov, 52.0 if sprinting else 46.0, 1.0 - exp(-dt * 8.0))
	camera.look_at(focus, Vector3.UP)
