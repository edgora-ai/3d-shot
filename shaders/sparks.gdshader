shader_type spatial;
render_mode unshaded, blend_add, world_vertex_coords, depth_draw_never;

uniform float clock;

void vertex() {
	float age = clamp(clock - INSTANCE_CUSTOM.x, 0., INSTANCE_CUSTOM.y);
	float progress = age / max(INSTANCE_CUSTOM.y, 0.001);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 direction = normalize(MODEL_MATRIX[1].xyz);
	vec3 offset = VERTEX - origin;
	// Sleek, crisp ember streaks (refined length, zero oversized polygon spikes!)
	float stretch = dot(direction, offset) * (0.16 + 0.42 * (1.0 - progress));
	VERTEX = origin + (offset + direction * stretch) * (1.0 - progress * progress);
	VERTEX += direction * (age * INSTANCE_CUSTOM.z);
	VERTEX.y -= 0.5 * INSTANCE_CUSTOM.w * age * age;
	// Bright luminous core cooling organically into saturated weapon-hue ember!
	vec3 hot = mix(vec3(1.0, 0.97, 0.90), COLOR.rgb, smoothstep(0.05, 0.40, progress));
	COLOR.rgb = hot * mix(2.6, 0.18, progress * progress);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
