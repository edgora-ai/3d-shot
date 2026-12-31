shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Fast 2D-projected organic billowing crimson signal flare smoke plume (cull_back, crisp curling wisps!)
uniform vec3 col_base : source_color = vec3(0.96, 0.24, 0.18);
uniform vec3 col_mid  : source_color = vec3(0.84, 0.18, 0.20);
uniform vec3 col_top  : source_color = vec3(0.94, 0.56, 0.54);
uniform float density = 0.88;
uniform float speed = 1.15;
uniform float seed_offset = 0.0;

varying float v_h;
varying vec3 v_world;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float billow2(vec2 p) {
	float v = n2(p) * 0.62;
	v += n2(p * 2.15 + vec2(4.7, 9.2)) * 0.38;
	return v;
}

void vertex() {
	v_h = UV.y;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = vec2(wp.x + wp.z * 0.7 - TIME * 0.35 + seed_offset, wp.y - TIME * speed);
	float b = billow2(q * 0.85) - 0.48;
	float grow = smoothstep(0.02, 0.72, v_h);
	VERTEX += NORMAL * (b * 1.55) * (0.38 + grow * 1.45);
	VERTEX.x += sin(v_h * 7.2 - TIME * 1.8 + seed_offset) * (0.16 + 0.36 * grow);
	VERTEX.z += cos(v_h * 5.9 - TIME * 1.5 + seed_offset) * (0.12 + 0.26 * grow);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge_soft = pow(ndv, 2.35);
	vec2 p = vec2(v_world.x + v_world.z * 0.65 - TIME * 0.28 + seed_offset, v_world.y - TIME * speed * 1.15) * 1.15;
	float lo = billow2(p);
	float hi = billow2(p * 2.25 + vec2(lo * 1.65, -lo * 1.25));
	float cloud = lo * 0.52 + hi * 0.48;
	float fade_bot = smoothstep(0.0, 0.22, v_h);
	float fade_top = 1.0 - smoothstep(0.42, 0.96, v_h);
	float thresh = mix(0.40, 0.68, smoothstep(0.18, 0.95, v_h));
	float alpha_wisp = smoothstep(thresh, thresh + 0.26, cloud * 0.94 + edge_soft * 0.50);
	float sun_side = clamp(dot(normalize(v_world_norm), normalize(vec3(0.42, 0.72, 0.55))) * 0.38 + 0.62, 0.32, 1.0);
	float billow_light = clamp(lo * 0.76 + hi * 0.38, 0.24, 1.18);
	vec3 col = mix(col_base, col_mid, smoothstep(0.0, 0.44, v_h));
	col = mix(col, col_top, smoothstep(0.44, 0.94, v_h));
	vec3 shadow_col = col * vec3(0.42, 0.28, 0.34);
	col = mix(shadow_col, col * 1.14, clamp(sun_side * billow_light, 0.0, 1.0));
	col += vec3(1.0, 0.54, 0.24) * (1.0 - smoothstep(0.0, 0.18, v_h)) * 0.48;
	ALBEDO = col;
	ALPHA = clamp(alpha_wisp * smoothstep(0.16, 0.70, edge_soft) * fade_bot * fade_top * density, 0.0, 0.88);
}
