shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Clean AAA atmospheric electromagnetic storm curtain (ZERO diagonal zebra aliasing stripes!)
uniform vec2 zone_center = vec2(0.0, 0.0);
uniform float qa_time_override = -1.0;

varying vec3 wp;
varying float vy;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vy = clamp(VERTEX.y / 760.0 + 0.5, 0.0, 1.0);
}

void fragment() {
	float t = qa_time_override >= 0.0 ? qa_time_override : TIME;
	vec2 rel = wp.xz - zone_center;
	float ang = atan(rel.y, rel.x);
	// Soft broad undulating plasma waves (no high-frequency diagonal zebra bars!)
	float wave = 0.5 + 0.5 * sin(wp.y * 0.09 - t * 2.2 + sin(ang * 4.0) * 1.4);
	float shimmer = 0.5 + 0.5 * sin(wp.y * 0.24 - t * 3.4 + cos(ang * 6.0 - t * 0.4));
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	float ground_band = exp(-max(0.0, wp.y - 2.0) * 0.028);
	float edge_fade = smoothstep(0.0, 0.03, vy) * (1.0 - smoothstep(0.68, 1.0, vy));
	vec3 col = mix(vec3(0.44, 0.16, 0.92), vec3(0.28, 0.84, 1.0), rim * 0.62 + wave * 0.38);
	col += vec3(0.92, 0.52, 1.0) * (ground_band * 0.95 + shimmer * 0.16);
	ALBEDO = col * 1.32;
	ALPHA = clamp((0.16 + 0.34 * rim + 0.10 * wave + 0.34 * ground_band) * edge_fade, 0.0, 0.68);
}
