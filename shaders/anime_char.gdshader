shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Commercial Coastal-Anime Character Shader (Genshin / Wuthering Waves grade — radiant face in backlight, silky hair, rich cloth!)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool has_tex = false;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform bool use_alpha = false;
uniform float alpha_cutoff = 0.42;
// 0 = cloth/outfit, 1 = skin/face (luminous warm peach SSS), 2 = hair (luminous pearl-silver + silky angel-ring), 3 = eye, 4 = metallic/pack
uniform int mat_type = 0;
uniform float rough_val = 0.58;
uniform float metal_val = 0.0;
uniform float rim_strength = 0.30;
uniform vec3 emissive_col : source_color = vec3(0.0);
uniform float emissive_strength = 0.0;
uniform float suppress_blue_legs = 0.0;
uniform float skin_recolor = 0.0;
uniform vec3 skin_primary : source_color = vec3(1.0);
uniform vec3 skin_accent : source_color = vec3(1.0);
uniform vec3 skin_legs : source_color = vec3(0.12, 0.11, 0.12);

varying vec3 local_pos;
varying vec3 world_n;

void vertex() {
	local_pos = VERTEX;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 tex = has_tex ? texture(albedo_tex, UV) : vec4(1.0);
	if (use_alpha && tex.a < alpha_cutoff) {
		discard;
	}
	vec3 col = tex.rgb * albedo_tint.rgb;
	if (suppress_blue_legs > 0.5) {
		float blu = smoothstep(0.015, 0.08, col.b - col.r) * smoothstep(0.01, 0.06, col.b - col.g * 0.55);
		col = mix(col, vec3(0.12, 0.11, 0.12), blu);
	} else if (skin_recolor > 0.5 && mat_type == 1) {
		float blu_s = smoothstep(0.02, 0.10, col.b - col.r) * smoothstep(0.015, 0.07, col.b - col.g * 0.55);
		col = mix(col, skin_legs, blu_s * 0.92);
	}
	if (mat_type == 2) {
		float crown_grad = mix(0.86, 0.99, smoothstep(-0.22, 0.28, world_n.y));
		col = min(col, vec3(0.90)) * crown_grad;
	} else if (mat_type == 1) {
		col = min(col, vec3(0.95));
	} else if (mat_type == 0) {
		if (skin_recolor > 0.5) {
			float luma = dot(col, vec3(0.299, 0.587, 0.114));
			float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
			float is_accent = clamp(smoothstep(0.36, 0.68, luma) + smoothstep(0.16, 0.38, sat) * 0.85, 0.0, 1.0);
			float shade_detail = clamp(0.68 + luma * 0.62, 0.55, 1.12);
			col = mix(skin_primary * shade_detail, skin_accent * (0.85 + luma * 0.25), is_accent);
		}
		// Smooth dark-cloth S-curve lift + 3D normal fold shading so dark jumper dresses & coats show crisp pleated depth!
		float fold_var = 0.74 + 0.26 * clamp(dot(normalize(world_n), normalize(vec3(0.25, 0.88, 0.35))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 lifted = pow(max(col, vec3(0.002)), vec3(0.72)) * 0.65 + vec3(0.075, 0.095, 0.130) * fold_var;
		float is_dark = 1.0 - smoothstep(0.04, 0.22, dot(col, vec3(0.3, 0.59, 0.11)));
		col = mix(col, lifted, is_dark * 0.88);
	}
	ALBEDO = col;
	ROUGHNESS = rough_val;
	METALLIC = metal_val;
	SPECULAR = (mat_type == 3) ? 0.85 : ((mat_type == 2) ? 0.50 : ((mat_type == 1) ? 0.14 : 0.32));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Subtle eye/skin warmth only (engine ambient + interior ReflectionProbes handle darkness & underwater naturally!)
	float self_lift = (mat_type == 3) ? 0.06 : ((mat_type == 1) ? 0.035 : 0.0);
	EMISSION = emissive_col * emissive_strength + col * self_lift;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float atten = ATTENUATION;
	float raw_len = length(LIGHT_COLOR);
	vec3 norm_sun = LIGHT_COLOR / max(raw_len, 0.001);

	if (LIGHT_IS_DIRECTIONAL) {
		float face_wrap = (mat_type == 1) ? (ndv * 0.34) : ((mat_type == 2) ? (ndv * 0.14) : (ndv * 0.08));
		float ramp_lo = (mat_type == 1) ? -0.18 : ((mat_type == 2) ? -0.06 : -0.08);
		float ramp_hi = (mat_type == 1) ? 0.32 : ((mat_type == 2) ? 0.26 : 0.28);
		// Multiply ATTENUATION outside smoothstep so shaded interiors receive 0% direct sunlight leak!
		float atten_w = smoothstep(0.04, 0.42, atten);
		float lit_band = smoothstep(ramp_lo, ramp_hi, ndl + face_wrap) * atten_w;

		vec3 shadow_tint = vec3(0.42, 0.50, 0.66);
		if (mat_type == 1) {
			shadow_tint = vec3(0.86, 0.66, 0.62);
		} else if (mat_type == 2) {
			shadow_tint = vec3(0.54, 0.62, 0.78);
		} else if (mat_type == 3) {
			shadow_tint = vec3(0.82, 0.86, 0.94);
		}

		float light_mag = clamp(raw_len * 0.38, 0.02, 1.06);
		vec3 sky_fill = mix(shadow_tint * 0.76, vec3(0.82, 0.87, 0.96), smoothstep(-0.35, 0.80, world_n.y));
		float amb_mix = (mat_type == 1) ? 0.62 : ((mat_type == 2) ? 0.54 : 0.44);
		vec3 lit_col = mix(sky_fill * amb_mix, norm_sun * 0.96, lit_band);

		float diff_gain = (mat_type == 1) ? 0.74 : ((mat_type == 2) ? 0.76 : 0.78);
		DIFFUSE_LIGHT += ALBEDO * lit_col * light_mag * diff_gain;

		// Warm peach-rose subsurface scattering right along the skin shadow terminator (Genshin/WuWa warmth!)
		if (mat_type == 1) {
			float _sss_u = (ndl + face_wrap - 0.04) * 4.2;
	float sss_term = exp(-(_sss_u * _sss_u)) * atten_w;
			DIFFUSE_LIGHT += ALBEDO * vec3(1.0, 0.44, 0.34) * norm_sun * light_mag * sss_term * 0.18;
		}

		// Translucent backlit silhouette rim lighting
		float fres = pow(1.0 - ndv, 3.4);
		float rim_mask = smoothstep(-0.62, 0.35, ndl) * clamp(atten * 0.90 + 0.10, 0.0, 1.0);
		DIFFUSE_LIGHT += norm_sun * light_mag * fres * rim_mask * (rim_strength * 0.50) * mix(vec3(1.0), ALBEDO, 0.45);

		if (mat_type == 2) {
			// Kajiya-Kay anisotropic hair angel-ring halo along crown strands
			vec3 h = normalize(LIGHT + VIEW);
			vec3 hair_t = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			float strand = sin(local_pos.x * 28.0 + local_pos.z * 24.0) * 0.11;
			vec3 t_shift = normalize(hair_t + NORMAL * (0.14 + strand));
			float tdoth = dot(t_shift, h);
			float sin_th = sqrt(max(0.0, 1.0 - tdoth * tdoth));
			float ring = pow(sin_th, 18.0) * lit_band * smoothstep(-0.15, 0.42, world_n.y);
			SPECULAR_LIGHT += norm_sun * light_mag * ring * 0.32;
		} else if (mat_type == 3 || mat_type == 4) {
			vec3 h = normalize(LIGHT + VIEW);
			float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
			float sp = pow(ndh, (mat_type == 3) ? 64.0 : 28.0) * atten;
			SPECULAR_LIGHT += norm_sun * light_mag * sp * ((mat_type == 3) ? 0.56 : 0.42);
		} else if (mat_type == 0) {
			vec3 h = normalize(LIGHT + VIEW);
			float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
			SPECULAR_LIGHT += norm_sun * light_mag * pow(ndh, 14.0) * lit_band * 0.14;
		}
	} else {
		// Point/Spot lights: gentle skin wrap + indoor eye catchlight, strict physical ATTENUATION!
		float wrap_l = (mat_type == 1) ? (ndv * 0.22) : 0.0;
		float local_band = smoothstep((mat_type == 1) ? -0.18 : -0.08, 0.45, ndl + wrap_l) * atten;
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * local_band * 0.48;
		if (mat_type == 3 || mat_type == 4) {
			vec3 h = normalize(LIGHT + VIEW);
			float sp = pow(clamp(dot(NORMAL, h), 0.0, 1.0), (mat_type == 3) ? 48.0 : 28.0) * atten;
			SPECULAR_LIGHT += LIGHT_COLOR * sp * ((mat_type == 3) ? 0.40 : 0.28);
		}
	}
}
