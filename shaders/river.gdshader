shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform float day = 1.0;
uniform float dusk = 0.0;

varying vec2 r_uv;
varying vec3 wp;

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

void vertex() {
	r_uv = UV;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.x = 0..1 across river bank-to-bank; UV.y = distance downstream in meters
	float bank = abs(r_uv.x - 0.5) * 2.0; // 0 center -> 1 shore
	float flow1 = vnoise(vec2(r_uv.x * 5.2, r_uv.y * 0.18 - TIME * 1.85));
	float flow2 = vnoise(vec2(r_uv.x * 11.0 + 2.3, r_uv.y * 0.36 - TIME * 3.15));
	float ripples = flow1 * 0.58 + flow2 * 0.42;

	// Crisp white foaming bank edges & sunlit boulder rapids streaks
	float bank_foam = smoothstep(0.68, 0.96, bank + (ripples - 0.5) * 0.26);
	float rapid_foam = smoothstep(0.66, 0.88, ripples) * (1.0 - bank * 0.4);
	float foam = clamp(bank_foam * 0.92 + rapid_foam * 0.58, 0.0, 1.0);

	// Sparkling turquoise emerald alpine-stream color
	vec3 deep_col = mix(vec3(0.02, 0.12, 0.22), vec3(0.05, 0.36, 0.48), day);
	vec3 shallow_col = mix(vec3(0.06, 0.22, 0.30), vec3(0.18, 0.68, 0.72), day);
	vec3 water = mix(deep_col, shallow_col, clamp(bank * 0.65 + ripples * 0.45, 0.0, 1.0));
	water = mix(water, vec3(0.32, 0.28, 0.36), dusk * 0.32);
	vec3 col = mix(water, vec3(0.92, 0.98, 1.0) * (0.45 + 0.55 * day), foam);

	float fres = pow(1.0 - max(0.0, abs(dot(NORMAL, VIEW))), 3.0);
	vec3 sky_refl = mix(vec3(0.08, 0.18, 0.34), vec3(0.46, 0.78, 0.98), day);
	sky_refl = mix(sky_refl, vec3(0.95, 0.56, 0.34), dusk * 0.65);

	ALBEDO = mix(col, sky_refl, fres * 0.48 * (1.0 - foam * 0.7));
	ROUGHNESS = mix(0.08, 0.42, foam);
	SPECULAR = 0.85;
	EMISSION = col * (0.04 + foam * 0.10 * (0.35 + 0.65 * day));
	float end_fade = smoothstep(0.0, 36.0, r_uv.y) * (1.0 - smoothstep(310.0, 420.0, r_uv.y));
	ALPHA = (1.0 - smoothstep(0.76, 1.0, bank)) * (0.42 + foam * 0.38) * end_fade;
}
