shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color;
uniform bool ribbon = false;

void fragment() {
	float fade = smoothstep(0.55, 2.8, -VERTEX.z);
	if (ribbon) {
		// Razor-sharp anime/AAA energy slash crescent: blazing white-hot cutting edge + tapered plasma streak dissolution!
		float tip = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.72, UV.x);
		float hot_edge = 1.0 - smoothstep(0.0, 0.16, UV.y);
		float core_thread = 1.0 - smoothstep(0.014, 0.072, abs(UV.y - 0.34));
		float streak = 0.65 + 0.35 * sin(UV.x * 26.0 - UV.y * 12.0 + TIME * 18.0);
		float body = pow(max(0.0, 1.0 - UV.y), 1.65) * streak;
		vec3 col = mix(tint.rgb * 1.65, vec3(1.0, 0.99, 0.96) * 2.35, clamp(hot_edge * 0.85 + core_thread * 0.42, 0.0, 1.0));
		float alpha = tip * clamp(body * 0.64 + hot_edge * 0.90 + core_thread * 0.38, 0.0, 1.0);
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
