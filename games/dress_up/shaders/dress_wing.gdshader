shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 primary_color : source_color = vec4(0.66, 0.92, 1.0, 1.0);
uniform vec4 irid_color_a : source_color = vec4(1.0, 0.72, 0.92, 1.0);
uniform vec4 irid_color_b : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform float base_alpha : hint_range(0.25, 1.0) = 0.76;
uniform float shimmer_speed : hint_range(0.0, 3.0) = 1.1;
uniform float compat_scale : hint_range(0.4, 1.2) = 1.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float n_dot_v = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - n_dot_v, 1.75);

	// Delicate hairline butterfly/angel filigree veins + gossamer translucent edge
	float radial = length(local_pos.xz);
	float ang = atan(local_pos.z, abs(local_pos.x) + 0.02);
	float fine_rib = pow(abs(sin(ang * 5.0 + radial * 7.5)), 18.0);
	float sub_rib = pow(abs(cos(ang * 3.0 - radial * 11.0)), 22.0);
	float vein = clamp(fine_rib * 0.65 + sub_rib * 0.45, 0.0, 1.0);
	float outer_rim = smoothstep(0.11, 0.18, radial);

	float wave = 0.5 + 0.5 * sin(TIME * shimmer_speed + local_pos.z * 6.0 + fresnel * 3.14);
	vec3 irid = mix(primary_color.rgb, irid_color_a.rgb, clamp(fresnel * 1.15 + outer_rim * 0.35, 0.0, 1.0));
	irid = mix(irid, irid_color_b.rgb, clamp(vein * 0.55 + wave * 0.22 * fresnel, 0.0, 1.0));

	ALBEDO = irid;
	ALPHA = clamp(base_alpha - 0.10 + vein * 0.18 + fresnel * 0.20 + outer_rim * 0.12, 0.48, 0.94);
	ROUGHNESS = 0.14;
	METALLIC = 0.12;
	SPECULAR = 0.85;
	CLEARCOAT = 0.65;
	CLEARCOAT_ROUGHNESS = 0.14;
	RIM = 0.68 * compat_scale;
	RIM_TINT = 0.88;
	EMISSION = irid * (0.28 + fresnel * 0.42 + vein * 0.26) * compat_scale;
}
