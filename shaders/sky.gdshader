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
	float a = 0.5;
	mat2 rot = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62));
	for (int i = 0; i < 4; i++) {
		n += a * vnoise(p);
		p = rot * p;
		a *= 0.5;
	}
	return n;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);
	float y = max(0.0, d.y);
	float s = max(0.0, dot(d, sdir));
	float moon = max(0.0, dot(d, -sdir));

	// Sample genuine 2K Poly Haven CC0 photographic Pure-Sky HDRIs with Shinkai/Pacific crystalline vibrancy!
	vec2 uv = SKY_COORDS;
	uv.x = fract(uv.x + TIME * 0.00055);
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

	// Clean deep starry twilight-night sky
	vec3 night_zenith = vec3(0.004, 0.010, 0.036);
	vec3 night_horizon = vec3(0.035, 0.068, 0.155);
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
		if (night_fac > 0.02) {
			vec2 star_uv = d.xz / (y + 0.85) * 340.0;
			float st = step(0.9945, hash21(floor(star_uv)));
			float twinkle = 0.65 + 0.35 * sin(TIME * 2.8 + hash21(floor(star_uv) + 7.1) * 40.0);
			float star_dot = 1.0 - smoothstep(0.04, 0.26, length(fract(star_uv) - 0.5));
			col += night_fac * smoothstep(0.05, 0.35, y) * st * star_dot * twinkle * vec3(0.92, 0.96, 1.28);
			float mw_band = exp(-pow((d.x * 0.7 + d.z * 0.5 - 0.15) * 3.4, 2.0));
			float mw_dust = fbm(d.xz / (y + 0.55) * 4.2);
			col += night_fac * smoothstep(0.06, 0.45, y) * mw_band * smoothstep(0.42, 0.78, mw_dust) * vec3(0.06, 0.085, 0.16);
		}
		if (aurora > 0.01) {
			float az = atan(d.x, -d.z);
			float w1 = sin(az * 2.4 + TIME * 0.25 + fbm(vec2(az * 1.4, TIME * 0.06)) * 3.6);
			float w2 = cos(az * 3.3 - TIME * 0.19 + fbm(vec2(az * 2.1 + 4.0, -TIME * 0.05)) * 3.1);
			float band1 = exp(-pow((y - (0.24 + 0.08 * w1)) * 7.2, 2.0));
			float band2 = exp(-pow((y - (0.38 + 0.10 * w2)) * 5.8, 2.0));
			float ray1 = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(az * 26.0 + w1 * 4.5 - TIME * 1.15), 2.0);
			float ray2 = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(az * 38.0 - w2 * 3.8 + TIME * 0.85), 2.0);
			float north_focus = 0.45 + 0.55 * smoothstep(-0.3, 0.7, -d.z);
			float curtain = (band1 * ray1 * 1.25 + band2 * ray2 * 0.92) * north_focus * smoothstep(0.03, 0.13, y);
			vec3 aur_col = mix(vec3(0.08, 1.42, 0.88), vec3(0.16, 1.00, 1.52), smoothstep(0.16, 0.34, y));
			aur_col = mix(aur_col, vec3(0.86, 0.28, 1.25), smoothstep(0.32, 0.52, y));
			col += aur_col * curtain * aurora * (0.55 + 0.95 * night_fac);
		}
	}

	COLOR = col;
}
