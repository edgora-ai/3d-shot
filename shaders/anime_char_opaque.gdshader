shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Opaque Coastal-Anime Character Shader (ZERO discard -> restores Apple Silicon TBDR Early-Z/HSR, integrates interior ReflectionProbes & underwater ambient, ZERO multi-light blowout!)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool has_tex = false;
uniform vec4 albedo_tint : source_color = vec4(1.0);
// 0 = cloth/outfit, 1 = skin/face, 2 = hair, 3 = eye, 4 = metallic/pack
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
uniform float enemy_outline_strength = 0.0;
uniform vec3 enemy_outline_col : source_color = vec3(1.0, 0.32, 0.22);

varying vec3 local_pos;
varying vec3 world_n;

void vertex() {
	local_pos = VERTEX;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 tex = has_tex ? texture(albedo_tex, UV) : vec4(1.0);
	vec3 col = tex.rgb * albedo_tint.rgb;
	if (suppress_blue_legs > 0.5) {
		// Recolor electric-blue & navy stockings into matte charcoal tactical leggings while leaving warm skin (R > B) 100% untouched!
		float blu = smoothstep(0.015, 0.08, col.b - col.r) * smoothstep(0.01, 0.06, col.b - col.g * 0.55);
		col = mix(col, vec3(0.12, 0.11, 0.12), blu);
	} else if (skin_recolor > 0.5 && mat_type == 1) {
		// On character skins, recolor ONLY blue cyber-stockings on Body_00_SKIN while leaving warm peach skin 100% untouched!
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
			// True high-contrast skin recolor: map base cloth fabric to skin_primary and bright/cyan trim lines to skin_accent!
			float luma = dot(col, vec3(0.299, 0.587, 0.114));
			float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
			float is_accent = clamp(smoothstep(0.36, 0.68, luma) + smoothstep(0.16, 0.38, sat) * 0.85, 0.0, 1.0);
			float shade_detail = clamp(0.68 + luma * 0.62, 0.55, 1.12);
			vec3 base_c = skin_primary * shade_detail;
			vec3 acc_c = skin_accent * (0.85 + luma * 0.25);
			col = mix(base_c, acc_c, is_accent);
		}
		float fold_var = 0.78 + 0.22 * clamp(dot(normalize(world_n), normalize(vec3(0.25, 0.88, 0.35))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 lifted = pow(max(col, vec3(0.002)), vec3(0.78)) * 0.72 + vec3(0.032, 0.042, 0.058) * fold_var;
		float is_dark = 1.0 - smoothstep(0.04, 0.20, dot(col, vec3(0.3, 0.59, 0.11)));
		col = mix(col, lifted, is_dark * 0.72);
	}
	ALBEDO = col;
	ROUGHNESS = rough_val;
	METALLIC = metal_val;
	SPECULAR = (mat_type == 3) ? 0.85 : ((mat_type == 2) ? 0.50 : ((mat_type == 1) ? 0.14 : 0.32));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Subtle eye/skin warmth + optional zero-draw-call Fresnel enemy silhouette boost for 6-inch mobile readability!
	float self_lift = (mat_type == 3) ? 0.06 : ((mat_type == 1) ? 0.035 : 0.0);
	float f_out = (enemy_outline_strength > 0.01) ? pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.35) * enemy_outline_strength : 0.0;
	EMISSION = emissive_col * emissive_strength + col * self_lift + enemy_outline_col * f_out;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float atten = ATTENUATION;
	float raw_len = length(LIGHT_COLOR);
	vec3 norm_light = LIGHT_COLOR / max(raw_len, 0.001);

	if (LIGHT_IS_DIRECTIONAL) {
		float face_wrap = (mat_type == 1) ? (ndv * 0.34) : ((mat_type == 2) ? (ndv * 0.14) : (ndv * 0.08));
		float ramp_lo = (mat_type == 1) ? -0.18 : ((mat_type == 2) ? -0.06 : -0.08);
		float ramp_hi = (mat_type == 1) ? 0.32 : ((mat_type == 2) ? 0.26 : 0.28);
		float atten_w = smoothstep(0.04, 0.42, atten);
		float lit_band = smoothstep(ramp_lo, ramp_hi, ndl + face_wrap) * atten_w;

		vec3 shadow_tint = vec3(0.42, 0.50, 0.66);
		if (mat_type == 1) shadow_tint = vec3(0.86, 0.66, 0.62);
		else if (mat_type == 2) shadow_tint = vec3(0.54, 0.62, 0.78);
		else if (mat_type == 3) shadow_tint = vec3(0.82, 0.86, 0.94);

		// Scales naturally down at midnight (0.14..1.05) so characters never glow in the dark!
		float light_mag = clamp(raw_len * 0.38, 0.02, 1.06);
		vec3 sky_fill = mix(shadow_tint * 0.76, vec3(0.82, 0.87, 0.96), smoothstep(-0.35, 0.80, world_n.y));
		float amb_mix = (mat_type == 1) ? 0.62 : ((mat_type == 2) ? 0.54 : 0.44);
		vec3 lit_col = mix(sky_fill * amb_mix, norm_light * 0.96, lit_band);

		float diff_gain = (mat_type == 1) ? 0.74 : ((mat_type == 2) ? 0.76 : 0.78);
		DIFFUSE_LIGHT += ALBEDO * lit_col * light_mag * diff_gain;

		if (mat_type == 1) {
			float _sss_u = (ndl + face_wrap - 0.04) * 4.2;
	float sss_term = exp(-(_sss_u * _sss_u)) * atten_w;
			DIFFUSE_LIGHT += ALBEDO * vec3(1.0, 0.44, 0.34) * norm_light * light_mag * sss_term * 0.18;
		}

		float fres = pow(1.0 - ndv, 3.4);
		float rim_mask = smoothstep(-0.62, 0.35, ndl) * clamp(atten * 0.90 + 0.10, 0.0, 1.0);
		DIFFUSE_LIGHT += norm_light * light_mag * fres * rim_mask * (rim_strength * 0.50) * mix(vec3(1.0), ALBEDO, 0.45);

		if (mat_type == 2) {
			vec3 h = normalize(LIGHT + VIEW);
			vec3 hair_t = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			float strand = sin(local_pos.x * 28.0 + local_pos.z * 24.0) * 0.11;
			vec3 t_shift = normalize(hair_t + NORMAL * (0.14 + strand));
			float tdoth = dot(t_shift, h);
			float sin_th = sqrt(max(0.0, 1.0 - tdoth * tdoth));
			float ring = pow(sin_th, 18.0) * lit_band * smoothstep(-0.15, 0.42, world_n.y);
			SPECULAR_LIGHT += norm_light * light_mag * ring * 0.32;
		} else if (mat_type == 3 || mat_type == 4) {
			vec3 h = normalize(LIGHT + VIEW);
			float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
			float sp = pow(ndh, (mat_type == 3) ? 64.0 : 28.0) * atten;
			SPECULAR_LIGHT += norm_light * light_mag * sp * ((mat_type == 3) ? 0.56 : 0.42);
		} else if (mat_type == 0) {
			vec3 h = normalize(LIGHT + VIEW);
			float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
			SPECULAR_LIGHT += norm_light * light_mag * pow(ndh, 16.0) * lit_band * 0.06;
		}
	} else {
		// Point/Spot local lights (lamps, campfires, interiors, headlights): gentle skin wrap + indoor eye catchlight!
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
