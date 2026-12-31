shader_type spatial;
render_mode cull_disabled;
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform int map_id = 0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = VERTEX;
	wn = NORMAL;
}
void fragment() {
	float strata = sin(wp.y * 0.018 + sin(wp.x * 0.003 + wp.z * 0.003) * 1.8) * 0.5 + 0.5;
	float foliage = (1.0 - smoothstep(65.0, 215.0, wp.y)) * smoothstep(0.52, 0.86, wn.y);
	float snow = smoothstep(325.0, 430.0, wp.y + wn.y * 75.0 + sin(wp.x * 0.005) * 28.0);
	vec3 col;
	if (map_id == 1) {
		// Desert Red-Rock Canyon ochre & terracotta horizon mesas
		vec3 sand_lo = mix(vec3(0.56, 0.34, 0.20), vec3(0.72, 0.48, 0.28), strata);
		vec3 mesa_hi = mix(vec3(0.46, 0.20, 0.12), vec3(0.66, 0.36, 0.20), strata);
		col = mix(sand_lo, mesa_hi, smoothstep(80.0, 280.0, wp.y));
		snow = 0.0;
	} else if (map_id == 2) {
		// Frost Glacial slate & snow-draped alpine peaks
		vec3 glacier_rock = mix(vec3(0.24, 0.32, 0.42), vec3(0.48, 0.58, 0.68), strata);
		float frost_snow = smoothstep(40.0, 180.0, wp.y + wn.y * 90.0);
		col = mix(glacier_rock, vec3(0.92, 0.96, 1.0), frost_snow);
		snow = frost_snow;
	} else {
		vec3 rock = mix(vec3(0.18, 0.28, 0.40), vec3(0.38, 0.44, 0.48), strata);
		vec3 base = mix(rock, vec3(0.16, 0.38, 0.26), foliage);
		col = mix(base, vec3(0.92, 0.96, 1.0), snow);
	}
	col = mix(col * vec3(0.24, 0.34, 0.56), col, clamp(day * 0.85 + 0.15, 0.0, 1.0));
	col = mix(col, col * vec3(1.18, 0.84, 0.72), dusk * 0.55);
	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.55, snow);
}
void light() {
	float cel = smoothstep(-0.10, 0.25, dot(NORMAL, LIGHT));
	vec3 sky_fill = mix(vec3(0.06, 0.12, 0.24), vec3(0.32, 0.56, 0.88), day);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * (0.20 + 0.92 * cel) + ALBEDO * sky_fill * (1.0 - cel) * 0.30;
}
