class_name CSMatchState
extends Node3D
## Layer 3 Shared CS 5v5 Match State & Orchestrator Interface Base.
## Breaks circular dependencies between CSDefusal and its helper modules
## (CSCombat, CSDrops, CSHudLayer, CSHudArt, CSInput, CSMatchMeta).

const PLAYER_EYE_STAND := 1.60
const PLAYER_EYE_CROUCH := 1.16
const GRAVITY := 21.2
const JUMP_VEL := 7.75
const BUY_ZONE_RADIUS := 14.5

var game: Node
var active := false
var selected_map_id := "de_dust2"
var current_map_id := "de_skyport"
var match_format := 0 # 0=MR6(7), 1=MR12(13), 2=Warmup DM(30k)
var crosshair_mode := 0 # 0=Follow-Recoil, 1=Dynamic, 2=Static
var crosshair_color_idx := 0
var scope_sens_mul := 1.0
var crouch_toggle := false
var _crouch_toggled := false
var _launched_from_title := false
var _pending_map_switch := ""
var _pending_team_switch := -1
var _fast_forwarding := false
var _dm_respawn_t := 0.0
var rules := CoreDefusalRules.new()
var catalog := {}
var _catalog_validated := false
var map_data := {}
var rng := RandomNumberGenerator.new()

var fp_cam: Camera3D
var viewmodel: CSViewmodel
var prop_root: Node3D
var planted_c4_node: Node3D
var planted_c4_led: MeshInstance3D

# Player FP state
var player_alive := true
var player_hp := 100.0
var player_local_xz := Vector2.ZERO
var player_vel_xz := Vector2.ZERO
var player_y := 0.0
var player_vy := 0.0
var player_grounded := true
var player_crouching := false
var player_walking := false
var player_speed := 0.0
var _eye_h := PLAYER_EYE_STAND
var _step_eye_off := 0.0
var _crouch_tuck := 0.0
var _jump_buf_t := 0.0
var _coyote_t := 0.0
var _prev_slot := 3
var _land_dip := 0.0
var _land_slow_t := 0.0
var _tag_slow_t := 0.0
var _step_dist := 0.0
var _strafe_inp := 0.0
var player_yaw := PI
var player_pitch := 0.0
var player_has_c4 := false
var player_wallet := {}
var player_kills := 0
var player_deaths := 0
var player_hs_kills := 0
var player_mvps := 0
var player_damage_dealt := 0.0
var last_mvp_name := ""
var last_mvp_reason := ""
var _match_elo_delta := 0
var _round_dmg_player := 0.0
var _round_dmg_given := {}
var _round_dmg_taken := {}
var _clutch_announced := false
var _clutch_vs := 0
var _round_purchases: Array[Dictionary] = []
var _prev_round_buys: Array[String] = []
var _match_credits_awarded := false
var _match_credits_earned := 0
var _player_planting := false
var _player_defusing := false
var _pre_plant_slot := 1
var _plant_beep_acc := 0.0
var _c4_led_t := 0.0
var _c4_10s_played := false
var _awp_bolt_t := 0.0
var _awp_scope_t := 0.0
var _awp_rescope := 0
var _post_throw_switch_t := 0.0
var _nade_primed := false
var _nade_throw_mode := 0
var _reload_stage := 0
var _burst_modes := {"glock": false, "famas": false}
var _burst_rem := 0
var _burst_cd := 0.0
var _death_cam_t := 0.0
var _death_look_pt := Vector3.ZERO

# Equipped weapon & gunplay state
var active_slot := 2 # 1=primary, 2=secondary, 3=knife, 4=he, 5=flash, 6=smoke, 7=molo, 8=c4
var active_weapon_id := "usp"
var selected_start_team: int = CoreDefusalRules.Team.CT
var ammo_mag := {}
var ammo_reserve := {}
var fire_cd := 0.0
var reload_t := 0.0
var reload_total := 0.0
var spray_shots := 0
var _spray_rec_acc := 0.0
var recoil_heat := 0.0
var recoil_vis := Vector3.ZERO
var recoil_vel := Vector3.ZERO
var recoil_climb := Vector2.ZERO
var _ads_blend := 0.0
var _ads_held := false
var _round_kills := 0
var _kill_emblem_t := 0.0
var _kill_emblem_hs := false
var _kill_emblem_n := 0
var _fp_fov_punch := 0.0
var _saved_env := {}
var scoped_level := 0
var live_spread_rad := 0.0025
var trigger_released := true

# UI & Feedback state
var buy_menu_open := false
var map_picker_open := false
var scoreboard_open := false
var flash_blind := 0.0
var hitmarker_t := 0.0
var hitmarker_hs := false
var hitmarker_kill := false
var damage_arcs: Array[Dictionary] = []
var round_banner := ""
var round_banner_sub := ""
var round_banner_col := Color("5ef6ff")
var round_banner_t := 0.0
var kill_feed: Array[Dictionary] = []
var spectate_idx := -1
var t_target_site := "A"
var staging_ceasefire := false
var _action_hold := false
var _saved_weather: int = 0
var _hud_dirty := true

# Entities & Utility
var bot_difficulty := 1
var bot_bb := {"ct_alert_site": "", "ct_alert_t": 0.0, "ct_defuser_id": -1, "c4_retriever_id": -1}
var radio_order := ""
var radio_order_t := 0.0
var bots: Array[Dictionary] = []
var active_nades: Array[Dictionary] = []
var smoke_clouds: Array[Dictionary] = []
var fire_pools: Array[Dictionary] = []
var gunfire_pings: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var decals: Array[Node3D] = []
var dropped_items: Array[Dictionary] = []


func _base_fov() -> float:
	return 74.0


func mark_hud_dirty() -> void:
	_hud_dirty = true


func consume_hud_dirty() -> bool:
	var d := _hud_dirty
	_hud_dirty = false
	return d


func _ensure_catalog() -> void:
	if not catalog.is_empty():
		return
	var f := FileAccess.open("res://data/skywake/cs_weapons.json", FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			catalog = parsed
			if not _catalog_validated:
				_catalog_validated = true
				var schema_chk := CoreDataSchemas.validate_cs_weapon_catalog(catalog)
				if not bool(schema_chk.get("ok", true)):
					push_warning("CS weapon catalog schema check: %s" % str(schema_chk.get("errors", [])))


func weapon_cfg(weapon_id: String) -> Dictionary:
	_ensure_catalog()
	var ws: Dictionary = catalog.get("weapons", {})
	return ws.get(weapon_id, ws.get("usp", {}))


func wants_visible_cursor() -> bool:
	return buy_menu_open or map_picker_open or rules.phase == CoreDefusalRules.Phase.MATCH_OVER


# ── Orchestrator virtual interface (overridden by CSDefusal) ──
func _set_buy_menu(_open: bool) -> void:
	pass

func _set_map_picker(_open: bool) -> void:
	pass

func request_map_switch(_new_map_id: String, _new_team := -1) -> void:
	pass

func refund_last_purchase() -> bool:
	return false

func rebuy_previous() -> void:
	pass

func try_takeover_bot() -> bool:
	return false

func issue_radio(_order: String) -> void:
	pass

func _in_buy_zone() -> bool:
	return false

func start(_owner: Node, _p_team: int = -1, _fixed_seed := -1, _map_id := "") -> void:
	pass

func _refill_player_ammo() -> void:
	pass

func select_slot(_slot: int, _apply_draw_cd := true) -> void:
	pass

func toggle_scope() -> void:
	pass

func buy(_item_id: String) -> Dictionary:
	return {"ok": false}

func quick_buy_full() -> void:
	pass

func _cycle_wheel_slot(_step: int) -> void:
	pass

func cycle_spectate(_step := 1) -> void:
	pass

func current_spectate_bot() -> Dictionary:
	return {}

func push_gunfire_ping(_local_xz: Vector2, _team: int) -> void:
	pass

func _start_reload() -> void:
	pass

func _try_primary_action(_initial_press: bool) -> void:
	pass

func _aim_basis() -> Basis:
	return Basis.IDENTITY

func _kill_player(_killer_name: String, _wid: String, _hs: bool, _killer_team: int, _killer_bot: Dictionary = {}, _killer_pos := Vector3.ZERO) -> void:
	pass

func push_damage_arc(_from_xz: Vector2, _hs: bool, _armored: bool) -> void:
	pass

func _damage_bot(_bot: Dictionary, _dmg: float, _hs: bool, _armored: bool, _wid: String, _killer_name: String, _killer_is_player: bool, _hit_dir := Vector3.ZERO, _show_hitmarker := true, _wallbang := false) -> void:
	pass

func _throw_utility(_kind: String, _throw_mode := 0) -> void:
	pass

func _has_defuse_los() -> bool:
	return false

func _fast_forward_round() -> void:
	pass

func alive_counts() -> Dictionary:
	return {"ct": 0, "t": 0}

func _player_eye_world() -> Vector3:
	return Vector3.ZERO

func _push_kill(_killer: String, _victim: String, _wid: String, _hs: bool, _killer_team: int, _wallbang := false) -> void:
	pass

func _show_banner(_title: String, _sub: String, _col: Color, _dur := 2.6) -> void:
	pass

func leave() -> void:
	pass
