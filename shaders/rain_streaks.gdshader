shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float intensity = 0.0;
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 p = base;
	p.y -= TIME * 34.0;
	p.x += TIME * 7.5;
	vec3 rel = mod(p - cam + vec3(24.0, 14.0, 24.0), vec3(48.0, 28.0, 48.0)) - vec3(24.0, 14.0, 24.0);
	vec3 wpos = cam + rel + (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}
void fragment() {
	float fx = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	float fy = sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	ALBEDO = vec3(0.68, 0.84, 1.0);
	ALPHA = pow(fx, 1.4) * pow(fy, 1.8) * intensity * 0.20;
}
