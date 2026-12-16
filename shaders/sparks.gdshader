shader_type spatial;
render_mode unshaded, world_vertex_coords;

uniform float clock;

void vertex() {
	float age = clamp(clock - INSTANCE_CUSTOM.x, 0., INSTANCE_CUSTOM.y);
	float progress = age / INSTANCE_CUSTOM.y;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 direction = normalize(MODEL_MATRIX[1].xyz);
	vec3 offset = VERTEX - origin;
	float stretch = dot(direction, offset) * progress;
	VERTEX = origin + (offset + direction * stretch) * (1. - progress);
	VERTEX += direction * (age * INSTANCE_CUSTOM.z);
	VERTEX.y -= .5 * INSTANCE_CUSTOM.w * age * age;
	COLOR.rgb *= mix(4.6, 1.4, progress * progress);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
