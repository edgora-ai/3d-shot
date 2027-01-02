class_name PlatformAppLifecycle
extends RefCounted
## Layer 2 Platform OS Lifecycle, Wake-Lock, Audio Suspend & Mode Registry Bootstrap.
## Zero games/* imports: binds hosted game modes through dynamic capability adapters.

const _GameMode = preload("res://platform/mode/game_mode.gd")
const _ModeRegistry = preload("res://platform/mode/mode_registry.gd")

var _suspended_master_mute := false
var _bg_paused := false


static func apply_mobile_boot_defaults(is_mobile: bool) -> void:
	if is_mobile and DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(true)


func handle_notification(game: Node, what: int) -> void:
	if not is_instance_valid(game) or not game.is_node_ready() or bool(game.headless_test):
		return
	match what:
		Node.NOTIFICATION_APPLICATION_FOCUS_OUT:
			game.release_controls()
			game.preview_drag = false
			if game.mode == game.Mode.PLAY:
				game.pause_game(true)
		Node.NOTIFICATION_APPLICATION_PAUSED:
			_bg_paused = true
			game.release_controls()
			game.preview_drag = false
			if game.mode == game.Mode.PLAY:
				game.pause_game(true)
			if game.has_method("save") and game.mode != game.Mode.TITLE:
				game.save()
			var bus_idx := AudioServer.get_bus_index("Master")
			if bus_idx >= 0:
				_suspended_master_mute = AudioServer.is_bus_mute(bus_idx)
				AudioServer.set_bus_mute(bus_idx, true)
		Node.NOTIFICATION_APPLICATION_RESUMED:
			if _bg_paused:
				_bg_paused = false
				var bus_idx := AudioServer.get_bus_index("Master")
				if bus_idx >= 0:
					AudioServer.set_bus_mute(bus_idx, _suspended_master_mute)
		Node.NOTIFICATION_WM_GO_BACK_REQUEST:
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_ESCAPE
			ev.keycode = KEY_ESCAPE
			ev.pressed = true
			game._input(ev)


static func _enter_cs(game: Node, opts: Dictionary) -> void:
	if game.cs_mode != null:
		game.cs_mode.start(game, int(opts.get("team", -1)), int(opts.get("seed", -1)), String(opts.get("map_id", "")))


static func _close_cs_modal(game: Node) -> bool:
	if game.cs_mode == null:
		return false
	if bool(game.cs_mode.scoreboard_open):
		game.cs_mode.scoreboard_open = false
		game.cs_mode.mark_hud_dirty()
		return true
	if bool(game.cs_mode.buy_menu_open):
		game.cs_mode._set_buy_menu(false)
		return true
	if bool(game.cs_mode.map_picker_open):
		game.cs_mode._set_map_picker(false)
		return true
	return false


static func _enter_arena(game: Node, opts: Dictionary) -> void:
	var kind := String(opts.get("kind", "arena"))
	if kind == "party":
		game.open_lobby(true)
	elif kind == "duo":
		game.open_lobby(false)
	else:
		game.battle(int(opts.get("match_id", 0)))


static func _leave_arena(game: Node) -> void:
	if game.party != null and bool(game.party.active):
		game.party.leave()
	elif game.duo != null and bool(game.duo.active):
		game.duo.leave()
	elif game.arena != null and bool(game.arena.visible):
		game.leave_battle()


static func _is_open_world_active(game: Node) -> bool:
	if not is_instance_valid(game) or game.mode != game.Mode.PLAY:
		return false
	if game.cs_mode != null and bool(game.cs_mode.active):
		return false
	if game.royale != null and bool(game.royale.active):
		return false
	if (game.party != null and bool(game.party.active)) or (game.duo != null and bool(game.duo.active)) or (game.arena != null and bool(game.arena.visible)):
		return false
	return true


static func _close_open_world_modal(game: Node) -> bool:
	if game.missions != null and bool(game.missions.phone_open):
		game.missions.phone_open = false
		if game.hud:
			game.hud.queue_redraw()
		return true
	if bool(game.npc_menu.get("active", false)):
		game.npc_menu.active = false
		if game.hud:
			game.hud.queue_redraw()
		return true
	if bool(game.photo_mode):
		game.toggle_photo_mode()
		return true
	return false


static func _leave_cs(game: Node) -> void:
	if game.cs_mode != null and bool(game.cs_mode.active):
		game.cs_mode.leave()


static func _enter_br(game: Node, opts: Dictionary) -> void:
	if game.royale != null:
		game.royale.start(game, int(opts.get("seed", -1)))


static func _leave_br(game: Node) -> void:
	if game.royale != null and bool(game.royale.active):
		game.royale.leave()


static func _close_br_modal(game: Node) -> bool:
	if game.royale != null and bool(game.royale.inventory_open):
		game.royale.toggle_inventory()
		return true
	return false


static func build_default_registry(game: Node) -> _ModeRegistry:
	## Registers the 4 distinct hosted games on the Platform without coupling platform/ -> games/*.
	var reg := _ModeRegistry.new()

	reg.register(_GameMode.new("cs_defusal", "CS 5v5 经典爆破", "cs", false).bind_callbacks({
		"is_active": func() -> bool: return is_instance_valid(game) and game.cs_mode != null and bool(game.cs_mode.active),
		"enter": func(opts: Dictionary) -> void: _enter_cs(game, opts),
		"leave": func() -> void: _leave_cs(game),
		"wants_cursor": func() -> bool: return game.cs_mode != null and bool(game.cs_mode.wants_visible_cursor()),
		"has_modal": func() -> bool: return game.cs_mode != null and (bool(game.cs_mode.buy_menu_open) or bool(game.cs_mode.map_picker_open) or bool(game.cs_mode.scoreboard_open)),
		"close_modal": func() -> bool: return _close_cs_modal(game),
		"audio_env": func() -> Dictionary: return {"cs_acoustic": true},
	}))

	reg.register(_GameMode.new("battle_royale", "苍穹大逃杀", "br", false).bind_callbacks({
		"is_active": func() -> bool: return is_instance_valid(game) and game.royale != null and bool(game.royale.active),
		"enter": func(opts: Dictionary) -> void: _enter_br(game, opts),
		"leave": func() -> void: _leave_br(game),
		"wants_cursor": func() -> bool: return game.royale != null and bool(game.royale.inventory_open),
		"has_modal": func() -> bool: return game.royale != null and bool(game.royale.inventory_open),
		"close_modal": func() -> bool: return _close_br_modal(game),
	}))

	reg.register(_GameMode.new("arena_coop", "共鸣竞技与联机", "", true).bind_callbacks({
		"is_active": func() -> bool: return is_instance_valid(game) and ((game.party != null and bool(game.party.active)) or (game.duo != null and bool(game.duo.active)) or (game.arena != null and bool(game.arena.visible))),
		"enter": func(opts: Dictionary) -> void: _enter_arena(game, opts),
		"leave": func() -> void: _leave_arena(game),
	}))

	reg.register(_GameMode.new("open_world", "风屿开放世界", "", false).bind_callbacks({
		"is_active": func() -> bool: return _is_open_world_active(game),
		"enter": func(_opts: Dictionary) -> void: game.start(),
		"leave": func() -> void: game.switch(game.Mode.TITLE),
		"has_modal": func() -> bool: return bool(game.photo_mode) or bool(game.npc_menu.get("active", false)) or (game.missions != null and bool(game.missions.phone_open)),
		"close_modal": func() -> bool: return _close_open_world_modal(game),
	}))

	return reg
