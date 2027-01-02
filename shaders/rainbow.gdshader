shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float strength = 0.0;

vec3 spectral(float t) {
	// Smooth optical rainbow spectrum (violet -> blue -> cyan -> green -> yellow -> orange -> red)
	vec3 c = vec3(0.0);
	c.r = smoothstep(0.45, 0.78, t) + (1.0 - smoothstep(0.02, 0.28, t)) * 0.35;
	c.g = smoothstep(0.12, 0.45, t) * (1.0 - smoothstep(0.68, 0.96, t));
	c.b = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.38, 0.65, t));
	return c;
}

void fragment() {
	// UV.x = along arc (0..1), UV.y = radial thickness (0..1)
	float arc_fade = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x));
	float band = sin(UV.y * PI);
	vec3 col = spectral(UV.y);
	ALBEDO = col * 1.15;
	ALPHA = band * band * arc_fade * strength * 0.34;
}
