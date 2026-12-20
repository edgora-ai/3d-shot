shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D day_hdri : filter_linear, repeat_enable;
uniform sampler2D sunset_hdri : filter_linear, repeat_enable;
uniform float day = 1.0;
uniform float dusk = 0.2;
uniform float storm = 0.0;
uniform float aurora = 0.0;
uniform int map_id = 0;
uniform float atlas_half = 4164.0;
uniform float atlas_span = 8328.0;
uniform vec3 sun_dir = vec3(0.4, 0.4, -0.73);

varying vec3 world_pos;

float hash21(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// Organic FBM water surface height (zero regular grid tiling at any altitude!)
float water_fbm(vec2 p, float t, float detail_fade) {
	vec2 q1 = p * 0.095 + vec2(t * 0.18, -t * 0.12);
	vec2 q2 = p * 0.195 + vec2(-t * 0.24, t * 0.19);
	float h = vnoise(q1) * 0.50 + vnoise(q2) * 0.30;
	if (detail_fade > 0.02) {
		vec2 q3 = p * 0.48 + vec2(t * 0.45, t * 0.32);
		vec2 q4 = p * 1.15 + vec2(-t * 0.62, t * 0.51);
		h += (vnoise(q3) * 0.14 + vnoise(q4) * 0.06) * detail_fade;
	}
	return h;
}

float caustics(vec2 p, float t) {
	vec2 a = p * 0.58 + vec2(t * 0.35, -t * 0.24);
	vec2 b = p * 0.87 + vec2(-t * 0.28, t * 0.41);
	float c1 = abs(sin(a.x + sin(a.y * 1.35)) + cos(a.y + cos(a.x * 1.25)));
	float c2 = abs(sin(b.x - cos(b.y * 1.18)) + cos(b.y + sin(b.x * 1.42)));
	return pow(1.0 - clamp(min(c1, c2) * 0.55, 0.0, 1.0), 3.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
	float cam_dist = length(to_cam);
	vec3 view_w = to_cam / max(cam_dist, 0.001);

	float footprint = length(fwidth(p));
	float detail_fade = 1.0 - smoothstep(0.18, 2.4, footprint);
	float mid_fade = 1.0 - smoothstep(2.0, 18.0, footprint);

	float atlas_depth = world_pos.y - texture(atlas, clamp((p + atlas_half) / atlas_span, vec2(0.001), vec2(0.999))).r;
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	vec4 bg_view = INV_PROJECTION_MATRIX * ndc;
	bg_view.xyz /= bg_view.w;
	float view_depth = max(0.0, (-bg_view.z) - (-VERTEX.z));
	float water_depth = max(0.0, atlas_depth);
	float optical_depth = min(max(water_depth, 0.02) / max(view_w.y, 0.25), view_depth + 0.15);

	// Smooth organic non-tiling normal via finite difference on animated FBM waves
	float eps = mix(0.28, 1.35, 1.0 - detail_fade);
	float h0 = water_fbm(p, TIME * (1.0 + storm * 0.65), detail_fade);
	float hx = water_fbm(p + vec2(eps, 0.0), TIME * (1.0 + storm * 0.65), detail_fade);
	float hz = water_fbm(p + vec2(0.0, eps), TIME * (1.0 + storm * 0.65), detail_fade);
	float shore_calm = smoothstep(0.0, 1.8, water_depth);
	float slope_strength = (0.38 + 0.42 * shore_calm + 0.45 * storm) * (0.28 + 0.72 * mid_fade);
	vec3 world_n = normalize(vec3((h0 - hx) / eps * slope_strength, 1.0, (h0 - hz) / eps * slope_strength));

	// When viewed from UNDERWATER (looking up at Snell's window!), render shimmering backlit aqua canopy
	if (!FRONT_FACING) {
		float snell = smoothstep(0.18, 0.78, -view_w.y + h0 * 0.18);
		float rip = caustics(p * 0.35, TIME * 1.15);
		vec3 under_ceil = mix(vec3(0.02, 0.16, 0.26), vec3(0.28, 0.85, 0.94), snell * (0.3 + 0.7 * day));
		under_ceil += vec3(0.45, 0.95, 1.0) * rip * snell * 0.45 * (0.25 + 0.75 * day);
		ALBEDO = vec3(0.0);
		EMISSION = under_ceil;
		ROUGHNESS = 0.2;
	} else {
		// Safe screen-space seabed refraction
		float refract_amt = clamp(water_depth * 0.007, 0.0, 0.020) * (1.0 - smoothstep(14.0, 52.0, cam_dist));
		vec2 refract_uv = clamp(SCREEN_UV + world_n.xz * refract_amt, vec2(0.002), vec2(0.998));
		float ref_raw_depth = texture(depth_tex, refract_uv).r;
		vec4 ref_ndc = vec4(refract_uv * 2.0 - 1.0, ref_raw_depth, 1.0);
		vec4 ref_view = INV_PROJECTION_MATRIX * ref_ndc;
		ref_view.xyz /= ref_view.w;
		if ((-ref_view.z) < (-VERTEX.z)) {
			refract_uv = SCREEN_UV;
		}
		vec3 seabed = texture(screen_tex, refract_uv).rgb;

		// Dancing sunlit caustics on shallow golden-sand seabed (vivid Maldives/Tidefall sparkle!)
		float caustic_mask = exp(-water_depth * 0.18) * smoothstep(0.04, 0.55, water_depth) * (0.25 + 0.75 * detail_fade) * day;
		seabed += vec3(0.72, 1.12, 1.02) * caustics(p + world_n.xz * 1.45, TIME * 1.05) * caustic_mask * 0.85;

		// Luminous Jewel Pacific Ocean palette: crystal jade-turquoise shallows -> translucent cerulean -> deep cobalt sapphire!
		vec3 shallow_col = mix(vec3(0.012, 0.085, 0.125), vec3(0.022, 0.365, 0.395), day);
		vec3 lagoon_col  = mix(vec3(0.008, 0.048, 0.115), vec3(0.012, 0.175, 0.315), day);
		vec3 deep_col    = mix(vec3(0.004, 0.018, 0.062), vec3(0.007, 0.055, 0.165), day);
		if (map_id == 1) {
			// Map 1 (赤沙古国): Shimmering Emerald Oasis & Sunlit Golden-Teal Mirage Sea!
			shallow_col = mix(vec3(0.020, 0.110, 0.095), vec3(0.055, 0.420, 0.320), day);
			lagoon_col  = mix(vec3(0.012, 0.068, 0.085), vec3(0.025, 0.235, 0.245), day);
			deep_col    = mix(vec3(0.008, 0.032, 0.058), vec3(0.014, 0.095, 0.145), day);
		} else if (map_id == 2) {
			// Map 2 (霜渊极境): Deep Glacial Fjord Cobalt & Icy Cyan Shallows!
			shallow_col = mix(vec3(0.030, 0.135, 0.210), vec3(0.110, 0.440, 0.580), day);
			lagoon_col  = mix(vec3(0.010, 0.058, 0.145), vec3(0.025, 0.165, 0.355), day);
			deep_col    = mix(vec3(0.004, 0.016, 0.058), vec3(0.008, 0.045, 0.155), day);
		}
		shallow_col = mix(shallow_col, vec3(0.14, 0.24, 0.28), dusk * 0.42);
		deep_col    = mix(deep_col, vec3(0.05, 0.068, 0.155), dusk * 0.48);

		// Organic reef shoal & sandbar color variation in coastal shallows
		float reef = vnoise(p * 0.042) * 0.62 + vnoise(p * 0.135) * 0.38;
		vec3 water_tint = mix(shallow_col, lagoon_col, smoothstep(0.8, 5.2, water_depth));
		water_tint = mix(water_tint, deep_col, smoothstep(4.6, 17.5, water_depth));
		water_tint *= mix(0.82, 1.18, reef * smoothstep(15.0, 1.2, water_depth));

		// Backlit turquoise wave-crest subsurface scattering + crisp sparkling sun-glint diamond path!
		vec3 sdir = normalize(sun_dir);
		float sss = pow(max(0.0, dot(view_w, -sdir + world_n * 0.48)), 2.8) * smoothstep(0.42, 0.84, h0);
		vec3 sss_col = mix(vec3(0.02, 0.18, 0.22), vec3(0.05, 0.44, 0.42), day) * sss * (0.28 + 0.72 * day);
		vec3 half_v = normalize(sdir + view_w);
		float sparkle = pow(max(0.0, dot(world_n, half_v)), 260.0) * (1.0 - storm * 0.85) * day;
		float glitter = pow(max(0.0, dot(world_n, half_v)), 48.0) * (1.0 - storm * 0.85) * day * 0.18;
		sss_col += mix(vec3(1.25, 1.04, 0.78), vec3(1.55, 0.76, 0.38), dusk) * (sparkle * 1.15 + glitter);

		// Beer-Lambert optical transmission: crystal-clear turquoise tint over sunlit sand shallows!
		float transmittance = exp(-optical_depth * 0.28) * smoothstep(32.0, 4.5, water_depth);
		vec3 aqua_filter = mix(vec3(0.96, 1.00, 0.98), vec3(0.24, 0.88, 0.92), clamp(water_depth * 0.26, 0.0, 1.0));
		vec3 underwater_rgb = mix(water_tint + sss_col, seabed * aqua_filter + sss_col * 0.55, transmittance);

		// Calibrated Schlick Fresnel (preserves jewel turquoise/cobalt color without milky grey double-reflection washout!)
		float ndotv = max(dot(world_n, view_w), 0.0);
		float fresnel = 0.025 + 0.86 * pow(1.0 - ndotv, 4.8);
		vec3 refl_d = normalize(reflect(-view_w, world_n));
		refl_d.y = max(0.015, refl_d.y);
		vec2 sky_uv = vec2(fract(atan(refl_d.x, -refl_d.z) / 6.2831853 + 0.5 + TIME * 0.00055), acos(clamp(refl_d.y, -1.0, 1.0)) / 3.14159265);
		vec3 refl_night = mix(vec3(0.025, 0.055, 0.13), vec3(0.006, 0.014, 0.042), pow(refl_d.y, 0.5));
		vec3 sky_refl = refl_night;
		if (day > 0.005) {
			vec3 refl_day = texture(day_hdri, sky_uv).rgb * vec3(0.46, 0.56, 0.68);
			sky_refl = mix(sky_refl, refl_day, day);
		}
		if (dusk > 0.005) {
			vec3 refl_set = texture(sunset_hdri, sky_uv).rgb * vec3(0.88, 0.62, 0.44);
			sky_refl = mix(sky_refl, refl_set, dusk * 0.90);
		}
		sky_refl = mix(sky_refl, vec3(0.11, 0.15, 0.21) * (0.25 + 0.75 * day), storm * 0.80);
		if (aurora > 0.01) {
			float au_wave = sin(refl_d.x * 7.2 + TIME * 0.48 + sin(refl_d.z * 4.5) * 1.4);
			float au_band = smoothstep(0.12, 0.92, au_wave * 0.5 + 0.5) * smoothstep(0.01, 0.34, refl_d.y);
			vec3 au_col = mix(vec3(0.14, 0.96, 0.78), vec3(0.68, 0.28, 1.05), smoothstep(-0.35, 0.45, sin(refl_d.z * 5.0 - TIME * 0.32)));
			sky_refl += au_col * au_band * aurora * (0.38 + 0.78 * (1.0 - day));
		}
		underwater_rgb = mix(underwater_rgb, sky_refl, fresnel * (0.44 + aurora * 0.22));

		// Multi-ribbon lacy coastal surf foam (lapping shore swash + double rolling surf crests + piling/boat contact foam!)
		float foam_tex = vnoise(p * 0.68 + vec2(TIME * 0.14, -TIME * 0.10)) * 0.56 + vnoise(p * 2.15 - TIME * 0.24) * 0.44;
		float lace = smoothstep(0.28, 0.72, foam_tex);
		float edge_width = clamp(fwidth(water_depth) * 0.65, 0.05, 0.55);
		float shore_swash = 0.28 * sin(TIME * 1.45 + foam_tex * 4.0);
		float shore_foam = 1.0 - smoothstep(0.04, 0.48 + edge_width + foam_tex * 0.46 + shore_swash, water_depth);
		// Contact foam ring around pier pilings & boat hulls via screen-space depth intersection!
		float contact_foam = (1.0 - smoothstep(0.02, 0.52 + foam_tex * 0.34, view_depth)) * smoothstep(0.20, 1.1, water_depth) * lace;
		float surf_w1 = sin(water_depth * 3.4 - TIME * 2.15 + foam_tex * 3.4);
		float surf_band1 = smoothstep(0.52, 0.90, surf_w1) * (1.0 - smoothstep(0.25, 3.85, water_depth)) * smoothstep(0.08, 0.35, water_depth);
		float surf_w2 = sin(water_depth * 2.1 - TIME * 1.65 + foam_tex * 2.6 + 1.8);
		float surf_band2 = smoothstep(0.66, 0.95, surf_w2) * (1.0 - smoothstep(1.2, 5.6, water_depth)) * smoothstep(0.55, 1.4, water_depth);
		float foam = clamp(shore_foam * 0.96 + surf_band1 * 0.82 * lace + surf_band2 * 0.55 * lace + contact_foam * 0.78, 0.0, 1.0);

		vec3 foam_col = mix(vec3(0.26, 0.38, 0.52), vec3(0.98, 0.99, 1.0), day);
		foam_col = mix(foam_col, vec3(1.06, 0.86, 0.74), dusk * 0.5);

		NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
		METALLIC = 0.0;
		ROUGHNESS = mix(0.065, 0.78, foam);
		SPECULAR = mix(0.54, 0.18, foam);

		ALBEDO = mix(water_tint * 0.55, foam_col, foam);
		EMISSION = mix(underwater_rgb * (1.0 - fresnel * 0.42), vec3(0.0), foam * 0.88);
	}
}
