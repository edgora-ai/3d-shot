shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec3 ray_color = vec3(1.0, 0.90, 0.68);
uniform float strength = 0.0;

varying float vy;
varying vec3 wp;

void vertex() {
	vy = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Ultra-soft painterly light-shaft veil (open frustum, ZERO hard cylinder caps!)
	float fres = pow(max(0.0, abs(dot(normalize(NORMAL), normalize(VIEW)))), 2.8);
	float v_fade = smoothstep(0.0, 0.28, vy) * (1.0 - smoothstep(0.35, 1.0, vy));
	float shimmer = 0.74 + 0.26 * sin(wp.x * 0.12 + wp.z * 0.10 - TIME * 0.55) * cos(vy * 7.0 + TIME * 0.35);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float near_fade = smoothstep(28.0, 78.0, dist);
	ALBEDO = ray_color * (1.10 + 0.20 * vy);
	ALPHA = fres * v_fade * shimmer * near_fade * strength * 0.16;
}
