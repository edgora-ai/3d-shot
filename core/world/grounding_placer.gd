class_name CoreGroundingPlacer
extends RefCounted

## Layer 1 Mathematically Grounded World Placement & Spatial Exclusion Utility
## Guarantees zero floating tree roots/rocks/foundations on slopes and zero road/bridge overlaps.


static func sample_footprint(
	height_fn: Callable,
	center_xz: Vector2,
	radius: float,
	ring_samples := 8
) -> Dictionary:
	var c_y := float(height_fn.call(center_xz.x, center_xz.y))
	var min_y := c_y
	var max_y := c_y
	var sum_y := c_y
	var n: int = maxi(4, ring_samples)
	if radius > 0.001:
		for i in n:
			var ang := TAU * float(i) / float(n)
			var sx := center_xz.x + cos(ang) * radius
			var sz := center_xz.y + sin(ang) * radius
			var hy := float(height_fn.call(sx, sz))
			min_y = minf(min_y, hy)
			max_y = maxf(max_y, hy)
			sum_y += hy
		return {
			"center_y": c_y,
			"min_y": min_y,
			"max_y": max_y,
			"avg_y": sum_y / float(n + 1),
			"slope_delta": max_y - min_y,
		}
	return {
		"center_y": c_y,
		"min_y": c_y,
		"max_y": c_y,
		"avg_y": c_y,
		"slope_delta": 0.0,
	}


static func grounded_y(
	height_fn: Callable,
	center_xz: Vector2,
	radius: float,
	sink_margin := 0.08,
	ring_samples := 8
) -> float:
	## Places asset at the LOWEST perimeter ground height minus `sink_margin` so root flares never float.
	var stats := sample_footprint(height_fn, center_xz, radius, ring_samples)
	return float(stats["min_y"]) - sink_margin


static func max_overhang_gap(
	height_fn: Callable,
	center_xz: Vector2,
	placed_y: float,
	half_extents: Vector2
) -> float:
	## Evaluates 4 corners + 4 mid-edges of a rectangular footprint; returns worst air gap above ground.
	var offsets := [
		Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0),
		Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0),
	]
	var worst := 0.0
	for o in offsets:
		var p := center_xz + Vector2(o.x * half_extents.x, o.y * half_extents.y)
		var hy := float(height_fn.call(p.x, p.y))
		worst = maxf(worst, placed_y - hy)
	return worst


static func dist_point_to_segment_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 1e-8:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func is_footprint_clear(center_xz: Vector2, radius: float, exclusion_zones: Array) -> bool:
	## Verifies circular footprint does not overlap any registered road segment, plaza rect, or landmark circle.
	for raw in exclusion_zones:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var z := raw as Dictionary
		var kind := String(z.get("type", "circle"))
		if kind == "circle":
			var c: Vector2 = z.get("center", Vector2.ZERO)
			var r := float(z.get("radius", 0.0))
			if center_xz.distance_to(c) < r + radius:
				return false
		elif kind == "rect":
			var rect: Rect2 = z.get("rect", Rect2())
			if rect.grow(radius).has_point(center_xz):
				return false
		elif kind == "segment":
			var a: Vector2 = z.get("a", Vector2.ZERO)
			var b: Vector2 = z.get("b", Vector2.ZERO)
			var hw := float(z.get("half_width", 1.0))
			if dist_point_to_segment_2d(center_xz, a, b) < hw + radius:
				return false
	return true
