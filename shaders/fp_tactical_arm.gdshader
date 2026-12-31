shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

// Tailored Welded PBR Tactical Ripstop Sleeves + Stitched Wrist Cuff + Carbon-Knuckle Gloves!
// Uses true unstretched cylindrical UV2 (|X|, circumference_angle) for crisp woven ripstop fabric & cloth folds!
uniform sampler2D tex_fabric_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_fabric_nor  : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 sleeve_col : source_color = vec3(0.14, 0.21, 0.30);
uniform vec3 cuff_col   : source_color = vec3(0.24, 0.52, 0.66);
uniform vec3 glove_col  : source_color = vec3(0.11, 0.12, 0.14);
uniform float cuff_emit = 0.04;

varying float v_arm_x;
varying float v_arm_ang;

void vertex() {
	v_arm_x = UV2.x;   // Exact rest-pose |X| (meters) baked per-loop in Blender!
	v_arm_ang = UV2.y; // True unstretched cylindrical angle [0..1] around forearm circumference!
}

void fragment() {
	// Tailored wider ribbed tactical wrist cuff (matches sculpted USP-T cuff silhouette across rifles & pistols!)
	float in_cuff = smoothstep(0.504, 0.508, v_arm_x) * (1.0 - smoothstep(0.536, 0.540, v_arm_x));
	float cuff_pipe = (smoothstep(0.500, 0.504, v_arm_x) * (1.0 - smoothstep(0.504, 0.508, v_arm_x)))
		+ (smoothstep(0.536, 0.540, v_arm_x) * (1.0 - smoothstep(0.540, 0.544, v_arm_x)));
	float in_glove = smoothstep(0.540, 0.544, v_arm_x);
	float knuckle_band = smoothstep(0.588, 0.596, v_arm_x) * (1.0 - smoothstep(0.606, 0.614, v_arm_x));

	// Crisp woven tactical ripstop grid + deep tailored diagonal combat-jacket creases & forearm seam relief!
	float a_rad = v_arm_ang * 6.2831853;
	vec2 fuv = vec2(v_arm_x * 18.0, sin(a_rad) * 1.25 + cos(a_rad) * 0.72);
	vec2 fuv2 = vec2(v_arm_x * 7.5 + 0.31, cos(a_rad) * 1.05 - sin(a_rad) * 0.60);
	vec3 tex_d = mix(texture(tex_fabric_diff, fuv).rgb, texture(tex_fabric_diff, fuv2).rgb, 0.40);
	float luma = dot(tex_d, vec3(0.299, 0.587, 0.114));
	float grain = mix(0.64, 1.36, clamp(luma * 1.24, 0.0, 1.0));
	float cloth_fold = sin(v_arm_x * 52.0 + a_rad * 2.0) * 0.19 + cos(v_arm_x * 30.0 - a_rad * 3.0) * 0.13 + sin(v_arm_x * 84.0 + a_rad * 1.0) * 0.06;
	float ripstop = (smoothstep(0.84, 0.98, abs(sin(v_arm_x * 195.0))) + smoothstep(0.84, 0.98, abs(sin(a_rad * 22.0)))) * 0.065;
	float seam_line = smoothstep(0.95, 0.995, cos(a_rad - 1.15)) * (1.0 - in_glove) * 0.28;
	float cuff_rib = sin(a_rad * 42.0) * 0.09 + smoothstep(0.82, 0.96, abs(sin(v_arm_x * 320.0))) * 0.07;

	vec3 slv = sleeve_col * grain * (1.0 + cloth_fold + ripstop) * (1.0 - seam_line);
	// Strictly cohesive matte dark charcoal Kevlar gloves (ZERO pale grey/blue knuckle blowout!)
	vec3 knuckle_col = glove_col * 1.12;
	vec3 glv = mix(glove_col * mix(0.88, 1.10, luma), knuckle_col, knuckle_band * 0.45);
	vec3 col = mix(slv, glv, in_glove);
	col = mix(col, cuff_col * mix(0.84, 1.16, luma) * (1.0 + cuff_rib), in_cuff);
	col = mix(col, vec3(0.03, 0.04, 0.05), clamp(cuff_pipe * 0.90, 0.0, 0.90));

	// Matte fabric Fresnel sheen on sleeve ONLY (ZERO sky-specular lobe on Kevlar gloves!)
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.8);
	col += (col * 0.28 + vec3(0.018)) * fres * (1.0 - in_glove);

	ALBEDO = col;
	NORMAL_MAP = texture(tex_fabric_nor, fuv).rgb;
	NORMAL_MAP_DEPTH = mix(1.45, 0.28, in_glove);
	SPECULAR = mix(0.28, 0.12, in_glove);
	ROUGHNESS = clamp(mix(0.88, mix(0.92, 0.84, knuckle_band), in_glove) * (1.0 - in_cuff * 0.12), 0.76, 0.97);
	METALLIC = 0.02;
	EMISSION = cuff_col * (in_cuff * cuff_emit);
}
