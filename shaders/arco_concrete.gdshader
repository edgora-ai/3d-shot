shader_type spatial;
render_mode cull_back;

uniform vec4 concrete_tint : source_color = vec4(0.84, 0.80, 0.74, 1.0);
uniform vec4 trim_tint : source_color = vec4(0.24, 0.30, 0.38, 1.0);
uniform vec4 accent_tint : source_color = vec4(0.32, 0.88, 1.0, 1.0);
uniform float night = 0.0;

varying vec3 wp;
varying vec3 wn;
varying float local_y;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local_y = VERTEX.y;
}

void fragment() {
	vec3 _cr = cross(dFdx(wp), dFdy(wp));
	vec3 geo_n = dot(_cr, _cr) > 1e-10 ? normalize(_cr) : wn;
	if (dot(geo_n, wn) < 0.0) {
		geo_n = -geo_n;
	}
	vec3 flat_n = normalize(mix(wn, geo_n, 0.88));
	float is_wall = 1.0 - step(0.75, abs(flat_n.y));
	float horiz = abs(flat_n.x) > abs(flat_n.z) ? wp.z : wp.x;

	// Sleek modern coastal skyscraper architectural facade: continuous horizontal floor spandrels + dark reflective ribbon glass + subtle vertical mullions!
	vec2 wall = vec2(horiz, wp.y);
	vec2 cell = wall / vec2(2.6, 3.8);
	vec2 f = fract(cell);
	vec2 id = floor(cell);
	vec2 px = max(fwidth(cell), vec2(0.004));
	float aa_far = smoothstep(0.22, 0.75, max(px.x, px.y));

	// Architectural stone pilaster every 4 bays (10.4m structural column) + crisp horizontal floor slab spandrel
	float bay_mod = fract(horiz / 10.4);
	float pier = 1.0 - smoothstep(0.06, 0.09, min(bay_mod, 1.0 - bay_mod));
	float mullion = 1.0 - smoothstep(0.035, 0.035 + px.x * 1.2, min(f.x, 1.0 - f.x));
	float glass_band = smoothstep(0.30, 0.34, f.y) * (1.0 - smoothstep(0.84, 0.88, f.y));
	float ribbon_win = glass_band * (1.0 - pier) * (1.0 - mullion * 0.88) * is_wall * (1.0 - aa_far * 0.45) * step(0.04, local_y);
	float slab_seam = 1.0 - smoothstep(0.03, 0.03 + px.y * 1.5, min(f.y, 1.0 - f.y));

	float floor_id = floor(wp.y / 3.8);
	float panel_var = hash21(vec2(id.x, floor_id) + floor(wp.xz * 0.03));
	float stone_var = hash21(vec2(floor(horiz / 5.2), floor_id));
	float base_ao = mix(0.80, 1.03, smoothstep(0.0, 0.20, local_y));

	vec3 stone_c = concrete_tint.rgb * (0.94 + 0.08 * stone_var) * base_ao;
	vec3 col = mix(stone_c, stone_c * 0.76, slab_seam * 0.65 * is_wall);
	col = mix(col, mix(trim_tint.rgb, stone_c * 0.55, 0.45), mullion * glass_band * (1.0 - pier) * is_wall);

	// Reflective architectural sky-tinted dark coastal curtain glass (nighttime warm office lights!)
	vec3 win_day = mix(vec3(0.07, 0.14, 0.22), vec3(0.16, 0.32, 0.46), 0.30 + 0.50 * f.y + 0.20 * panel_var);
	vec3 win_night = mix(vec3(0.04, 0.08, 0.14), vec3(0.96, 0.78, 0.50) * 0.88, step(0.46, panel_var));
	vec3 win_col = mix(win_day, win_night, night);
	col = mix(col, win_col, ribbon_win);

	vec3 roof_c = concrete_tint.rgb * 0.64 + vec3(0.04);
	ALBEDO = mix(roof_c, col, is_wall);
	ROUGHNESS = mix(0.82, 0.12, ribbon_win);
	METALLIC = mix(0.08, 0.45, ribbon_win);
	float win_em = ribbon_win * night * step(0.46, panel_var) * 0.92;
	EMISSION = mix(vec3(1.0, 0.78, 0.46), accent_tint.rgb, step(0.84, panel_var)) * win_em;
	NORMAL = normalize((VIEW_MATRIX * vec4(flat_n, 0.0)).xyz);
}
