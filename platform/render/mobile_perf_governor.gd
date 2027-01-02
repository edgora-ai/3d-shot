class_name PlatformMobilePerfGovernor
extends RefCounted
## Layer 2 Real-Device Adaptive Mobile Dynamic Resolution & Thermal Smoothness Governor.
## Zero games/* dependencies. Active ONLY on mobile/GLES3 when render_scale_idx < 0 ("自动适配")
## and gameplay is live (ignores Pause/Title/Warmup spikes so loading never falsely downscales).

const SCALE_STEPS := [0.60, 0.68, 0.75, 0.82, 0.88]
const WINDOW_SEC := 1.60

var _step_idx := 3 # Starts at crisp 0.82x on real mobile displays (~33% less fragment fill!)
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


func tick(dt: float, viewport: Viewport, enabled: bool, target_fps: int) -> void:
	if not enabled or viewport == null or dt <= 0.0 or dt > 0.25:
		return
	if not _applied_once:
		_applied_once = true
		viewport.scaling_3d_scale = current_scale()
		return
	_acc_t += dt
	_frames += 1
	if _acc_t < WINDOW_SEC:
		return
	var avg_fps := float(_frames) / maxf(0.05, _acc_t)
	_acc_t = 0.0
	_frames = 0
	var tgt := float(clampi(target_fps, 30, 90))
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
