shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.62, 0.72, 0.90, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform vec4 hair_spec_color : source_color = vec4(0.82, 0.90, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_tex = false;
uniform bool is_face = false;
uniform bool is_hair = false;
uniform float metallic_val = 0.0;
uniform float roughness_val = 0.56;
uniform float glow_strength = 0.0;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_tex) {
		col = texture(albedo_tex, v_uv).rgb;
	} else if (is_hair) {
		float grad = smoothstep(0.06, 0.90, v_uv.y);
		col *= mix(0.82, 1.08, grad);
	}
	ALBEDO = col;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	SPECULAR = is_face ? 0.04 : (metallic_val > 0.3 ? 0.80 : 0.25);
	EMISSION = col * glow_strength * 1.25;
}

void light() {
	// Calibrated Breath-of-the-Wild / Genshin cel shading (zero overexposure, crisp pastel shadows!)
	vec3 n = NORMAL;
	if (is_face) {
		n = normalize(mix(NORMAL, normalize(VIEW * 0.40 + vec3(0.0, 0.20, 0.88)), 0.45));
	}
	float ndl = dot(n, LIGHT);
	float att = is_face ? mix(0.76, 1.0, smoothstep(0.12, 0.62, ATTENUATION)) : smoothstep(0.18, 0.66, ATTENUATION);
	float cel = is_face ? smoothstep(-0.24, 0.22, ndl) * att : smoothstep(-0.08, 0.14, ndl) * att;

	// Balanced diffuse so sunlit albedo stays rich & velvety (never blown-out white!)
	vec3 lit_col = ALBEDO * 0.96;
	vec3 sh_col = ALBEDO * shadow_tint.rgb * 0.68;
	vec3 shaded = mix(sh_col, lit_col, cel);
	DIFFUSE_LIGHT += shaded * LIGHT_COLOR / PI * 0.56;

	// Subtle Genshin Angel-Ring hair sheen (tight, refined specular band!)
	if (is_hair) {
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = max(dot(NORMAL, h), 0.0);
		float ring_band = smoothstep(0.90, 0.955, ndh) * smoothstep(0.28, 0.82, v_uv.y);
		SPECULAR_LIGHT += hair_spec_color.rgb * LIGHT_COLOR * ring_band * 0.26 * att;
	} else if (metallic_val > 0.25) {
		vec3 h = normalize(LIGHT + VIEW);
		float sp = smoothstep(0.88, 0.95, dot(NORMAL, h)) * att;
		SPECULAR_LIGHT += ALBEDO * LIGHT_COLOR * sp * metallic_val * 0.42;
	}

	// Clean delicate sun-kissed silhouette rim light
	if (!is_face) {
		float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.8);
		float rim_gate = smoothstep(-0.15, 0.45, ndl) * att;
		SPECULAR_LIGHT += rim_color.rgb * LIGHT_COLOR * fresnel * rim_gate * 0.22;
	}
}
