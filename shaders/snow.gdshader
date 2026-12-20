shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float intensity = 0.0;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 box = vec3(32.0, 18.0, 32.0);
	// Soft swirling alpine snowflakes drifting slowly in mountain gusts
	vec3 drift = vec3(
		sin(TIME * 0.85 + seed.z * 0.9) * 1.4 - TIME * 0.9,
		-TIME * 2.1,
		cos(TIME * 0.72 + seed.x * 1.1) * 1.4 + TIME * 0.5
	);
	vec3 rel = mod(seed + drift - CAMERA_POSITION_WORLD, box) - box * 0.5;
	vec3 p = rel + CAMERA_POSITION_WORLD;
	float dist_fade = (1.0 - smoothstep(10.0, 16.0, length(rel.xz))) * smoothstep(1.2, 3.0, length(rel));
	float size = dist_fade * intensity * (0.65 + 0.55 * fract(sin(dot(seed.xz, vec2(12.9, 78.2))) * 43758.5));
	// Billboard snow crystal facing camera
	vec3 local = VERTEX * 0.042 * size;
	VERTEX = local + p - seed;
}

void fragment() {
	ALBEDO = vec3(0.95, 0.98, 1.0);
	ALPHA = 0.78 * intensity;
}
