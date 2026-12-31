shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float intensity = 1.0;
uniform float seed_phase = 0.0;

float hash21(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float n = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		n += a * vnoise(p);
		p = p * 2.04 + vec2(1.7, -3.1);
		a *= 0.5;
	}
	return n;
}

void vertex() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * 6.8 + seed_phase * 5.1 + VERTEX.y * 2.4) * 0.18 + cos(TIME * 11.4 + seed_phase * 3.3) * 0.08;
	VERTEX.x += sway * h * h;
	VERTEX.z += cos(TIME * 5.6 + seed_phase * 2.7 + VERTEX.y * 1.9) * 0.12 * h * h;
}

void fragment() {
	// UV.y = 1 at bottom, 0 at top on Godot QuadMesh -> convert to h = 0 (base) .. 1 (tip)
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * 2.6 + seed_phase * 7.0;

	// Rising turbulent flame tongues warped by upward FBM noise
	vec2 n_uv = vec2(x * 1.9 + sin(h * 5.0 - t * 1.4) * 0.22, h * 2.4 - t * 1.15);
	float turb = fbm(n_uv);
	float detail = fbm(n_uv * 2.3 + vec2(3.1, -t * 0.9));

	// Organic teardrop silhouette narrowing toward flickering licking tips
	float half_w = mix(0.88, 0.12, pow(h, 0.72));
	float radial = 1.0 - abs(x) / max(0.08, half_w);
	float shape = radial + (turb - 0.48) * (0.45 + 0.65 * h) + (detail - 0.5) * 0.28;
	float base_fade = smoothstep(0.0, 0.14, h) * (1.0 - smoothstep(0.72, 1.0, h));
	float flame = smoothstep(0.06, 0.58, shape) * base_fade;

	// Blackbody fire ramp: crimson tips -> molten amber -> incandescent white-gold core!
	float core = smoothstep(0.32, 0.86, shape * (1.0 - h * 0.52));
	vec3 col = mix(vec3(1.15, 0.16, 0.02), vec3(2.35, 0.76, 0.10), smoothstep(0.12, 0.62, flame + detail * 0.25));
	col = mix(col, vec3(3.2, 2.55, 1.25), core);

	// Rising tiny glowing sparks inside the flame column
	float sp = smoothstep(0.84, 0.96, vnoise(vec2(x * 14.0, h * 16.0 - t * 3.8))) * smoothstep(0.25, 0.95, h) * (1.0 - abs(x));
	col += vec3(3.4, 2.1, 0.65) * sp;

	ALBEDO = col * intensity;
	ALPHA = clamp((flame * 0.88 + sp * 0.7) * intensity, 0.0, 1.0);
}
