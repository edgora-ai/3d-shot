shader_type sky;
render_mode use_debanding;

uniform sampler2D day_hdri : filter_linear, repeat_enable;
uniform sampler2D sunset_hdri : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(0.4, 0.4, -0.73);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float dawn = 0.0;
uniform float mist = 0.0;
uniform float storm = 0.0;
uniform float aurora = 0.0;
uniform float lightning = 0.0;
uniform int map_id = 0;
uniform float qa_time_override = -1.0;
uniform bool mobile_fast = false;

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

float fbm(vec2 p) {
	float n = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62));
	for (int i = 0; i < 3; i++) {
		n += a * vnoise(p);
		p = rot * p;
		a *= 0.48;
	}
	return n;
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.1 + vec2(4.2, -3.1)) * 0.35;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);
	float y = max(0.0, d.y);
	float s = max(0.0, dot(d, sdir));
	float moon = max(0.0, dot(d, -sdir));

	// Sample genuine 2K Poly Haven CC0 photographic Pure-Sky HDRIs with Shinkai/Pacific crystalline vibrancy!
	float sky_t = qa_time_override >= 0.0 ? qa_time_override : TIME;
	vec2 uv = SKY_COORDS;
	uv.x = fract(uv.x + sky_t * 0.00055);
	vec3 day_col = vec3(0.0);
	if (day > 0.005) {
		vec3 raw_day = texture(day_hdri, uv).rgb;
		float cloud_l = smoothstep(0.42, 0.88, dot(raw_day, vec3(0.299, 0.587, 0.114)));
		vec3 pacific_tint = mix(vec3(0.76, 1.05, 1.32), vec3(1.12, 1.11, 1.06), cloud_l);
		day_col = raw_day * pacific_tint * 1.04;
		if (map_id == 1) {
			// Map 1 (赤沙古国): Sun-drenched cobalt desert zenith melting into warm golden-amber sandstone horizon!
			day_col = raw_day * mix(vec3(0.92, 0.96, 1.18), vec3(1.18, 1.04, 0.88), cloud_l) * 1.05;
			day_col += vec3(0.46, 0.28, 0.10) * exp(-y * 4.2) * (1.0 - storm * 0.9);
		} else if (map_id == 2) {
			// Map 2 (霜渊极境): Crisp Arctic ice-sapphire dome with pearlescent pale glacier mist horizon!
			day_col = raw_day * mix(vec3(0.72, 0.98, 1.38), vec3(1.06, 1.10, 1.16), cloud_l) * 1.02;
			day_col += vec3(0.18, 0.42, 0.62) * exp(-y * 3.4) * (1.0 - storm * 0.9);
		} else {
			day_col += vec3(0.10, 0.34, 0.52) * exp(-y * 3.8) * (1.0 - storm * 0.9);
		}
	}
	// Luminous Makoto Shinkai sunset: molten amber-gold horizon -> rose-violet twilight dome!
	vec3 sunset_col = vec3(0.0);
	if (dusk > 0.005) {
		vec3 raw_sun = texture(sunset_hdri, uv).rgb;
		sunset_col = raw_sun * vec3(1.32, 0.96, 0.84) + vec3(0.24, 0.08, 0.32) * smoothstep(0.18, 0.72, y);
	}

	// Clean luminous sapphire twilight-night sky (rich coastal atmosphere with crisp stars & Milky Way)
	vec3 night_zenith = vec3(0.014, 0.028, 0.072);
	vec3 night_horizon = vec3(0.068, 0.130, 0.252);
	vec3 night_col = mix(night_horizon, night_zenith, pow(y, 0.55));

	vec3 col = mix(night_col, day_col, day);
	col = mix(col, sunset_col, dusk * 0.94);
	// Distinct poetic Dawn (rose-peach & pearlescent gold) vs Sunset (molten amber-rose)!
	vec3 twi_horizon = mix(vec3(0.92, 0.38, 0.14), vec3(0.96, 0.50, 0.58), dawn);
	col += twi_horizon * dusk * exp(-y * 4.4) * (0.48 + 0.52 * s) * (1.0 - storm * 0.85);
	// Golden sunlit morning valley mist horizon band (poetic ink-wash mountain haze!)
	if (mist > 0.01) {
		vec3 mist_h = mix(vec3(0.76, 0.84, 0.90), vec3(1.06, 0.82, 0.64), clamp(dusk * 0.85 + dawn * 0.65, 0.0, 1.0));
		col = mix(col, mist_h, mist * exp(-y * 5.8) * 0.72);
	}

	// Crisp sun disk & soft Mie scattering corona aligned to directional sun
	float sun_corona = pow(s, 220.0) * 1.15 * (0.2 + 0.8 * day) * (1.0 - storm * 0.85);
	float sun_disk = smoothstep(0.9993, 0.9996, s) * 5.5 * (0.15 + 0.85 * day) * (1.0 - storm * 0.9);
	col += mix(vec3(1.55, 1.38, 1.05), vec3(1.85, 0.88, 0.45), dusk) * (sun_corona + sun_disk);

	// 3D-Lit Procedural Volumetric-Style Cumulus & High Cirrus Cloud Deck (skip expensive multi-octave FBM inside radiance cubemap pass!)
	if (!AT_CUBEMAP_PASS && d.y > 0.015) {
		float horizon_mask = smoothstep(0.018, 0.20, y) * (1.0 - smoothstep(0.86, 0.99, y) * 0.22);
		vec2 dome_uv = d.xz / (y + 0.24);
		vec2 drift = vec2(sky_t * 0.011, sky_t * 0.0045);
		// Primary billowing cumulus layer with lightweight domain warp (skipped on mobile_fast to cut sky ALU in half!)
		vec2 c_uv = dome_uv * 0.56 + drift;
		float warp = mobile_fast ? 0.0 : fbm2(c_uv * 1.45 + vec2(3.7, -2.1)) * 0.48;
		float raw_d = fbm(c_uv + vec2(warp, -warp * 0.72));
		float cover_bias = mix(0.49, 0.28, storm);
		float cumulus = smoothstep(cover_bias, cover_bias + 0.30, raw_d);
		// Sun-direction offset ray sample for genuine 3D cloud self-shadowing & silver-lined sunlit crests!
		vec2 sun_step = sdir.xz / (max(sdir.y, 0.25) + 0.45) * 0.19;
		float lit_sample = fbm2(c_uv + sun_step + vec2(warp, -warp * 0.72));
		float self_lit = clamp(0.55 + (raw_d - lit_sample) * 2.35 + y * 0.18, 0.0, 1.0);
		float silver_lining = pow(s, 9.0) * (1.0 - cumulus * 0.48) * smoothstep(0.05, 0.55, cumulus) * (1.0 - storm * 0.72);
		// Palette harmonizes across Pacific Day, Shinkai Sunset/Dawn, Storm Anvils & Moonlit Night
		vec3 day_top = mix(vec3(1.16, 1.15, 1.12), vec3(1.22, 1.08, 0.90), float(map_id == 1));
		vec3 day_bot = mix(vec3(0.46, 0.62, 0.84), vec3(0.54, 0.50, 0.56), float(map_id == 1));
		vec3 dusk_top = mix(vec3(1.38, 0.76, 0.46), vec3(1.28, 0.78, 0.82), dawn);
		vec3 dusk_bot = mix(vec3(0.32, 0.22, 0.42), vec3(0.42, 0.28, 0.46), dawn);
		vec3 night_top = vec3(0.10, 0.16, 0.28) + vec3(0.18, 0.26, 0.42) * pow(moon, 4.0);
		vec3 night_bot = vec3(0.025, 0.045, 0.095);
		vec3 c_top = mix(night_top, mix(day_top, dusk_top, dusk), day);
		vec3 c_bot = mix(night_bot, mix(day_bot, dusk_bot, dusk), day);
		if (storm > 0.01) {
			c_top = mix(c_top, vec3(0.24, 0.30, 0.38) * (0.25 + 0.75 * day), storm * 0.88);
			c_bot = mix(c_bot, vec3(0.06, 0.09, 0.14) * (0.25 + 0.75 * day), storm * 0.90);
		}
		vec3 cloud_col = mix(c_bot, c_top, smoothstep(0.14, 0.86, self_lit));
		cloud_col += mix(vec3(1.15, 0.98, 0.78), vec3(1.45, 0.74, 0.40), dusk) * silver_lining * (0.35 + 0.65 * day);
		float cloud_alpha = cumulus * horizon_mask * mix(0.66, 0.86, storm) * (1.0 - aurora * 0.45);
		col = mix(col, cloud_col, clamp(cloud_alpha, 0.0, 0.88));
		// Subtle high-altitude wispy cirrus streaks (desktop only)
		if (!mobile_fast) {
			float cirrus = smoothstep(0.58, 0.84, fbm2(dome_uv * 1.15 + drift * 1.85 + vec2(0.0, 6.4)));
			vec3 cir_col = mix(vec3(0.16, 0.24, 0.38), mix(vec3(1.08, 1.12, 1.18), vec3(1.25, 0.80, 0.66), dusk), day);
			col = mix(col, cir_col, cirrus * horizon_mask * 0.24 * (1.0 - storm * 0.8) * (1.0 - aurora * 0.5));
		}
	}

	// Brooding coastal storm overcast & sheet lightning
	if (storm > 0.01) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 storm_col = mix(vec3(0.04, 0.06, 0.10), vec3(0.18, 0.23, 0.30), clamp(lum * 0.8, 0.0, 1.0) * day);
		col = mix(col, storm_col, storm * 0.84);
		col += vec3(0.72, 0.86, 1.18) * lightning * (0.35 + 0.65 * smoothstep(0.05, 0.45, y));
	}

	// Night moon, crisp stars, Milky Way & Aurora Borealis curtains
	float night_fac = 1.0 - day;
	col += vec3(0.45, 0.72, 1.2) * (pow(moon, 120.0) * 0.32 + smoothstep(0.99945, 0.99962, moon) * 2.2) * (0.2 + 0.8 * night_fac);
	if (d.y > 0.01) {
		if (!AT_CUBEMAP_PASS && night_fac > 0.02) {
			vec2 star_uv = d.xz / (y + 0.85) * 340.0;
			float st = step(0.9945, hash21(floor(star_uv)));
			float twinkle = 0.65 + 0.35 * sin(sky_t * 2.8 + hash21(floor(star_uv) + 7.1) * 40.0);
			float star_dot = 1.0 - smoothstep(0.04, 0.26, length(fract(star_uv) - 0.5));
			col += night_fac * smoothstep(0.05, 0.35, y) * st * star_dot * twinkle * vec3(0.92, 0.96, 1.28);
			float _mw = (d.x * 0.7 + d.z * 0.5 - 0.15) * 3.4;
		float mw_band = exp(-(_mw * _mw));
			float mw_dust = fbm(d.xz / (y + 0.55) * 4.2);
			col += night_fac * smoothstep(0.06, 0.45, y) * mw_band * smoothstep(0.42, 0.78, mw_dust) * vec3(0.06, 0.085, 0.16);
		}
		if (aurora > 0.01) {
			float az = atan(d.x, -d.z);
			float w1 = sin(az * 2.4 + sky_t * 0.25 + fbm(vec2(az * 1.4, sky_t * 0.06)) * 3.6);
			float w2 = cos(az * 3.3 - sky_t * 0.19 + fbm(vec2(az * 2.1 + 4.0, -sky_t * 0.05)) * 3.1);
			float _b1 = (y - (0.24 + 0.08 * w1)) * 7.2;
		float band1 = exp(-(_b1 * _b1));
			float _b2 = (y - (0.38 + 0.10 * w2)) * 5.8;
		float band2 = exp(-(_b2 * _b2));
			float ray1 = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(az * 26.0 + w1 * 4.5 - sky_t * 1.15), 2.0);
			float ray2 = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(az * 38.0 - w2 * 3.8 + sky_t * 0.85), 2.0);
			float north_focus = 0.45 + 0.55 * smoothstep(-0.3, 0.7, -d.z);
			float curtain = (band1 * ray1 * 1.25 + band2 * ray2 * 0.92) * north_focus * smoothstep(0.03, 0.13, y);
			vec3 aur_col = mix(vec3(0.08, 1.42, 0.88), vec3(0.16, 1.00, 1.52), smoothstep(0.16, 0.34, y));
			aur_col = mix(aur_col, vec3(0.86, 0.28, 1.25), smoothstep(0.32, 0.52, y));
			col += aur_col * curtain * aurora * (0.55 + 0.95 * night_fac);
		}
	}

	COLOR = col;
}
