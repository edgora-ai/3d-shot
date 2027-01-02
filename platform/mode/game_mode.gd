class_name PlatformGameMode
extends RefCounted
## Layer 2 Platform Contract: Uniform lifecycle & capability adapter for any hosted game mode.
## Allows the Platform shell (launcher, input, audio, HUD, lifecycle) to host independent games
## without importing games/* internals or scattering mode-specific if/elif trees.

var id := ""
var title := ""
var sfx_bank := ""
var multiplayer_capable := false

var _is_active_cb: Callable = Callable()
var _enter_cb: Callable = Callable()
var _leave_cb: Callable = Callable()
var _wants_cursor_cb: Callable = Callable()
var _has_modal_cb: Callable = Callable()
var _close_modal_cb: Callable = Callable()
var _audio_env_cb: Callable = Callable()


func _init(p_id := "", p_title := "", p_sfx_bank := "", p_mp := false) -> void:
	id = p_id
	title = p_title
	sfx_bank = p_sfx_bank
	multiplayer_capable = p_mp


func bind_callbacks(cbs: Dictionary) -> PlatformGameMode:
	if cbs.has("is_active"): _is_active_cb = cbs["is_active"]
	if cbs.has("enter"): _enter_cb = cbs["enter"]
	if cbs.has("leave"): _leave_cb = cbs["leave"]
	if cbs.has("wants_cursor"): _wants_cursor_cb = cbs["wants_cursor"]
	if cbs.has("has_modal"): _has_modal_cb = cbs["has_modal"]
	if cbs.has("close_modal"): _close_modal_cb = cbs["close_modal"]
	if cbs.has("audio_env"): _audio_env_cb = cbs["audio_env"]
	return self


func is_active() -> bool:
	return _is_active_cb.is_valid() and bool(_is_active_cb.call())


func enter(opts: Dictionary = {}) -> void:
	if _enter_cb.is_valid():
		_enter_cb.call(opts)


func leave() -> void:
	if _leave_cb.is_valid():
		_leave_cb.call()


func wants_visible_cursor() -> bool:
	return _wants_cursor_cb.is_valid() and bool(_wants_cursor_cb.call())


func has_open_modal() -> bool:
	return _has_modal_cb.is_valid() and bool(_has_modal_cb.call())


func close_active_modal() -> bool:
	return _close_modal_cb.is_valid() and bool(_close_modal_cb.call())


func audio_environment() -> Dictionary:
	if _audio_env_cb.is_valid():
		var d: Variant = _audio_env_cb.call()
		if d is Dictionary:
			return d
	return {"cs_acoustic": false}
