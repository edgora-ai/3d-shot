shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform vec4 tint : source_color;
uniform bool ribbon = false;

void fragment() {
	float fade = smoothstep(.65, 3.4, -VERTEX.z);
	float edge = .86;
	float opacity = .82;
	if (ribbon) {
		float tip = smoothstep(0., .12, min(UV.x, 1. - UV.x));
		edge = 1. - smoothstep(.04, .19, UV.y);
		float thread = 1. - smoothstep(.012, .055, abs(UV.y - .68));
		opacity = tip * (.32 * (1. - UV.y) + .62 * edge + .36 * thread);
	}
	ALBEDO = tint.rgb * (1. + 1.46 * edge);
	ALPHA = fade * opacity;
}
