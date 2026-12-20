shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float intensity = 0.0;
varying float v_tip;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 box = vec3(34.0, 24.0, 34.0);
	v_tip = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	// Fine feathered wind-driven coastal cinema rain falling dynamically around camera
	vec3 fall = vec3(-TIME * 6.2, -TIME * 34.0, TIME * 2.4);
	vec3 rel = mod(seed + fall - CAMERA_POSITION_WORLD, box) - box * 0.5;
	vec3 p = rel + CAMERA_POSITION_WORLD;
	float dist_fade = (1.0 - smoothstep(11.0, 17.0, length(rel.xz))) * smoothstep(1.8, 3.8, length(rel));
	float size = dist_fade * intensity;
	vec3 local = VERTEX * vec3(0.0062, 0.96, 0.0062) * size;
	local.x += local.y * 0.20;
	local.z -= local.y * 0.08;
	VERTEX = local + p - seed;
}

void fragment() {
	float feather = sin(v_tip * 3.14159);
	ALBEDO = vec3(0.76, 0.88, 1.0);
	ALPHA = 0.22 * feather * intensity;
}
