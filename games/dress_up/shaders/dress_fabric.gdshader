shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(1.0, 0.55, 0.72, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.68, 0.34, 0.54, 1.0);
uniform vec4 sheen_color : source_color = vec4(1.0, 0.90, 0.96, 1.0);
uniform vec4 shimmer_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float fabric_metallic : hint_range(0.0, 1.0) = 0.04;
uniform float fabric_roughness : hint_range(0.05, 1.0) = 0.44;
uniform float sheen_strength : hint_range(0.0, 1.5) = 0.42;
uniform float weave_scale : hint_range(10.0, 260.0) = 110.0;
uniform float weave_depth : hint_range(0.0, 0.35) = 0.14;
uniform float sparkle_density : hint_range(0.0, 1.0) = 0.25;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.22;
uniform float pattern_strength : hint_range(0.0, 1.0) = 0.26;
uniform float compat_scale : hint_range(0.4, 1.2) = 1.0;

varying vec3 local_pos;
varying vec3 local_nrm;
varying vec3 view_pos;
varying vec3 view_x_axis;
varying vec3 view_y_axis;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	local_pos = VERTEX;
	local_nrm = normalize(NORMAL);
	view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_x_axis = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	view_y_axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	// Distance-attenuated triplanar silk/twill weave (crisp up close, smooth & alias-free at distance)
	float cam_dist = length(view_pos);
	float micro_fade = clamp(1.25 - cam_dist * 0.22, 0.24, 1.0);
	vec3 blend_w = abs(local_nrm);
	blend_w = blend_w / max(blend_w.x + blend_w.y + blend_w.z, 0.001);

	vec2 uv_xy = local_pos.xy * weave_scale;
	vec2 uv_xz = local_pos.xz * weave_scale;
	vec2 uv_yz = local_pos.yz * weave_scale;

	float tw_x = sin(uv_xz.x * 6.28318 + uv_xz.y * 3.14159) * 0.5 + 0.5;
	float tw_y = sin(uv_xy.x * 6.28318 - uv_xy.y * 3.14159) * 0.5 + 0.5;
	float weft = sin((local_pos.y + local_pos.x * 0.5) * weave_scale * 6.28318) * 0.5 + 0.5;

	float weave_x = (mix(tw_x, tw_y, blend_w.z) * 2.0 - 1.0) * micro_fade;
	float weave_y = (mix(weft, sin(uv_yz.x * 6.28318) * 0.5 + 0.5, blend_w.x) * 2.0 - 1.0) * micro_fade;
	float thread_grain = (weave_x * 0.5 + weave_y * 0.5);

	// Delicate damask brocade pattern (soft contrast along garment curvature)
	float ang = atan(local_pos.z, local_pos.x);
	float jacquard = sin(ang * 12.0 + local_pos.y * 30.0) * sin(ang * 6.0 - local_pos.y * 22.0);
	float diamond_lace = smoothstep(0.42, 0.92, jacquard) * pattern_strength * 0.68;

	// Build tangent basis directly from view-projected object axes (needs zero mesh tangents)
	vec3 n = normalize(NORMAL);
	vec3 tx = view_x_axis - n * dot(view_x_axis, n);
	if (length(tx) < 0.001) {
		tx = view_y_axis - n * dot(view_y_axis, n);
	}
	tx = normalize(tx);
	vec3 ty = normalize(cross(n, tx));
	NORMAL = normalize(n + (tx * weave_x + ty * weave_y) * weave_depth);

	float n_dot_v = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - n_dot_v, 2.35);

	// Satin crease depth: rich berry/lavender warmth instead of flat chalky plastic
	vec3 col = mix(base_color.rgb, mix(base_color.rgb, shadow_tint.rgb, 0.45), clamp(-thread_grain * 0.12, 0.0, 0.24));
	col = mix(col, sheen_color.rgb, diamond_lace * 0.34);
	col = mix(col, sheen_color.rgb, fresnel * 0.36 * sheen_strength);

	// Round micro pearl/gold twinkle flecks (smooth circular dots instead of square grid cells)
	vec3 sp_coord = local_pos * 88.0;
	float cell_rand = hash31(floor(sp_coord));
	float dot_shape = smoothstep(0.32, 0.06, length(fract(sp_coord) - 0.5));
	float twinkle = smoothstep(1.0 - sparkle_density * 0.16, 1.0, cell_rand) * dot_shape * micro_fade;
	float spec_angle = pow(max(dot(NORMAL, normalize(VIEW + vec3(0.24, 0.68, 0.32))), 0.0), 10.0);
	float sparkle = twinkle * (0.28 + 0.72 * spec_angle);

	ALBEDO = mix(col, shimmer_color.rgb, sparkle * 0.48);
	METALLIC = clamp(fabric_metallic + diamond_lace * 0.18 + sparkle * 0.32, 0.0, 0.92);
	ROUGHNESS = clamp(fabric_roughness + thread_grain * 0.06 - diamond_lace * 0.09 - sparkle * 0.24, 0.10, 0.94);
	SPECULAR = 0.56 + clearcoat_amount * 0.32;
	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = 0.22;
	RIM = sheen_strength * 0.58 * compat_scale;
	RIM_TINT = 0.68;

	// Velvet & pearlescent emission lift preserves fabric richness consistently on Metal and OpenGL
	vec3 velvet_lift = sheen_color.rgb * (fresnel * sheen_strength * 0.22 * compat_scale);
	vec3 glint_lift = shimmer_color.rgb * (sparkle * 0.44 * compat_scale);
	EMISSION = velvet_lift + glint_lift;
}
