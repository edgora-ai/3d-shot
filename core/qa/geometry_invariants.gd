class_name CoreGeometryInvariants
extends RefCounted

## Layer 1 Executable 3D Physical & Geometric Invariant Assertions
## Catches hand-grip float, upside-down palms, roof clipping, leg-torso penetration,
## floating roots/buildings, and road/bridge overlaps BEFORE visual rendering.


static func check_hand_socket_6dof(
	palm_xf: Transform3D,
	socket_xf: Transform3D,
	max_pos_err := 0.025,
	min_align_dot := 0.70,
	label := "hand_socket"
) -> Dictionary:
	var pos_err := palm_xf.origin.distance_to(socket_xf.origin)
	var up_dot := palm_xf.basis.y.normalized().dot(socket_xf.basis.y.normalized())
	var ok := pos_err <= max_pos_err and up_dot >= min_align_dot
	return {
		"ok": ok,
		"name": label,
		"pos_err_m": pos_err,
		"align_dot": up_dot,
		"limit_pos_m": max_pos_err,
		"limit_dot": min_align_dot,
		"detail": "err=%.1fmm (<=%.1fmm), dorsal_dot=%.3f (>=%.2f)" % [
			pos_err * 1000.0, max_pos_err * 1000.0, up_dot, min_align_dot
		],
	}


static func check_cockpit_clearance(
	eye_y: float,
	crown_y: float,
	wheel_top_y: float,
	roof_min_y: float,
	min_eye_above_wheel := 0.10,
	min_headroom := 0.03,
	label := "cockpit_clearance"
) -> Dictionary:
	var eye_margin := eye_y - wheel_top_y
	var head_margin := roof_min_y - crown_y
	var ok := eye_margin >= min_eye_above_wheel and head_margin >= min_headroom
	return {
		"ok": ok,
		"name": label,
		"eye_margin_m": eye_margin,
		"head_margin_m": head_margin,
		"detail": "eye_over_wheel=%.1fcm (>=%.1fcm), headroom=%.1fcm (>=%.1fcm)" % [
			eye_margin * 100.0, min_eye_above_wheel * 100.0,
			head_margin * 100.0, min_headroom * 100.0
		],
	}


static func check_capsule_separation(
	a_pos: Vector3,
	a_rad: float,
	b_pos: Vector3,
	b_rad: float,
	min_gap := 0.005,
	label := "capsule_separation"
) -> Dictionary:
	var gap := a_pos.distance_to(b_pos) - (a_rad + b_rad)
	var ok := gap >= min_gap
	return {
		"ok": ok,
		"name": label,
		"gap_m": gap,
		"limit_m": min_gap,
		"detail": "gap=%.1fmm (>=%.1fmm)" % [gap * 1000.0, min_gap * 1000.0],
	}


static func check_footprint_grounding(
	height_fn: Callable,
	center_xz: Vector2,
	placed_y: float,
	half_extents: Vector2,
	max_air_gap := 0.12,
	label := "footprint_grounding"
) -> Dictionary:
	var gap := CoreGroundingPlacer.max_overhang_gap(height_fn, center_xz, placed_y, half_extents)
	var ok := gap <= max_air_gap
	return {
		"ok": ok,
		"name": label,
		"air_gap_m": gap,
		"limit_m": max_air_gap,
		"detail": "max_air_gap=%.1fcm (<=%.1fcm)" % [gap * 100.0, max_air_gap * 100.0],
	}


static func check_exclusion_clear(
	center_xz: Vector2,
	radius: float,
	zones: Array,
	label := "exclusion_clear"
) -> Dictionary:
	var clear := CoreGroundingPlacer.is_footprint_clear(center_xz, radius, zones)
	return {
		"ok": clear,
		"name": label,
		"detail": "clear" if clear else "footprint overlaps exclusion zone",
	}


static func summarize(results: Array) -> Dictionary:
	var passed := 0
	var failures: Array[String] = []
	for raw in results:
		var r := raw as Dictionary
		if bool(r.get("ok", false)):
			passed += 1
		else:
			failures.append("%s: %s" % [String(r.get("name", "?")), String(r.get("detail", "failed"))])
	return {
		"ok": failures.is_empty(),
		"passed": passed,
		"total": results.size(),
		"failures": failures,
	}
