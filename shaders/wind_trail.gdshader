shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color;
uniform bool ribbon = false;

void fragment() {
	float fade = smoothstep(0.55, 2.8, -VERTEX.z);
	if (ribbon) {
		// Razor-sharp martial crescent slash: crisp white-gold cutting edge + fast clean dissipation (never hides enemy!)
		float tip = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.68, 1.0, UV.x));
		float hot_edge = 1.0 - smoothstep(0.0, 0.12, UV.y);
		float core_thread = 1.0 - smoothstep(0.012, 0.056, abs(UV.y - 0.28));
		float streak = 0.62 + 0.38 * sin(UV.x * 28.0 - UV.y * 14.0 + TIME * 18.0);
		float body = pow(max(0.0, 1.0 - UV.y), 2.15) * streak;
		vec3 col = mix(tint.rgb * 1.45, vec3(1.0, 0.98, 0.92) * 2.10, clamp(hot_edge * 0.86 + core_thread * 0.40, 0.0, 1.0));
		float alpha = tip * clamp(body * 0.46 + hot_edge * 0.84 + core_thread * 0.32, 0.0, 0.92);
		ALBEDO = col;
		ALPHA = fade * alpha;
	} else {
		// Razor-crisp hollow Fresnel energy shockwave (rich saturated weapon hue, zero opaque white blob hiding actors!)
		float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float rim = pow(1.0 - ndv, 2.35);
		float core = pow(ndv, 3.6) * 0.12;
		vec3 col = mix(tint.rgb * 1.55, vec3(1.0, 0.96, 0.86) * 1.75, rim * 0.32);
		ALBEDO = col;
		ALPHA = fade * clamp(rim * 0.50 + core * 0.24, 0.0, 0.44);
	}
}
