shader_type spatial;

uniform float night = 0.0;
uniform float wetness = 0.0;
uniform float dusk = 0.0;
uniform float dawn = 0.0;
uniform float aurora = 0.0;
uniform int map_id = 0;
uniform float shade_half = 4162.0;
uniform float shade_span = 8324.0;
uniform sampler2D shade_map : filter_linear_mipmap, repeat_disable;

// Genuine 1K Poly Haven CC0 photogrammetry PBR terrain texture sets (Diffuse + Normal_GL + ARM [AO, Roughness, Metallic])
uniform sampler2D grass_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D cliff_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D sand_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D asphalt_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D snow_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap_anisotropic, repeat_enable;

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

// Crisp cellular Voronoi caustics filament ridge for underwater seabed
float voronoi_caustic(vec2 p, float t) {
	vec2 g = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float h = hash21(g + o);
			vec2 pt = o + 0.5 + 0.36 * vec2(sin(t * 0.95 + h * 6.283), cos(t * 0.82 + h * 9.42));
			float d = length(pt - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return pow(1.0 - smoothstep(0.0, 0.34, d2 - d1), 2.4);
}

// Dual-scale rotated anti-tiling sampler (zero visible tiling from 2m or 800m!)
vec3 sample_dual_rgb(sampler2D tex, vec2 p, float s1, float s2) {
	vec2 uv1 = p * s1;
	vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (p * s2) + vec2(3.7, 1.9);
	return mix(texture(tex, uv1).rgb, texture(tex, uv2).rgb, 0.44);
}

vec3 sample_triplanar_rgb(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = abs(wn);
	w = pow(w, vec3(4.0));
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
	float bump_fade = 1.0 - smoothstep(0.16, 0.88, footprint);
	bool near_detail = bump_fade > 0.04;
	float dual_w = 1.0 - smoothstep(0.24, 0.54, footprint);

	float macro = 0.58 * vnoise(p * 0.018) + 0.42 * vnoise(p * 0.062);
	float cloud_sh = vnoise(p * 0.0055 + vec2(TIME * 0.004, TIME * 0.0015));
	float sun_dapple = 0.86 + 0.14 * smoothstep(0.30, 0.70, cloud_sh);

	// 1. REAL Photogrammetry Leafy Grass Meadow (lush Tidefall/BotW sunlit emerald — rolling hills up to 38° stay green, ZERO grey mud!)
	float grass_mask = smoothstep(0.60, 0.78, wn.y + (macro - 0.5) * 0.14);
	vec3 g_alb = vec3(0.0);
	vec3 g_arm = vec3(0.9, 0.86, 0.0);
	vec3 g_n = vec3(0.0, 0.0, 1.0);
	if (grass_mask > 0.005) {
		vec3 far_g = textureLod(grass_diff, p * 0.042, 2.5).rgb;
		vec3 raw_g = dual_w > 0.02 ? mix(far_g, sample_dual_rgb(grass_diff, p, 0.16, 0.042), dual_w) : far_g;
		if (near_detail) {
			g_arm = textureLod(grass_arm, p * 0.16, 0.5).rgb;
			g_n = textureLod(grass_nor, p * 0.16, 0.5).rgb * 2.0 - 1.0;
		}
		float g_lum = dot(raw_g, vec3(0.299, 0.587, 0.114));
		float leaf_detail = clamp((g_lum - 0.08) * 2.25, 0.0, 1.0);
		float micro_meadow = vnoise(p * 0.24);
		float far_hills = smoothstep(0.08, 0.55, footprint);
		float ridge_patch = vnoise(p * 0.0095 + vec2(4.2, -2.7));
		// Harmonized sunlit Pacific meadow emerald (cooler blue-green balance matching botanical canopies, ZERO grey-olive washout!)
		vec3 deep_moss       = vec3(0.032, 0.114, 0.044);
		vec3 coastal_emerald = vec3(0.064, 0.194, 0.064);
		vec3 sunlit_clover   = vec3(0.118, 0.252, 0.074);
		vec3 far_pine_grove  = vec3(0.038, 0.132, 0.062);
		g_alb = mix(deep_moss, mix(coastal_emerald, sunlit_clover, smoothstep(0.22, 0.82, macro)), 0.30 + 0.70 * leaf_detail);
		g_alb = mix(g_alb, g_alb * vec3(1.10, 1.08, 0.90), smoothstep(0.55, 0.92, micro_meadow) * 0.32);
		g_alb = mix(raw_g * vec3(0.32, 0.56, 0.24), g_alb, 0.58);
		// Give distant hillsides rich BotW/Tidefall dappled grove-meadow-outcrop texture instead of smooth plastic slopes!
		float far_micro = vnoise(p * 0.095 + vec2(-1.8, 3.1)) * 0.6 + vnoise(p * 0.032) * 0.4;
		vec3 far_mix = mix(far_pine_grove, coastal_emerald * 1.16, smoothstep(0.24, 0.78, ridge_patch));
		far_mix = mix(far_mix * 0.80, far_mix * 1.14, far_micro);
		float sun_meadow = smoothstep(0.66, 0.92, ridge_patch * 0.6 + far_micro * 0.4);
		far_mix = mix(far_mix, vec3(0.148, 0.248, 0.064), sun_meadow * 0.42);
		g_alb = mix(g_alb, far_mix, far_hills * 0.66);

		// Autumn maple valley tint (rich luminous crimson-amber carpet)
		float autumn = 1.0 - smoothstep(370.0, 760.0, length(p - vec2(-840.0, 394.0)) + macro * 120.0);
		g_alb = mix(g_alb, g_alb * vec3(2.05, 0.78, 0.32), autumn * 0.86);
		if (map_id == 1) {
			// Map 1 (赤沙古国): Sun-baked golden Sahara dunes, rippling ochre desert floor & oasis emerald fringes!
			float dune_rip = sin(p.x * 0.42 + p.y * 0.24 + macro * 4.2) * 0.5 + 0.5;
			vec3 dune_gold = mix(vec3(0.56, 0.36, 0.16), vec3(0.76, 0.54, 0.28), 0.30 + 0.50 * leaf_detail + 0.20 * dune_rip);
			vec3 red_dune = vec3(0.52, 0.23, 0.11);
			vec3 desert_col = mix(dune_gold, red_dune, smoothstep(0.32, 0.78, macro));
			float oasis = 1.0 - smoothstep(4.2, 13.5, pos.y + (macro - 0.5) * 3.0);
			g_alb = mix(desert_col, vec3(0.11, 0.25, 0.09), oasis * 0.78);
		} else if (map_id == 2) {
			// Map 2 (霜渊极境): Crisp Arctic snow blanket, wind-swept sastrugi & frosted tundra lichen!
			float drift = sin(p.x * 0.28 + p.y * 0.16 + macro * 3.8) * 0.5 + 0.5;
			vec3 tundra = vec3(0.18, 0.26, 0.24);
			vec3 arctic_snow = mix(vec3(0.76, 0.85, 0.94), vec3(0.95, 0.98, 1.0), 0.35 + 0.45 * leaf_detail + 0.20 * drift);
			g_alb = mix(tundra, arctic_snow, smoothstep(0.18, 0.62, macro + 0.32));
		}
	}

	// Red-rock canyon mesa tint (always active on Map 1 Desert, Red-Rock Canyon 赤霞台, and SW Crimson Canyon outer isle!)
	float mesa_main = 1.0 - smoothstep(460.0, 820.0, length(p - vec2(1160.0, 990.0)) + macro * 140.0);
	float mesa_sw = 1.0 - smoothstep(540.0, 920.0, length(p - vec2(-2680.0, 2340.0)) + macro * 160.0);
	float mesa = map_id == 1 ? 1.0 : max(mesa_main, mesa_sw);
	if (grass_mask > 0.005 && mesa > 0.005 && map_id == 0) {
		float dust_n = vnoise(p * 0.085 + vec2(1.4, -2.3));
		vec3 canyon_dust = mix(vec3(0.42, 0.19, 0.095), vec3(0.60, 0.34, 0.16), smoothstep(0.22, 0.82, macro * 0.65 + dust_n * 0.35));
		vec3 dry_scrub = vec3(0.34, 0.24, 0.11);
		vec3 mesa_floor = mix(canyon_dust, dry_scrub, smoothstep(0.62, 0.90, dust_n) * 0.38);
		g_alb = mix(g_alb, mesa_floor, mesa * 0.94);
	}

	// 2. REAL Photogrammetry Cool Weathered Coastal Granite & Basalt Sea-Cliffs (ZERO chocolate mud look!)
	vec3 c_alb = vec3(0.0);
	vec3 c_arm = vec3(0.88, 0.84, 0.0);
	vec3 c_n = vec3(0.0, 0.0, 1.0);
	if (grass_mask < 0.995) {
		vec2 far_c_uv = wn.y < 0.58 ? vec2(pos.x + pos.z, pos.y) * 0.056 : p * 0.064;
		vec3 far_c = textureLod(cliff_diff, far_c_uv, 2.2).rgb;
		vec3 raw_c = dual_w > 0.02 ? mix(far_c, sample_triplanar_rgb(cliff_diff, pos, wn, 0.072), dual_w) : far_c;
		float c_lum = dot(raw_c, vec3(0.299, 0.587, 0.114));
		// Cool coastal granite/slate desaturation preserving 100% real rock fissures & crevices!
		vec3 cool_granite = mix(vec3(0.052, 0.064, 0.078), vec3(0.225, 0.242, 0.258), clamp((c_lum - 0.08) * 1.95, 0.0, 1.0));
		c_alb = mix(cool_granite, raw_c * vec3(0.36, 0.40, 0.44), 0.28);
		if (near_detail) {
			if (wn.y < 0.72) {
				c_arm = sample_triplanar_rgb(cliff_arm, pos, wn, 0.072);
				c_n = sample_triplanar_rgb(cliff_nor, pos, wn, 0.072) * 2.0 - 1.0;
			} else {
				c_arm = textureLod(cliff_arm, p * 0.072, 0.5).rgb;
				c_n = textureLod(cliff_nor, p * 0.072, 0.5).rgb * 2.0 - 1.0;
			}
		}
		// Crisp volcanic strata & lush emerald moss streaks clinging to upper cliff ledges
		float strata = 0.76 + 0.24 * sin(pos.y * 0.38 + macro * 5.2);
		c_alb *= strata;
		float alpine_frost = smoothstep(128.0, 185.0, pos.y + (macro - 0.5) * 24.0) * (1.0 - mesa);
		if (alpine_frost > 0.01 && map_id == 0) {
			float frost_ledge = smoothstep(0.42, 0.82, wn.y + (macro - 0.45) * 0.35);
			vec3 alpine_slate = mix(vec3(0.08, 0.11, 0.15), vec3(0.24, 0.29, 0.36), clamp((c_lum - 0.08) * 1.9, 0.0, 1.0)) * strata;
			c_alb = mix(c_alb, mix(alpine_slate, vec3(0.68, 0.82, 0.94), frost_ledge * 0.68), alpine_frost * 0.86);
		}
		float cliff_moss = smoothstep(0.50, 0.80, wn.y) * smoothstep(0.26, 0.68, macro) * (1.0 - mesa) * (map_id == 0 ? 1.0 : 0.0);
		c_alb = mix(c_alb, vec3(0.036, 0.086, 0.028), cliff_moss * 0.68);
		if (map_id == 2) {
			// Dark glacial basalt cliffs with icy sapphire-white frost veins!
			float ice_vein = smoothstep(0.45, 0.85, wn.y + (macro - 0.5) * 0.35);
			c_alb = mix(c_alb * vec3(0.72, 0.84, 1.05), vec3(0.58, 0.78, 0.94), ice_vein * 0.72);
		}
		// Dramatic Grand-Canyon stratified Red-Rock Badlands (terracotta, burnt ochre, sandstone buff, dark ironstone ledges!)
		if (mesa > 0.005) {
			float band = sin(pos.y * 0.52 + macro * 2.8) * 0.5 + 0.5;
			float ledge = smoothstep(0.72, 0.92, sin(pos.y * 1.15 + macro * 1.8));
			vec3 terra = vec3(0.38, 0.13, 0.065);
			vec3 ochre = vec3(0.54, 0.29, 0.125);
			vec3 buff = vec3(0.66, 0.46, 0.25);
			vec3 iron = vec3(0.18, 0.09, 0.065);
			vec3 red_rock = mix(terra, mix(ochre, buff, band), 0.35 + 0.65 * clamp((c_lum - 0.08) * 1.8, 0.0, 1.0));
			red_rock = mix(red_rock, iron, ledge * 0.55);
			c_alb = mix(c_alb, red_rock * strata, mesa * 0.92);
		}
	}

	vec3 base = mix(c_alb, g_alb, grass_mask);
	// Warm golden-hour ridge rim sunlight across meadows & coastal headlands
	if (dusk > 0.05) {
		float ridge_warm = smoothstep(0.45, 0.92, wn.y) * smoothstep(8.0, 75.0, pos.y);
		base *= mix(vec3(1.0), vec3(1.16, 0.96, 0.82), dusk * ridge_warm * 0.42);
	}
	vec3 arm = mix(c_arm, g_arm, grass_mask);
	vec2 n_xy = mix(c_n.xy * 1.12, g_n.xy * 0.48, grass_mask);

	// 3. REAL Photogrammetry Sun-Warmed Golden-Ivory Pacific Beach Sand (guarded off Arctic Frost map_id==2!)
	float sand_mask = (map_id == 2 ? 0.0 : 1.0) * (1.0 - smoothstep(4.25, 6.15, pos.y + (macro - 0.5) * 1.35)) * smoothstep(0.62, 0.86, wn.y + (pos.y < 3.8 ? 0.38 : 0.0));
	if (sand_mask > 0.005) {
		vec3 far_s = textureLod(sand_diff, p * 0.046, 2.5).rgb;
		vec3 raw_s = dual_w > 0.02 ? mix(far_s, sample_dual_rgb(sand_diff, p, 0.18, 0.046), dual_w) : far_s;
		float s_lum = dot(raw_s, vec3(0.299, 0.587, 0.114));
		vec3 golden_sand = mix(vec3(0.42, 0.36, 0.26), vec3(0.68, 0.61, 0.47), clamp(s_lum * 1.45, 0.0, 1.0));
		vec3 s_alb = mix(raw_s * 0.92, golden_sand, 0.72);
		vec3 s_arm = near_detail ? textureLod(sand_arm, p * 0.18, 0.5).rgb : vec3(0.92, 0.78, 0.0);
		vec3 s_n = near_detail ? (textureLod(sand_nor, p * 0.18, 0.5).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
		float tide_wet = 1.0 - smoothstep(3.50, 4.95, pos.y + sin(p.x * 0.11 + p.y * 0.09) * 0.24);
		s_alb *= mix(vec3(1.02, 0.98, 0.90), vec3(0.58, 0.53, 0.45), tide_wet);
		s_arm.g = mix(s_arm.g, 0.16, tide_wet);
		float under = 1.0 - smoothstep(0.8, 3.6, pos.y);
		s_alb = mix(s_alb, s_alb * vec3(0.46, 0.84, 0.82), under * 0.72);
		base = mix(base, s_alb, sand_mask);
		arm = mix(arm, s_arm, sand_mask);
		n_xy = mix(n_xy, s_n.xy * 0.48, sand_mask);
	}
	// 3b. Luminous Underwater Seafloor Depth Grading + Live Animated Sunlit Caustics (ANY coastal dive!)
	vec3 caustic_em = vec3(0.0);
	if (pos.y < 3.65) {
		float w_depth = max(0.0, 3.65 - pos.y);
		float shallow = exp(-w_depth * 0.075);
		float reef_moss = smoothstep(0.35, 0.78, vnoise(p * 0.11 + vec2(3.2, -1.7))) * smoothstep(0.55, 0.88, wn.y);
		vec3 reef_bed = mix(vec3(0.16, 0.34, 0.36), vec3(0.08, 0.26, 0.22), reef_moss);
		base = mix(base, mix(base * vec3(0.52, 0.88, 0.88), reef_bed, 0.48), clamp(w_depth * 0.35, 0.0, 0.85));
		// Dual-layer Voronoi cellular caustics with subtle RGB chromatic dispersion dancing across reef sand & coral!
		vec2 cp1 = p * 0.24 + vec2(TIME * 0.14, TIME * 0.09);
		vec2 cp2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (p * 0.34) - vec2(TIME * 0.11, -TIME * 0.15);
		float cr = voronoi_caustic(cp1 + vec2(0.035, 0.015), TIME) * 0.58 + voronoi_caustic(cp2, TIME * 1.1) * 0.42;
		float cg = voronoi_caustic(cp1, TIME) * 0.58 + voronoi_caustic(cp2 + vec2(-0.025, 0.02), TIME * 1.1) * 0.42;
		float cb = voronoi_caustic(cp1 - vec2(0.035, 0.02), TIME) * 0.58 + voronoi_caustic(cp2 - vec2(0.02, -0.025), TIME * 1.1) * 0.42;
		float up_mask = smoothstep(0.22, 0.85, wn.y);
		caustic_em = vec3(cr * 0.42, cg * 0.88, cb * 0.96) * shallow * up_mask * (1.0 - night * 0.72) * 1.08;
	}

	// 4. REAL Photogrammetry Crisp Alpine Snow + Glacier-Blue Crevasses + Rose-Gold Alpenglow!
	float snow_low = map_id == 2 ? 12.0 : (map_id == 1 ? 999.0 : 144.0);
	float snow_high = map_id == 2 ? 36.0 : (map_id == 1 ? 1050.0 : 194.0);
	float snow_mask = smoothstep(snow_low, snow_high, pos.y + (macro - 0.5) * 44.0 + min(0.0, wn.y - 0.84) * 210.0);
	if (snow_mask > 0.005) {
		vec3 far_sn = textureLod(snow_diff, p * 0.032, 2.5).rgb;
		vec3 sn_alb = (dual_w > 0.02 ? mix(far_sn, sample_dual_rgb(snow_diff, p, 0.12, 0.032), dual_w) : far_sn) * 0.92;
		vec3 sn_arm = near_detail ? textureLod(snow_arm, p * 0.12, 0.5).rgb : vec3(0.94, 0.76, 0.0);
		vec3 sn_n = near_detail ? (textureLod(snow_nor, p * 0.12, 0.5).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
		// Wind-carved sastrugi drift streaks & cool glacial-azure shadow ice on steep slopes!
		float sastrugi = sin(p.x * 0.32 + p.y * 0.14 + macro * 4.5) * 0.5 + 0.5;
		float steep_ice = 1.0 - smoothstep(0.68, 0.92, wn.y);
		sn_alb = mix(sn_alb, vec3(0.46, 0.68, 0.88), steep_ice * 0.46);
		sn_alb *= (0.94 + 0.08 * sastrugi);
		// Luminous Rose-Gold Alpenglow on high snow peaks at Dawn & Sunset!
		vec3 alpenglow = mix(vec3(1.18, 0.82, 0.66), vec3(1.16, 0.80, 0.86), dawn);
		sn_alb *= mix(vec3(1.0), alpenglow, dusk * smoothstep(155.0, 235.0, pos.y) * 0.85);
		// Subtle crystalline snow sparkle micro-glint
		float sparkle = step(0.965, hash21(floor(p * 3.8))) * bump_fade;
		sn_arm.g = clamp(sn_arm.g - sparkle * 0.55 - steep_ice * 0.35, 0.12, 0.92);
		base = mix(base, sn_alb, snow_mask);
		arm = mix(arm, sn_arm, snow_mask);
		n_xy = mix(n_xy, sn_n.xy * 0.48, snow_mask);
	}

	// 5. REAL Photogrammetry Dark Charcoal Asphalt Highways & Architectural Plazas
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
		vec2 joint = abs(fract(city * 0.45) - 0.5);
		vec2 pixel = fwidth(city) * 0.45;
		vec2 seam = (1.0 - smoothstep(vec2(0.006), vec2(0.015) + pixel, joint)) * (1.0 - smoothstep(vec2(0.06), vec2(0.28), pixel));
		vec3 raw_plaza = sample_dual_rgb(asphalt_diff, p, 0.14, 0.04);
		float pl_lum = dot(raw_plaza, vec3(0.299, 0.587, 0.114));
		vec3 cool_plaza = mix(vec3(pl_lum * 0.50, pl_lum * 0.54, pl_lum * 0.60), raw_plaza * 0.56, 0.35);
		vec3 plaza_alb = cool_plaza * mix(1.0, 0.36, night) * (1.0 - 0.24 * max(seam.x, seam.y));
		base = mix(base, plaza_alb, city_edge);
		arm = mix(arm, vec3(0.92, mix(0.68, 0.34, night), 0.0), city_edge);
		n_xy = mix(n_xy, (texture(asphalt_nor, p * 0.16).rg * 2.0 - 1.0) * mix(0.28, 0.12, night), city_edge);
	}

	float width = 6.6 + street * 3.0;
	float road_amt = 0.0;
	float city_puddle = 0.0;
	if ((UV2.x < 18.0 || street > 0.5) && dist < width + 3.4) {
		float aa = clamp(fwidth(dist), 0.018, 0.85);
		vec3 far_a = textureLod(asphalt_diff, p * 0.065, 2.0).rgb;
		vec3 raw_a = dual_w > 0.02 ? mix(far_a, sample_dual_rgb(asphalt_diff, p, 0.22, 0.065), dual_w) : far_a;
		float a_lum = dot(raw_a, vec3(0.299, 0.587, 0.114));
		// Cool deep charcoal wet-ready asphalt (darkened frost-slate on Map 2 so Arctic highways never look pink!)
		vec3 a_alb = mix(vec3(a_lum * 0.30, a_lum * 0.32, a_lum * 0.36), raw_a * 0.34, 0.32);
		if (map_id == 2) {
			a_alb *= vec3(0.45, 0.56, 0.72);
		}
		a_alb *= mix(1.0, 0.42, street * night);
		vec3 a_arm = near_detail ? textureLod(asphalt_arm, p * 0.22, 0.5).rgb : vec3(0.90, 0.78, 0.0);
		vec3 a_n = near_detail ? (textureLod(asphalt_nor, p * 0.22, 0.5).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
		float dash = abs(fract(arc / 7.5) - 0.75);
		float dash_aa = clamp(fwidth(arc) / 14.0, 0.004, 0.25);
		float center_line = (1.0 - smoothstep(0.09, 0.09 + aa, dist)) * (1.0 - smoothstep(0.24 - dash_aa, 0.24 + dash_aa, dash));
		float edge_line = 1.0 - smoothstep(0.11, 0.11 + aa, abs(dist - width + 0.6));
		a_alb = mix(a_alb, vec3(0.66, 0.48, 0.14), center_line * 0.86);
		a_alb = mix(a_alb, vec3(0.58, 0.63, 0.68), edge_line * 0.80);
		if (street > 0.5) {
			vec3 x_base = mix(vec3(a_lum * 0.26, a_lum * 0.28, a_lum * 0.32), raw_a * 0.30, 0.30) * mix(1.0, 0.42, night);
			a_alb = mix(x_base, a_alb, smoothstep(9.0, 9.8, block));
			float crossing = smoothstep(10.0, 10.14, block) * (1.0 - smoothstep(12.7, 12.87, block));
			float paint = 1.0 - smoothstep(0.29 - aa * 0.32, 0.29 + aa * 0.32, abs(fract(dist * 0.66) - 0.5));
			a_alb = mix(a_alb, vec3(0.54, 0.58, 0.64), crossing * paint * 0.84);
		}
		float shoulder = 1.0 - smoothstep(width + 0.3, width + 2.8, dist + macro * 1.4);
		vec3 grav = sample_dual_rgb(cliff_diff, p, 0.24, 0.07) * 0.46;
		base = mix(base, grav, shoulder * 0.86);
		float curb = 1.0 - smoothstep(0.20, 0.42 + aa, abs(dist - width - 0.14));
		base = mix(base, vec3(0.30, 0.34, 0.38), curb * 0.72);
		float lane_mask = 1.0 - smoothstep(width - 0.04, width + aa, dist);
		base = mix(base, a_alb, lane_mask);
		// Organic rain puddles: smooth mirror water film inside puddles (kills white specular salt-and-pepper noise!)
		float puddle_n = 0.62 * macro + 0.38 * vnoise(p * 0.13 + vec2(2.4, -1.7));
		float puddle = smoothstep(0.47, 0.71, puddle_n);
		city_puddle = puddle * lane_mask;
		a_arm.g = mix(a_arm.g * 0.84, mix(0.54, 0.24, puddle), night);
		arm = mix(arm, a_arm, lane_mask);
		float n_scale = mix(0.42, mix(0.22, 0.06, puddle), night);
		n_xy = mix(n_xy, a_n.xy * n_scale, lane_mask);
		road_amt = lane_mask;
	}

	// Nighttime wet Mirror City lighting: focused warm lamp pools + crisp puddle-only neon reflections + soft architectural bounce!
	vec3 em = caustic_em;
	if (street > 0.5 && night > 0.01) {
		vec2 lamp = vec2(dist, block) - vec2(11.5);
		float lamp_d2 = dot(lamp, lamp);
		float pool = exp(-lamp_d2 * 0.022);
		float pool_core = exp(-lamp_d2 * 0.11);
		float grain = 0.88 + 0.12 * vnoise(p * 0.75);
		vec3 lamp_glow = (pool * vec3(0.24, 0.17, 0.085) + pool_core * vec3(0.42, 0.30, 0.14)) * grain;

		// Puddle-masked vertical-blurred neon tower reflections along street edges
		vec2 district = floor(city / 110.0 + 0.5);
		vec3 neon_a = mix(vec3(0.08, 0.52, 0.68), vec3(0.62, 0.18, 0.36), mod(district.x + district.y, 2.0));
		vec3 neon_b = mix(vec3(0.72, 0.42, 0.16), vec3(0.14, 0.58, 0.74), mod(district.x * 2.0 + district.y, 2.0));
		float edge_band = (1.0 - smoothstep(1.2, 7.6, abs(dist - 7.2))) * smoothstep(9.0, 16.0, block);
		float ripple = vnoise(vec2(dist * 0.9, arc * 0.12));
		float refl_mix = smoothstep(0.32, 0.68, vnoise(vec2(dist * 0.45, floor(arc / 24.0))));
		vec3 neon_col = mix(neon_a, neon_b, refl_mix);
		float wet_mirror = mix(0.20, 0.96, city_puddle);
		vec3 puddle_refl = neon_col * edge_band * wet_mirror * (0.36 + 0.48 * ripple);
		// Subtle city sky-signage bounce across avenues & sidewalks so Mirror City stays readable at midnight
		vec3 city_bounce = mix(vec3(0.032, 0.056, 0.095), vec3(0.048, 0.072, 0.108), smoothstep(10.0, 20.0, dist)) * (0.85 + 0.15 * macro);

		em = night * (lamp_glow + puddle_refl + city_bounce);
	}

	float canopy_shade = texture(shade_map, (p + shade_half) / shade_span).r;
	// Storm rain wetness: wet rock & asphalt glisten with live concentric raindrop ripples, while grass stays deep storm-drenched matte emerald!
	float hard_surf = clamp(1.0 - grass_mask * 0.88 + road_amt, 0.0, 1.0) * (1.0 - snow_mask);
	float storm_puddle = wetness * smoothstep(0.42, 0.72, macro) * hard_surf;
	if (wetness > 0.45 && near_detail && storm_puddle > 0.08) {
		vec2 rc = floor(p * 0.82);
		vec2 rf = fract(p * 0.82) - 0.5;
		float h_seed = hash21(rc);
		float r_phase = fract(TIME * (1.35 + h_seed * 0.65) + h_seed * 6.283);
		float r_dist = length(rf - (vec2(hash21(rc + 7.1), hash21(rc + 13.7)) - 0.5) * 0.42);
		float ring = sin((r_dist - r_phase * 0.48) * 34.0) * exp(-abs(r_dist - r_phase * 0.48) * 14.0) * (1.0 - r_phase);
		vec2 rdir = rf / max(r_dist, 0.02);
		n_xy += rdir * ring * storm_puddle * 0.42;
	}
	vec3 bump_w = normalize(wn + vec3(n_xy.x, 0.0, n_xy.y) * bump_fade);
	NORMAL = normalize((VIEW_MATRIX * vec4(bump_w, 0.0)).xyz);
	if (aurora > 0.01) {
		float au_shimmer = 0.5 + 0.5 * sin(p.x * 0.016 + p.y * 0.012 + TIME * 0.45);
		vec3 au_tint = mix(vec3(0.08, 0.48, 0.42), vec3(0.32, 0.14, 0.56), au_shimmer);
		em += au_tint * aurora * (snow_mask * 0.28 + road_amt * night * 0.34);
	}
	vec3 wet_base = base * mix(1.0, 0.74, wetness * (1.0 - snow_mask * 0.85));
	float road_wet_rough = mix(0.24, 0.045, clamp(storm_puddle * 1.25 + road_amt * wetness * 0.35, 0.0, 1.0));
	float final_rough = clamp(mix(arm.g, mix(0.32, road_wet_rough, max(storm_puddle, road_amt)), wetness * hard_surf), 0.045, 0.96);
	ALBEDO = wet_base * sun_dapple * mix(vec3(1.0), vec3(0.55, 0.65, 0.76), canopy_shade * 0.78);
	AO = clamp(arm.r * mix(1.0, 0.58, canopy_shade), 0.18, 1.0);
	ROUGHNESS = final_rough;
	METALLIC = 0.0;
	SPECULAR = mix(0.36, 0.64, max(max(sand_mask, road_amt * night * city_puddle), wetness * hard_surf * (0.45 + 0.55 * storm_puddle)));
	EMISSION = em;
}
