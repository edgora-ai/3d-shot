shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform float day = 1.0;
uniform float dusk = 0.0;

varying vec3 pos;
varying vec2 f_uv;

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
	f_uv = UV;
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(f_uv.y * 10.0 - TIME * 4.5 + f_uv.x * 5.0);
	VERTEX.x += sway * 0.14 * sin(f_uv.y * 3.14159);
	VERTEX.z += cos(f_uv.y * 12.0 - TIME * 5.2) * 0.10 * sin(f_uv.y * 3.14159);
}

void fragment() {
	// f_uv.x = 0..1 across waterfall width; f_uv.y = 0 (crest) -> 1 (plunge pool)
	float flow1 = vnoise(vec2(f_uv.x * 7.5, f_uv.y * 6.0 - TIME * 2.8));
	float flow2 = vnoise(vec2(f_uv.x * 16.0 + 3.1, f_uv.y * 11.5 - TIME * 4.9));
	float streaks = flow1 * 0.56 + flow2 * 0.44;
	float foam = smoothstep(0.38, 0.74, streaks);
	float crest_foam = 1.0 - smoothstep(0.0, 0.14, f_uv.y);
	float plunge_mist = smoothstep(0.76, 1.0, f_uv.y);
	float side_fade = smoothstep(0.0, 0.16, f_uv.x) * (1.0 - smoothstep(0.84, 1.0, f_uv.x));
	float v_fade = smoothstep(0.0, 0.06, f_uv.y) * (1.0 - smoothstep(0.90, 1.0, f_uv.y));

	vec3 aqua = mix(vec3(0.03, 0.12, 0.22), vec3(0.14, 0.68, 0.84), day);
	vec3 white = mix(vec3(0.14, 0.24, 0.36), vec3(0.95, 0.99, 1.0), day);
	white = mix(white, vec3(1.0, 0.76, 0.60), dusk * 0.55);
	vec3 col = mix(aqua, white, clamp(foam * 0.88 + crest_foam * 0.65 + plunge_mist * 0.82, 0.0, 1.0));

	ALBEDO = col;
	ROUGHNESS = 0.22;
	EMISSION = col * (0.005 + 0.18 * day + foam * (0.01 + 0.20 * day) + plunge_mist * (0.01 + 0.20 * day));
	ALPHA = clamp((0.48 + foam * 0.38 + plunge_mist * 0.24) * side_fade * v_fade * mix(0.65, 1.0, day), 0.0, 0.94);
}
