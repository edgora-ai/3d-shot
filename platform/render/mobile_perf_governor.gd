class_name PlatformMobilePerfGovernor
extends RefCounted
## Layer 2 Real-Device Adaptive Mobile Dynamic Resolution & Thermal Smoothness Governor.
## Zero games/* dependencies. Active ONLY on mobile/GLES3 when render_scale_idx < 0 ("自动适配")
## and gameplay is live (ignores Pause/Title/Warmup spikes so loading never falsely downscales).

const SCALE_STEPS := [0.60, 0.68, 0.75, 0.82, 0.90, 1.00]
const WINDOW_SEC := 1.60

var _step_idx := 3 # Crisp 0.82x default on real mobile displays (~33% less fragment fill)
var _acc_t := 0.0
var _frames := 0
var _low_streak := 0
var _high_streak := 0
var _applied_once := false


func current_scale() -> float:
	return float(SCALE_STEPS[clampi(_step_idx, 0, SCALE_STEPS.size() - 1)])


func reset(is_mobile_hw: bool) -> void:
	_step_idx = 3 if is_mobile_hw else 4
	_acc_t = 0.0
	_frames = 0
	_low_streak = 0
	_high_streak = 0
	_applied_once = false


func _sync_step_to_scale(cur_scale: float) -> void:
	# Never reverse-spike an already conservative viewport scale (e.g., 0.62x -> 0.82x = +75% fill spike!)
	var best_idx := 0
	for i in SCALE_STEPS.size():
		if float(SCALE_STEPS[i]) <= cur_scale + 0.025:
			best_idx = i
	_step_idx = mini(_step_idx, best_idx)


func tick(dt: float, viewport: Viewport, enabled: bool, target_fps: int) -> void:
	if not enabled or viewport == null or dt <= 0.0 or dt > 0.25:
		return
	if not _applied_once:
		_applied_once = true
		if viewport.scaling_3d_scale > 0.1 and viewport.scaling_3d_scale < current_scale():
			_sync_step_to_scale(viewport.scaling_3d_scale)
		viewport.scaling_3d_scale = current_scale()
		return
	_acc_t += dt
	_frames += 1
	if _acc_t < WINDOW_SEC:
		return
	var avg_fps := float(_frames) / maxf(0.05, _acc_t)
	_acc_t = 0.0
	_frames = 0
	var tgt := float(clampi(target_fps, 30, 120))
	if avg_fps < tgt * 0.80:
		_low_streak += 1
		_high_streak = 0
		if _low_streak >= 2 and _step_idx > 0:
			_step_idx -= 1
			_low_streak = 0
			viewport.scaling_3d_scale = current_scale()
	elif avg_fps >= tgt * 0.95:
		_high_streak += 1
		_low_streak = 0
		if _high_streak >= 3 and _step_idx < SCALE_STEPS.size() - 1:
			_step_idx += 1
			_high_streak = 0
			viewport.scaling_3d_scale = current_scale()
	else:
		_low_streak = 0
		_high_streak = 0
