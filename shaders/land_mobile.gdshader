shader_type spatial;
// Mobile / OpenGL ES 3.0 optimized terrain shader (<= 8 custom samplers so total <= 16 GLES3 hardware limit!)
// Preserves all 3 maps, meadows, cliffs, beaches, caustics, snow, highways, city plazas & night neon reflections.

uniform float night = 0.0;
uniform float wetness = 0.0;
uniform float dusk = 0.0;
uniform float dawn = 0.0;
uniform float aurora = 0.0;
uniform int map_id = 0;
uniform float shade_half = 4162.0;
uniform float shade_span = 8324.0;
uniform sampler2D shade_map : filter_linear_mipmap, repeat_disable;

uniform sampler2D grass_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_diff : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 pos;
varying vec3 norm;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.11369, 0.13787, 0.10991));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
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

vec3 sample_dual_rgb(sampler2D tex, vec2 p, float s1, float s2) {
	vec2 uv1 = p * s1;
	vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (p * s2) + vec2(3.7, 1.9);
	return mix(texture(tex, uv1).rgb, texture(tex, uv2).rgb, 0.44);
}

vec3 sample_triplanar_rgb(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = abs(wn);
	w = w * w * w;
	w /= max(w.x + w.y + w.z, 0.001);
	return texture(tex, wp.yz * sc).rgb * w.x
		+ texture(tex, wp.xz * sc).rgb * w.y
		+ texture(tex, wp.xy * sc).rgb * w.z;
}

void vertex() {
	pos = VERTEX;
	norm = NORMAL;
}

void fragment() {
	vec2 p = pos.xz;
	vec3 wn = normalize(norm);
	float footprint = length(fwidth(p));
	float bump_fade = 1.0 - smoothstep(0.16, 0.78, footprint);
	bool near_detail = bump_fade > 0.05;
	float dual_w = 1.0 - smoothstep(0.22, 0.50, footprint);

	float macro = 0.58 * vnoise(p * 0.018) + 0.42 * vnoise(p * 0.062);
	float cloud_sh = vnoise(p * 0.0055 + vec2(TIME * 0.004, TIME * 0.0015));
	float sun_dapple = 0.86 + 0.14 * smoothstep(0.30, 0.70, cloud_sh);

	// 1. Leafy Grass Meadow
	float grass_mask = smoothstep(0.60, 0.78, wn.y + (macro - 0.5) * 0.14);
	vec3 g_alb = vec3(0.0);
	float g_rough = 0.86;
	vec2 g_n = vec2(0.0);
	if (grass_mask > 0.005) {
		vec3 far_g = textureLod(grass_diff, p * 0.042, 2.5).rgb;
		vec3 raw_g = dual_w > 0.02 ? mix(far_g, sample_dual_rgb(grass_diff, p, 0.16, 0.042), dual_w) : far_g;
		if (near_detail) {
			g_n = textureLod(grass_nor, p * 0.16, 0.5).rg * 2.0 - 1.0;
		}
		float g_lum = dot(raw_g, vec3(0.299, 0.587, 0.114));
		float leaf_detail = clamp((g_lum - 0.08) * 2.25, 0.0, 1.0);
		float micro_meadow = vnoise(p * 0.24);
		float tuft_n = vnoise(p * 0.52);
		float patch_n = vnoise(p * 0.088 + vec2(-3.1, 5.4));
		float far_hills = smoothstep(0.08, 0.55, footprint);
		float ridge_patch = vnoise(p * 0.0095 + vec2(4.2, -2.7));
		vec3 deep_moss = vec3(0.028, 0.106, 0.042);
		vec3 coastal_emerald = vec3(0.062, 0.188, 0.062);
		vec3 sunlit_clover = vec3(0.132, 0.258, 0.070);
		vec3 dry_meadow = vec3(0.168, 0.214, 0.078);
		vec3 far_pine_grove = vec3(0.034, 0.124, 0.058);
		g_alb = mix(deep_moss, mix(coastal_emerald, sunlit_clover, smoothstep(0.22, 0.82, macro)), 0.26 + 0.74 * leaf_detail);
		g_alb = mix(g_alb, dry_meadow, smoothstep(0.54, 0.88, patch_n) * 0.34);
		g_alb = mix(g_alb, g_alb * vec3(1.14, 1.10, 0.86), smoothstep(0.48, 0.90, micro_meadow) * 0.36);
		g_alb *= mix(0.86, 1.12, tuft_n);
		g_alb = mix(raw_g * vec3(0.32, 0.56, 0.24), g_alb, 0.62);
		// Mid-slope exposed limestone/scree breakup eliminates flat plastic green hills on GLES3!
		float scree_m = (1.0 - smoothstep(0.68, 0.90, wn.y)) * smoothstep(0.36, 0.76, patch_n) * (map_id == 0 ? 1.0 : 0.0);
		g_alb = mix(g_alb, vec3(0.185, 0.195, 0.178) * mix(0.82, 1.14, tuft_n), scree_m * 0.58);
		// Distant mountain evergreen forest canopy mottling + alpine ridge crags (zero extra samplers!)
		float canopy_macro = vnoise(p * 0.022 + vec2(1.7, -3.4));
		float canopy_pat = canopy_macro * 0.62 + vnoise(p * 0.068) * 0.38;
		float forest_band = smoothstep(8.0, 28.0, pos.y) * (1.0 - smoothstep(118.0, 154.0, pos.y)) * (map_id == 0 ? 1.0 : 0.0);
		vec3 deep_pine = vec3(0.012, 0.062, 0.036);
		vec3 sunlit_grove = vec3(0.118, 0.228, 0.066);
		vec3 far_forest = mix(deep_pine, sunlit_grove, smoothstep(0.28, 0.74, canopy_pat));
		float far_crag = (1.0 - smoothstep(0.76, 0.94, wn.y)) * smoothstep(0.32, 0.68, ridge_patch) * (map_id == 0 ? 1.0 : 0.0);
		vec3 far_mix = mix(far_pine_grove, coastal_emerald * 1.18, smoothstep(0.22, 0.76, ridge_patch));
		far_mix = mix(far_mix, far_forest, forest_band * 0.86);
		far_mix = mix(far_mix, vec3(0.265, 0.278, 0.262) * mix(0.80, 1.16, canopy_pat), far_crag * 0.72);
		g_alb = mix(g_alb, far_mix, far_hills * 0.78);
		g_rough = mix(0.88, 0.74, max(scree_m, far_crag * far_hills));
		// Zero-extra-sampler procedural micro- & macro-relief normal so sunlight sculpts hillsides cleanly at all distances
		if (!near_detail) {
			float mn_dx = vnoise(p * 0.024 + vec2(0.45, 0.0)) - canopy_macro;
			float mn_dz = vnoise(p * 0.024 + vec2(0.0, 0.45)) - canopy_macro;
			vec2 micro_n = vec2(vnoise(p * 0.36 + vec2(0.4, 0.0)) - tuft_n, vnoise(p * 0.36 + vec2(0.0, 0.4)) - tuft_n) * 0.85;
			g_n = mix(micro_n, vec2(mn_dx, mn_dz) * 1.45, smoothstep(0.20, 1.20, footprint));
		}

		float autumn = 1.0 - smoothstep(370.0, 760.0, length(p - vec2(-840.0, 394.0)) + macro * 120.0);
		g_alb = mix(g_alb, g_alb * vec3(2.05, 0.78, 0.32), autumn * 0.86);
		if (map_id == 1) {
			float dune_rip = sin(p.x * 0.42 + p.y * 0.24 + macro * 4.2) * 0.5 + 0.5;
			vec3 dune_gold = mix(vec3(0.56, 0.36, 0.16), vec3(0.76, 0.54, 0.28), 0.30 + 0.50 * leaf_detail + 0.20 * dune_rip);
			vec3 desert_col = mix(dune_gold, vec3(0.52, 0.23, 0.11), smoothstep(0.32, 0.78, macro));
			float oasis = 1.0 - smoothstep(4.2, 13.5, pos.y + (macro - 0.5) * 3.0);
			g_alb = mix(desert_col, vec3(0.11, 0.25, 0.09), oasis * 0.78);
		} else if (map_id == 2) {
			float drift = sin(p.x * 0.28 + p.y * 0.16 + macro * 3.8) * 0.5 + 0.5;
			vec3 arctic_snow = mix(vec3(0.76, 0.85, 0.94), vec3(0.95, 0.98, 1.0), 0.35 + 0.45 * leaf_detail + 0.20 * drift);
			g_alb = mix(vec3(0.18, 0.26, 0.24), arctic_snow, smoothstep(0.18, 0.62, macro + 0.32));
		}
	}

	float mesa_main = 1.0 - smoothstep(460.0, 820.0, length(p - vec2(1160.0, 990.0)) + macro * 140.0);
	float mesa_sw = 1.0 - smoothstep(540.0, 920.0, length(p - vec2(-2680.0, 2340.0)) + macro * 160.0);
	float mesa = map_id == 1 ? 1.0 : max(mesa_main, mesa_sw);
	if (grass_mask > 0.005 && mesa > 0.005 && map_id == 0) {
		vec3 canyon_dust = mix(vec3(0.42, 0.19, 0.095), vec3(0.60, 0.34, 0.16), smoothstep(0.22, 0.82, macro));
		g_alb = mix(g_alb, canyon_dust, mesa * 0.92);
	}

	// 2. Coastal Granite & Basalt Sea-Cliffs
	vec3 c_alb = vec3(0.0);
	float c_rough = 0.84;
	vec2 c_n = vec2(0.0);
	if (grass_mask < 0.995) {
		vec2 far_c_uv = wn.y < 0.58 ? vec2(pos.x + pos.z, pos.y) * 0.056 : p * 0.064;
		vec3 far_c = textureLod(cliff_diff, far_c_uv, 2.2).rgb;
		vec3 raw_c = dual_w > 0.02 ? mix(far_c, textureLod(cliff_diff, far_c_uv * 1.28, 0.6).rgb, dual_w) : far_c;
		float c_lum = dot(raw_c, vec3(0.299, 0.587, 0.114));
		vec3 cool_granite = mix(vec3(0.052, 0.064, 0.078), vec3(0.225, 0.242, 0.258), clamp((c_lum - 0.08) * 1.95, 0.0, 1.0));
		c_alb = mix(cool_granite, raw_c * vec3(0.36, 0.40, 0.44), 0.28);
		if (near_detail) {
			c_n = textureLod(cliff_nor, far_c_uv * 1.2, 0.5).rg * 2.0 - 1.0;
		}
		float strata = 0.76 + 0.24 * sin(pos.y * 0.38 + macro * 5.2);
		c_alb *= strata;
		float alpine_frost = smoothstep(128.0, 185.0, pos.y + (macro - 0.5) * 24.0) * (1.0 - mesa);
		if (alpine_frost > 0.01 && map_id == 0) {
			float frost_ledge = smoothstep(0.42, 0.82, wn.y + (macro - 0.45) * 0.35);
			c_alb = mix(c_alb, mix(c_alb * 1.15, vec3(0.68, 0.82, 0.94), frost_ledge * 0.68), alpine_frost * 0.86);
		}
		float cliff_moss = smoothstep(0.50, 0.80, wn.y) * smoothstep(0.26, 0.68, macro) * (1.0 - mesa) * (map_id == 0 ? 1.0 : 0.0);
		c_alb = mix(c_alb, vec3(0.036, 0.086, 0.028), cliff_moss * 0.68);
		if (map_id == 2) {
			float ice_vein = smoothstep(0.45, 0.85, wn.y + (macro - 0.5) * 0.35);
			c_alb = mix(c_alb * vec3(0.72, 0.84, 1.05), vec3(0.58, 0.78, 0.94), ice_vein * 0.72);
		}
		if (mesa > 0.005) {
			float band = sin(pos.y * 0.52 + macro * 2.8) * 0.5 + 0.5;
			vec3 red_rock = mix(vec3(0.38, 0.13, 0.065), mix(vec3(0.54, 0.29, 0.125), vec3(0.66, 0.46, 0.25), band), 0.35 + 0.65 * clamp((c_lum - 0.08) * 1.8, 0.0, 1.0));
			c_alb = mix(c_alb, red_rock * strata, mesa * 0.92);
		}
	}

	vec3 base = mix(c_alb, g_alb, grass_mask);
	if (dusk > 0.05) {
		float ridge_warm = smoothstep(0.45, 0.92, wn.y) * smoothstep(8.0, 75.0, pos.y);
		base *= mix(vec3(1.0), vec3(1.16, 0.96, 0.82), dusk * ridge_warm * 0.42);
	}
	float rough = mix(c_rough, g_rough, grass_mask);
	vec2 n_xy = mix(c_n * 0.95, g_n * 0.42, grass_mask);

	// 3. Beach Sand & Underwater Caustics
	float sand_mask = (map_id == 2 ? 0.0 : 1.0) * (1.0 - smoothstep(4.25, 6.15, pos.y + (macro - 0.5) * 1.35)) * smoothstep(0.62, 0.86, wn.y + (pos.y < 3.8 ? 0.38 : 0.0));
	if (sand_mask > 0.005) {
		vec3 raw_s = textureLod(sand_diff, p * 0.09, 1.2).rgb;
		float s_lum = dot(raw_s, vec3(0.299, 0.587, 0.114));
		vec3 golden_sand = mix(vec3(0.42, 0.36, 0.26), vec3(0.68, 0.61, 0.47), clamp(s_lum * 1.45, 0.0, 1.0));
		vec3 s_alb = mix(raw_s * 0.92, golden_sand, 0.72);
		float tide_wet = 1.0 - smoothstep(3.50, 4.95, pos.y + sin(p.x * 0.11 + p.y * 0.09) * 0.24);
		s_alb *= mix(vec3(1.02, 0.98, 0.90), vec3(0.58, 0.53, 0.45), tide_wet);
		float under = 1.0 - smoothstep(0.8, 3.6, pos.y);
		s_alb = mix(s_alb, s_alb * vec3(0.46, 0.84, 0.82), under * 0.72);
		base = mix(base, s_alb, sand_mask);
		rough = mix(rough, mix(0.78, 0.18, tide_wet), sand_mask);
	}
	vec3 caustic_em = vec3(0.0);
	if (pos.y < 3.65) {
		float w_depth = max(0.0, 3.65 - pos.y);
		float shallow = exp(-w_depth * 0.075);
		float caust = pow(0.5 + 0.5 * sin(p.x * 0.72 + TIME * 1.3 + sin(p.y * 0.65 - TIME * 0.9)), 3.0);
		caustic_em = vec3(0.28, 0.76, 0.88) * caust * shallow * smoothstep(0.22, 0.85, wn.y) * (1.0 - night * 0.72) * 0.82;
	}

	// 4. Alpine Snow
	float snow_low = map_id == 2 ? 12.0 : (map_id == 1 ? 999.0 : 144.0);
	float snow_high = map_id == 2 ? 36.0 : (map_id == 1 ? 1050.0 : 194.0);
	float snow_mask = smoothstep(snow_low, snow_high, pos.y + (macro - 0.5) * 44.0 + min(0.0, wn.y - 0.84) * 210.0);
	if (snow_mask > 0.005) {
		vec3 sn_alb = textureLod(snow_diff, p * 0.06, 1.5).rgb * 0.92;
		float steep_ice = 1.0 - smoothstep(0.68, 0.92, wn.y);
		sn_alb = mix(sn_alb, vec3(0.46, 0.68, 0.88), steep_ice * 0.46);
		vec3 alpenglow = mix(vec3(1.18, 0.82, 0.66), vec3(1.16, 0.80, 0.86), dawn);
		sn_alb *= mix(vec3(1.0), alpenglow, dusk * smoothstep(155.0, 235.0, pos.y) * 0.85);
		base = mix(base, sn_alb, snow_mask);
		rough = mix(rough, clamp(0.76 - steep_ice * 0.35, 0.16, 0.90), snow_mask);
	}

	// 5. Highways & City Plazas
	float dist = abs(UV.x);
	float arc = UV.y;
	float street = 0.0;
	float block = 0.0;
	vec2 city = p - vec2(780.0, -480.0);
	float city_max = max(abs(city.x), abs(city.y));
	float city_edge = (map_id == 0 ? 1.0 : 0.0) * (1.0 - smoothstep(296.0, 310.0, city_max));
	if (city_edge > 0.005) {
		vec2 axis = abs(mod(city + 55.0, 110.0) - 55.0);
		dist = min(axis.x, axis.y);
		block = max(axis.x, axis.y);
		arc = axis.x < axis.y ? city.y : city.x;
		street = city_edge;
		vec3 raw_plaza = textureLod(asphalt_diff, p * 0.10, 1.0).rgb;
		float pl_lum = dot(raw_plaza, vec3(0.299, 0.587, 0.114));
		vec3 cool_plaza = mix(vec3(pl_lum * 0.50, pl_lum * 0.54, pl_lum * 0.60), raw_plaza * 0.56, 0.35);
		base = mix(base, cool_plaza * mix(1.0, 0.36, night), city_edge);
		rough = mix(rough, mix(0.68, 0.34, night), city_edge);
	}

	float width = 6.6 + street * 3.0;
	float road_amt = 0.0;
	float city_puddle = 0.0;
	if ((UV2.x < 18.0 || street > 0.5) && dist < width + 3.4) {
		float aa = clamp(fwidth(dist), 0.018, 0.85);
		vec3 raw_a = textureLod(asphalt_diff, p * 0.14, 1.0).rgb;
		float a_lum = dot(raw_a, vec3(0.299, 0.587, 0.114));
		vec3 a_alb = mix(vec3(a_lum * 0.30, a_lum * 0.32, a_lum * 0.36), raw_a * 0.34, 0.32);
		if (map_id == 2) a_alb *= vec3(0.45, 0.56, 0.72);
		a_alb *= mix(1.0, 0.42, street * night);
		float dash = abs(fract(arc / 7.5) - 0.75);
		float dash_aa = clamp(fwidth(arc) / 14.0, 0.004, 0.25);
		float center_line = (1.0 - smoothstep(0.09, 0.09 + aa, dist)) * (1.0 - smoothstep(0.24 - dash_aa, 0.24 + dash_aa, dash));
		float edge_line = 1.0 - smoothstep(0.11, 0.11 + aa, abs(dist - width + 0.6));
		a_alb = mix(a_alb, vec3(0.66, 0.48, 0.14), center_line * 0.86);
		a_alb = mix(a_alb, vec3(0.58, 0.63, 0.68), edge_line * 0.80);
		float lane_mask = 1.0 - smoothstep(width - 0.04, width + aa, dist);
		base = mix(base, a_alb, lane_mask);
		float puddle = smoothstep(0.47, 0.71, macro);
		city_puddle = puddle * lane_mask;
		rough = mix(rough, mix(0.66, mix(0.54, 0.24, puddle), night), lane_mask);
		road_amt = lane_mask;
	}

	vec3 em = caustic_em;
	if (street > 0.5 && night > 0.01) {
		vec2 lamp = vec2(dist, block) - vec2(11.5);
		float lamp_d2 = dot(lamp, lamp);
		vec3 lamp_glow = exp(-lamp_d2 * 0.022) * vec3(0.26, 0.18, 0.09);
		vec3 city_bounce = vec3(0.036, 0.062, 0.100);
		em += night * (lamp_glow + city_bounce);
	}

	float canopy_shade = texture(shade_map, (p + shade_half) / shade_span).r;
	float mid_relief = max(bump_fade, mix(0.30, 0.46, smoothstep(0.25, 1.40, footprint)) * (1.0 - smoothstep(3.2, 8.5, footprint)));
	vec3 bump_w = normalize(wn + vec3(n_xy.x, 0.0, n_xy.y) * mid_relief);
	NORMAL = normalize((VIEW_MATRIX * vec4(bump_w, 0.0)).xyz);
	if (aurora > 0.01) {
		float au_shimmer = 0.5 + 0.5 * sin(p.x * 0.016 + p.y * 0.012 + TIME * 0.45);
		em += mix(vec3(0.08, 0.48, 0.42), vec3(0.32, 0.14, 0.56), au_shimmer) * aurora * (snow_mask * 0.28 + road_amt * night * 0.34);
	}
	float hard_surf = clamp(1.0 - grass_mask * 0.88 + road_amt, 0.0, 1.0) * (1.0 - snow_mask);
	vec3 wet_base = base * mix(1.0, 0.74, wetness * (1.0 - snow_mask * 0.85));
	float slope_ao = mix(0.78, 1.0, smoothstep(0.42, 0.90, wn.y));
	ALBEDO = wet_base * sun_dapple * mix(vec3(1.0), vec3(0.55, 0.65, 0.76), canopy_shade * 0.78);
	AO = clamp(mix(0.92, 0.50, canopy_shade) * slope_ao, 0.18, 1.0);
	ROUGHNESS = clamp(mix(rough, 0.24, wetness * hard_surf), 0.08, 0.96);
	METALLIC = 0.0;
	SPECULAR = mix(0.36, 0.62, max(sand_mask, road_amt * night * city_puddle));
	EMISSION = em;
}
