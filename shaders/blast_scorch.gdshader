shader_type spatial;
render_mode unshaded, depth_draw_never;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// Irregular multi-harmonic blast soot rays + 2D ash fBM (zero uniform pinwheel!)
	float rays = 0.80 + 0.11 * sin(ang * 5.0 + 0.7) + 0.07 * sin(ang * 11.0 - 1.4) + 0.05 * cos(ang * 17.0 + r * 4.0);
	float ash = vnoise(p * 4.5 + vec2(2.3, 1.7)) * 0.65 + vnoise(p * 11.0 - vec2(4.1, 3.2)) * 0.35;
	float radial = r * rays + (ash - 0.5) * 0.28;
	float core_a = (1.0 - smoothstep(0.16, 0.96, radial)) * 0.94;
	float outer_ash = (1.0 - smoothstep(0.48, 1.04, r + (ash - 0.45) * 0.36)) * 0.44 * ash;
	float ember_ring = (1.0 - smoothstep(0.24, 0.46, r)) * smoothstep(0.05, 0.24, r) * smoothstep(0.42, 0.78, ash);
	vec3 soot = mix(vec3(0.03, 0.028, 0.028), vec3(0.09, 0.078, 0.072), smoothstep(0.25, 0.85, r));
	ALBEDO = soot + vec3(0.55, 0.18, 0.03) * ember_ring * 0.62;
	ALPHA = clamp(max(core_a, outer_ash), 0.0, 0.94);
}
