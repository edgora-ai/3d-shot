shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(1.0, 0.55, 0.72, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.68, 0.34, 0.54, 1.0);
uniform vec4 sheen_color : source_color = vec4(1.0, 0.90, 0.96, 1.0);
uniform vec4 shimmer_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float fabric_metallic : hint_range(0.0, 1.0) = 0.04;
uniform float fabric_roughness : hint_range(0.05, 1.0) = 0.42;
uniform float sheen_strength : hint_range(0.0, 1.5) = 0.46;
uniform float weave_scale : hint_range(10.0, 260.0) = 110.0;
uniform float weave_depth : hint_range(0.0, 0.35) = 0.14;
uniform float sparkle_density : hint_range(0.0, 1.0) = 0.25;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.22;
uniform float pattern_strength : hint_range(0.0, 1.0) = 0.26;
uniform int pattern_id = 0; // 0=damask, 1=polka, 2=plaid, 3=stars, 4=lace_ombre
uniform float compat_scale : hint_range(0.4, 1.2) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// UV-locked silk shading: 0% texture swimming during dance/run AND 0% grid Moire!
	vec2 uv_deriv = fwidth(UV);
	float uv_px = max(length(uv_deriv), 0.0005);
	float micro_fade = 1.0 - smoothstep(0.007, 0.028, uv_px);

	float silk_wave = sin((UV.x + UV.y) * max(36.0, weave_scale * 0.55));
	float soft_fold = sin(UV.y * 28.0 + sin(UV.x * 12.566) * 1.4) * 0.5 + 0.5;
	float thread_grain = silk_wave * micro_fade * (weave_depth * 3.0);

	// UV-anchored couture fabric pattern (5 distinct styles, zero swimming!)
	float pat = 0.0;
	if (pattern_id == 1) {
		vec2 pu = fract(UV * 16.0) - 0.5;
		pat = smoothstep(0.24, 0.14, length(pu));
	} else if (pattern_id == 2) {
		float gx = smoothstep(0.74, 0.92, abs(sin(UV.x * 37.699)));
		float gy = smoothstep(0.74, 0.92, abs(sin(UV.y * 37.699)));
		pat = clamp(gx * 0.55 + gy * 0.55, 0.0, 1.0);
	} else if (pattern_id == 3) {
		vec2 su = fract(UV * 12.0) - 0.5;
		float d4 = abs(su.x) + abs(su.y);
		float d8 = max(abs(su.x), abs(su.y));
		pat = smoothstep(0.22, 0.06, min(d4, d8 * 1.35));
	} else if (pattern_id == 4) {
		float hem = smoothstep(0.35, 0.95, fract(UV.y * 2.0));
		float scallop = smoothstep(0.25, 0.85, sin(UV.x * 62.83) * 0.5 + 0.5);
		pat = hem * (0.45 + 0.55 * scallop);
	} else {
		float brocade_u = sin(UV.x * 37.699 + UV.y * 18.85) * cos(UV.x * 37.699 - UV.y * 18.85);
		pat = smoothstep(0.32, 0.88, brocade_u);
	}
	float jacquard = pat * pattern_strength * 0.62 * (0.35 + 0.65 * micro_fade);

	float n_dot_v = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - n_dot_v, 2.25);

	vec3 col = mix(base_color.rgb, mix(base_color.rgb, shadow_tint.rgb, 0.38), clamp(-thread_grain * 0.14 + (1.0 - soft_fold) * 0.08, 0.0, 0.24));
	col = mix(col, sheen_color.rgb, jacquard * 0.34);
	col = mix(col, sheen_color.rgb, fresnel * 0.38 * sheen_strength);

	// Fine jittered fairy-dust shimmer dots (zero boxy cells!)
	vec2 sp_uv = UV * 54.0;
	vec2 sp_id = floor(sp_uv);
	vec2 sp_f = fract(sp_uv) - 0.5;
	float h1 = hash21(sp_id);
	vec2 jit = vec2(hash21(sp_id + 17.3), hash21(sp_id + 53.7)) - 0.5;
	float dot_r = smoothstep(0.22, 0.04, length(sp_f - jit * 0.52));
	float twinkle = smoothstep(1.0 - sparkle_density * 0.22, 1.0, h1) * dot_r * micro_fade;
	float spec_angle = pow(max(dot(normalize(NORMAL), normalize(VIEW + vec3(0.24, 0.68, 0.32))), 0.0), 10.0);
	float sparkle = twinkle * (0.28 + 0.72 * spec_angle);

	ALBEDO = mix(col, shimmer_color.rgb, sparkle * 0.52);
	METALLIC = clamp(fabric_metallic + jacquard * 0.16 + sparkle * 0.28, 0.0, 0.90);
	ROUGHNESS = clamp(fabric_roughness - jacquard * 0.08 - sparkle * 0.24, 0.12, 0.94);
	SPECULAR = 0.58 + clearcoat_amount * 0.26;
	CLEARCOAT = clearcoat_amount * smoothstep(0.85, 1.0, compat_scale);
	CLEARCOAT_ROUGHNESS = 0.22;

	vec3 velvet_lift = sheen_color.rgb * (fresnel * sheen_strength * 0.24 * compat_scale);
	vec3 glint_lift = shimmer_color.rgb * (sparkle * 0.45 * compat_scale);
	EMISSION = velvet_lift + glint_lift;
}
