shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float intensity = 0.0;
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 p = base;
	p.x += TIME * 28.0;
	p.z -= TIME * 18.0;
	p.y += sin(TIME * 2.2 + base.x * 0.4) * 1.6;
	vec3 rel = mod(p - cam + vec3(28.0, 10.0, 28.0), vec3(56.0, 20.0, 56.0)) - vec3(28.0, 10.0, 28.0);
	vec3 world_pos = cam + rel + (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}
void fragment() {
	float fx = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	float fy = sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	float wisp = pow(fx, 1.6) * pow(fy, 2.2);
	ALBEDO = vec3(0.95, 0.72, 0.40);
	ALPHA = wisp * intensity * 0.18;
}
