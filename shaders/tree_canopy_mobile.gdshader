shader_type spatial;
render_mode cull_disabled;
// Mobile / OpenGL ES 3.0 optimized botanical canopy shader:
// Preserves Ghibli/Genshin volumetric sunlit crown shading & ocean wind sway while removing
// fwidth() derivatives, normal-map fetches, and multi-pow() per-pixel lighting stalls on mobile GPUs.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform bool has_normal = false;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_cutoff : hint_range(0.1, 0.9) = 0.36;

uniform float crown_center_y : hint_range(0.15, 0.95) = 0.64;
uniform float sphere_blend : hint_range(0.0, 1.0) = 0.82;
uniform float albedo_gain : hint_range(0.2, 1.5) = 0.62;
uniform float sat_boost : hint_range(0.7, 1.5) = 1.06;
uniform vec3 sun_tint : source_color = vec3(1.12, 1.06, 0.82);
uniform vec3 shadow_tint : source_color = vec3(0.26, 0.46, 0.54);
uniform vec3 sss_color : source_color = vec3(0.74, 0.90, 0.32);
uniform float sss_strength : hint_range(0.0, 2.0) = 0.55;
uniform vec3 hue_cool : source_color = vec3(0.86, 1.02, 1.04);
uniform vec3 hue_warm : source_color = vec3(1.12, 1.02, 0.82);
uniform float wind_sway : hint_range(0.0, 1.0) = 0.16;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.72;

varying vec3 v_tint_gain;
varying vec3 v_sphere_n;
varying float v_crown_lift;
varying float v_crown_shell;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	float tree_var = hash12(floor(inst_pos.xz * 0.45));
	vec3 v_col = mix(vec3(0.84), clamp(COLOR.rgb, vec3(0.28), vec3(1.0)), 0.58);
	v_crown_lift = clamp((VERTEX.y - 0.25) / 0.72, 0.0, 1.0);

	vec3 from_center = VERTEX - vec3(0.0, crown_center_y, 0.0);
	v_crown_shell = clamp(length(from_center) * 2.15, 0.0, 1.0);
	vec3 obj_sphere = normalize(from_center + vec3(0.0, 0.08, 0.0));
	v_sphere_n = normalize((MODEL_MATRIX * vec4(obj_sphere, 0.0)).xyz);

	float flex = max(clamp(COLOR.a, 0.0, 1.0), 0.35 * v_crown_shell);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_d = length(CAMERA_POSITION_WORLD - wp);
	float far_sway = 1.0 - smoothstep(110.0, 220.0, cam_d);
	float slow_p = TIME * 1.25 + inst_pos.x * 0.12 + inst_pos.z * 0.09;
	float amp = wind_sway * flex * far_sway;
	VERTEX.x += sin(slow_p) * 0.044 * amp;
	VERTEX.z += cos(slow_p * 0.86 + 0.9) * 0.036 * amp;

	vec3 var_tint = mix(hue_cool, hue_warm, tree_var);
	float crown_ao = mix(0.58, 1.14, smoothstep(0.14, 0.92, v_crown_shell * 0.54 + v_crown_lift * 0.46));
	v_tint_gain = v_col * var_tint * (albedo_gain * crown_ao);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	vec3 base = tex.rgb * v_tint_gain;
	float luma = dot(base, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = max(vec3(0.0), mix(vec3(luma), base, sat_boost));
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.10;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	vec3 sphere_v = normalize((VIEW_MATRIX * vec4(v_sphere_n, 0.0)).xyz);
	vec3 vol_n = normalize(mix(NORMAL, sphere_v, sphere_blend));
	float raw_ndl = dot(vol_n, LIGHT);
	vec3 light_energy = LIGHT_COLOR * 0.3183099;
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ALBEDO * light_energy * clamp(raw_ndl * 0.5 + 0.5, 0.0, 1.0) * ATTENUATION * 0.9;
	} else {
		float wrap_ndl = clamp(raw_ndl * 0.56 + 0.44, 0.0, 1.0);
		float atten = mix(0.36, 1.0, smoothstep(0.08, 0.80, ATTENUATION));
		float sun_lit = smoothstep(0.18, 0.82, wrap_ndl) * atten;
		float day_w = clamp(length(LIGHT_COLOR) * 0.36, 0.14, 1.0);
		vec3 night_sh = mix(vec3(0.24, 0.30, 0.44), shadow_tint, day_w);
		vec3 lit_albedo = ALBEDO * mix(night_sh, sun_tint, sun_lit);
		float back_v = clamp(dot(VIEW, -LIGHT), 0.0, 1.0);
		float sss_f = (back_v * back_v * 0.72 + 0.16 * v_crown_lift) * (0.30 + 0.70 * v_crown_shell) * atten * day_w;
		DIFFUSE_LIGHT += lit_albedo * light_energy * (0.16 + 0.88 * sun_lit) + ALBEDO * sss_color * light_energy * (sss_f * sss_strength * 0.82);
	}
}
