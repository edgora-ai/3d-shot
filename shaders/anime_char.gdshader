shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, diffuse_burley, specular_schlick_ggx;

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
	if (mat_type == 2) {
		float crown_grad = mix(0.86, 0.99, smoothstep(-0.22, 0.28, world_n.y));
		col = min(col, vec3(0.90)) * crown_grad;
	} else if (mat_type == 1) {
		col = min(col, vec3(0.95));
	} else if (mat_type == 0) {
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
	// Gentle luminous anime face & eye bounce floor (prevents muddy brown backlit faces while keeping highlight headroom!)
	float self_lift = (mat_type == 3) ? 0.16 : ((mat_type == 1) ? 0.14 : ((mat_type == 2) ? 0.06 : 0.025));
	EMISSION = emissive_col * emissive_strength + col * self_lift;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float atten = ATTENUATION;
	// Soft stylized anime shadow terminator; faces receive subtle front-key wrap so heroine NEVER looks dark-brown in backlight!
	float face_wrap = (mat_type == 1) ? (ndv * 0.34) : ((mat_type == 2) ? (ndv * 0.14) : (ndv * 0.08));
	float ramp_lo = (mat_type == 1) ? -0.18 : ((mat_type == 2) ? -0.06 : -0.08);
	float ramp_hi = (mat_type == 1) ? 0.32 : ((mat_type == 2) ? 0.26 : 0.28);
	float lit_band = smoothstep(ramp_lo, ramp_hi, ndl * atten + face_wrap);

	vec3 shadow_tint = vec3(0.46, 0.54, 0.70); // Crisp cool coastal shadow on cloth (shows navy folds, never black crush!)
	if (mat_type == 1) {
		shadow_tint = vec3(0.88, 0.68, 0.64); // Luminous rosy-peach anime skin shadow (ZERO muddy brown!)
	} else if (mat_type == 2) {
		shadow_tint = vec3(0.56, 0.64, 0.80); // Silky cool periwinkle shadow inside silver hair locks
	} else if (mat_type == 3) {
		shadow_tint = vec3(0.84, 0.88, 0.96);
	}

	float light_mag = clamp(length(LIGHT_COLOR) * 0.45, 0.34, 1.16);
	vec3 sky_fill = mix(shadow_tint * 0.90, vec3(0.86, 0.90, 0.98), smoothstep(-0.35, 0.80, world_n.y));
	vec3 norm_sun = LIGHT_COLOR / max(length(LIGHT_COLOR), 0.001);
	float amb_mix = (mat_type == 1) ? 0.78 : ((mat_type == 2) ? 0.70 : 0.58);
	vec3 lit_col = mix(sky_fill * amb_mix, norm_sun * 0.98, lit_band);

	float diff_gain = (mat_type == 1) ? 0.78 : ((mat_type == 2) ? 0.80 : 0.82);
	DIFFUSE_LIGHT += ALBEDO * lit_col * light_mag * diff_gain;

	// Crisp Fresnel sunlight edge rim wrapping hair silhouette & coat shoulders
	float fres = pow(1.0 - ndv, 3.6);
	float rim_mask = smoothstep(-0.18, 0.45, ndl) * clamp(atten + 0.18, 0.0, 1.0);
	DIFFUSE_LIGHT += norm_sun * light_mag * fres * rim_mask * (rim_strength * 0.52) * mix(vec3(1.0), ALBEDO, 0.45);

	// Silky anime hair angel-ring highlight & glossy eye/metallic accent specular
	if (mat_type == 2) {
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float ring = smoothstep(0.88, 0.97, ndh) * lit_band * smoothstep(-0.1, 0.4, world_n.y);
		SPECULAR_LIGHT += norm_sun * light_mag * ring * 0.28;
	} else if (mat_type == 3 || mat_type == 4) {
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float sp = pow(ndh, (mat_type == 3) ? 64.0 : 28.0) * atten;
		SPECULAR_LIGHT += norm_sun * light_mag * sp * ((mat_type == 3) ? 0.55 : 0.44);
	} else if (mat_type == 0) {
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		SPECULAR_LIGHT += norm_sun * light_mag * pow(ndh, 14.0) * lit_band * 0.14;
	}
}
