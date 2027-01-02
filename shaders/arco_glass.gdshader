shader_type spatial;
render_mode cull_back;

uniform vec4 glass_tint : source_color = vec4(0.14, 0.28, 0.42, 1.0);
uniform vec4 warm_tint : source_color = vec4(1.0, 0.72, 0.36, 1.0);
uniform vec4 cool_tint : source_color = vec4(0.32, 0.88, 1.0, 1.0);
uniform float night = 0.0;
uniform float dusk = 0.0;
uniform float storm = 0.0;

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
	// True planar architectural glass normal eliminates smooth-vertex concave "black hourglass" artifacts!
	vec3 _cr = cross(dFdx(wp), dFdy(wp));
	vec3 geo_n = dot(_cr, _cr) > 1e-10 ? normalize(_cr) : wn;
	if (dot(geo_n, wn) < 0.0) {
		geo_n = -geo_n;
	}
	vec3 flat_n = normalize(mix(wn, geo_n, 0.92));

	// World-space architectural curtain-wall grid (consistent floor height & vertical mullions across all towers)
	float horiz = abs(flat_n.x) > abs(flat_n.z) ? wp.z : wp.x;
	vec2 wall = vec2(horiz, wp.y);
	vec2 cell = wall / vec2(2.6, 3.6);
	vec2 f = fract(cell);
	vec2 id = floor(cell);
	vec2 px = max(fwidth(cell), vec2(0.004));

	// Analytical anti-aliased mullions & spandrel floor slabs
	vec2 edge = min(f, 1.0 - f);
	float mullion_x = 1.0 - smoothstep(0.045, 0.045 + px.x * 1.4, edge.x);
	float spandrel_y = 1.0 - smoothstep(0.11, 0.11 + px.y * 1.4, edge.y);
	float frame = clamp(max(mullion_x, spandrel_y), 0.0, 1.0);
	float aa_far = smoothstep(0.22, 0.72, max(px.x, px.y));
	float glass_mask = mix(1.0 - frame, 0.76, aa_far) * (1.0 - step(0.82, abs(flat_n.y)));

	// Subtle 1-step pseudo-interior room parallax + venetian blinds & penthouse variety
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - wp);
	float h_proj = abs(flat_n.x) > abs(flat_n.z) ? view_w.z : view_w.x;
	vec2 f_room = clamp(f - vec2(h_proj, view_w.y) * (0.20 * (1.0 - aa_far)), vec2(0.02), vec2(0.98));
	float room_seed = hash21(id + floor(wp.xz * 0.025));
	float floor_seed = hash21(vec2(id.y, floor((wp.x - wp.z) * 0.03)));
	float blinds_cut = mix(0.28, 0.78, hash21(id + 9.4));
	float blinds = mix(1.0, 0.74 + 0.12 * sin(f_room.y * 34.0), step(blinds_cut, f_room.y) * (1.0 - aa_far));
	float back_wall = smoothstep(0.08, 0.24, min(f_room.x, 1.0 - f_room.x)) * smoothstep(0.10, 0.88, f_room.y);
	float interior_grad = mix(0.32, 1.0, back_wall);
	float ceiling_bar = smoothstep(0.76, 0.89, f_room.y) * (1.0 - aa_far);

	// Crisp day/night architectural facade palette (deep coastal sapphire glass + titanium mullions)
	vec3 frame_col = vec3(0.075, 0.105, 0.145) * mix(1.0, 0.72, night);
	vec3 day_glass = mix(glass_tint.rgb * 0.36, glass_tint.rgb * 0.88, interior_grad * 0.65 + 0.25 * floor_seed) * blinds;
	vec3 night_glass = mix(vec3(0.035, 0.070, 0.125), vec3(0.080, 0.155, 0.235), interior_grad) * blinds;
	vec3 pane_base = mix(day_glass, night_glass, night);

	// Multi-temperature inhabited interiors: warm amber living rooms, cool cyan tech bays, penthouse rose-gold suites & bright boutique ground-floor storefronts
	float lit_chance = step(0.40, room_seed);
	float storefront = (1.0 - smoothstep(0.04, 0.16, local_y)) * 1.05;
	float lit_val = clamp(mix(lit_chance * (0.48 + 0.58 * hash21(id + 17.3)), 0.44, aa_far) + storefront, 0.0, 1.42);
	float tone_r = hash21(vec2(id.x * 0.5, id.y * 0.7 + 3.1));
	vec3 warm_c = warm_tint.rgb * vec3(1.24, 0.98, 0.76);
	vec3 cool_c = cool_tint.rgb * vec3(0.82, 1.10, 1.24);
	vec3 pent_c = vec3(1.16, 0.82, 0.96);
	vec3 room_col = mix(warm_c, cool_c, step(0.55, tone_r));
	if (local_y > 0.72 && tone_r > 0.84) {
		room_col = pent_c;
	}
	room_col = mix(room_col, warm_c * 1.12, clamp(storefront, 0.0, 0.75));
	room_col = mix(room_col, mix(warm_c, cool_c, 0.36), aa_far);
	float room_depth = (mix(0.58, 1.20, interior_grad) + ceiling_bar * 0.52) * blinds;
	vec3 night_em = glass_mask * night * lit_val * room_col * room_depth * 1.28;
	vec3 day_lobby_em = glass_mask * (1.0 - night) * (1.0 - smoothstep(0.03, 0.14, local_y)) * warm_c * 0.18;

	// Rich coastal sky reflection Fresnel sheen (harmonizes with daytime azure, molten sunset & moody coastal storm!)
	vec3 view_n = normalize((VIEW_MATRIX * vec4(flat_n, 0.0)).xyz);
	float fres = pow(1.0 - max(dot(view_n, VIEW), 0.0), 2.8);
	vec3 sky_col = mix(vec3(0.24, 0.50, 0.74), vec3(0.10, 0.28, 0.48), night);
	sky_col = mix(sky_col, vec3(0.72, 0.36, 0.24), dusk * 0.72);
	sky_col = mix(sky_col, vec3(0.14, 0.20, 0.28), storm * 0.68);
	vec3 sky_fres = sky_col * fres * glass_mask * 0.56;

	NORMAL = view_n;
	ALBEDO = mix(frame_col, pane_base, glass_mask);
	METALLIC = mix(0.38, 0.18, glass_mask);
	ROUGHNESS = mix(0.54, 0.12, glass_mask);
	SPECULAR = mix(0.38, 0.82, glass_mask);
	EMISSION = night_em + day_lobby_em + sky_fres;
}
