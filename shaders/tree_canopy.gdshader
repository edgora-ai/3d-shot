shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_normal = true;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.16;
uniform float alpha_cutoff : hint_range(0.1, 0.9) = 0.36;

// Bespoke painterly botanical volumetric canopy shading (Studio Ghibli / Genshin / Ghost of Tsushima!)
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

varying float tree_var;
varying float crown_lift;
varying float crown_shell;
varying vec3 v_col;
varying vec3 v_sphere_n;
varying float v_dapple;
varying float v_cam_d;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	tree_var = hash12(floor(inst_pos.xz * 0.45));
	// Remap GLB leaf vertex color softly so shadowed inner cards don't collapse to black!
	v_col = mix(vec3(0.84), clamp(COLOR.rgb, vec3(0.28), vec3(1.0)), 0.58);
	crown_lift = clamp((VERTEX.y - 0.25) / 0.72, 0.0, 1.0);

	// TRUE volumetric outward spherical canopy normal (eliminates flat paper-card checkerboard flicker!)
	vec3 from_center = VERTEX - vec3(0.0, crown_center_y, 0.0);
	crown_shell = clamp(length(from_center) * 2.15, 0.0, 1.0);
	vec3 obj_sphere = normalize(from_center + vec3(0.0, 0.08, 0.0));
	v_sphere_n = normalize((MODEL_MATRIX * vec4(obj_sphere, 0.0)).xyz);

	// Organic dual-frequency ocean breeze + gentle leaf flutter
	float flex = max(clamp(COLOR.a, 0.0, 1.0), 0.35 * crown_shell);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_d = length(CAMERA_POSITION_WORLD - wp);
	float near_flutter = 1.0 - smoothstep(34.0, 82.0, cam_d);
	float far_sway = 1.0 - smoothstep(140.0, 320.0, cam_d);
	float gust = 0.68 + 0.32 * sin(TIME * 0.62 + inst_pos.x * 0.045 - inst_pos.z * 0.038);
	float slow_p = TIME * 1.25 + inst_pos.x * 0.12 + inst_pos.z * 0.09;
	float fast_p = TIME * 3.05 + wp.x * 1.45 + wp.z * 1.25 + wp.y * 0.9;
	float amp = wind_sway * flex * gust;
	VERTEX.x += (sin(slow_p) * 0.048 * far_sway + sin(fast_p) * 0.015 * near_flutter) * amp;
	VERTEX.z += (cos(slow_p * 0.86 + 0.9) * 0.040 * far_sway + cos(fast_p * 0.92) * 0.013 * near_flutter) * amp;
	VERTEX.y += sin(fast_p * 1.15) * 0.008 * near_flutter * amp;
	vec3 wp_final = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_dapple = vnoise2(wp_final.xz * 0.55 + wp_final.y * 0.35);
	v_cam_d = cam_d;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// Derivative-assisted mipmap alpha preservation keeps distant crowns lush & full instead of thinning into noisy sticks
	float mip_boost = 1.0 + 0.30 * min(length(fwidth(UV)) * 28.0, 1.0);
	ALPHA = clamp(tex.a * mip_boost, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	// Painterly crown color grading: cool sculpted core -> sunlit dappled golden outer clusters (per-vertex dapple!)
	vec3 var_tint = mix(hue_cool, hue_warm, tree_var);
	float crown_ao = mix(0.56, 1.14, smoothstep(0.14, 0.92, crown_shell * 0.54 + crown_lift * 0.46));
	float cluster_var = mix(0.89, 1.12, v_dapple);
	vec3 base = tex.rgb * v_col * var_tint * (albedo_gain * crown_ao * cluster_var);
	float luma = dot(base, vec3(0.2126, 0.7152, 0.0722));
	base = max(vec3(0.0), mix(vec3(luma), base, sat_boost));

	ALBEDO = base;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.14;

	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (has_normal && normal_strength > 0.01 && v_cam_d < 48.0) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength * (1.0 - smoothstep(32.0, 48.0, v_cam_d));
	}
}

void light() {
	// Blend 80% TRUE outward spherical crown normal with 20% leaf normal -> sculptural painterly 3D canopy volume!
	vec3 sphere_v = normalize((VIEW_MATRIX * vec4(v_sphere_n, 0.0)).xyz);
	vec3 view_up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 vol_n = normalize(mix(NORMAL, sphere_v, sphere_blend));
	vol_n = normalize(mix(vol_n, view_up, 0.14));

	float raw_ndl = dot(vol_n, LIGHT);
	vec3 light_energy = LIGHT_COLOR / PI;
	if (!LIGHT_IS_DIRECTIONAL) {
		// Physical falloff for point/spot lamps at night (zero washed-out ambient floor!)
		float p_lit = clamp(raw_ndl * 0.5 + 0.5, 0.0, 1.0) * ATTENUATION;
		DIFFUSE_LIGHT += ALBEDO * light_energy * p_lit * 0.95;
	} else {
		// Soft Ghibli / Genshin wrapped crown shading with deeper cool-teal canopy core contrast!
		float wrap_ndl = clamp(raw_ndl * 0.56 + 0.44, 0.0, 1.0);
		float atten = mix(0.34, 1.0, smoothstep(0.08, 0.80, ATTENUATION));
		float sun_lit = smoothstep(0.18, 0.82, wrap_ndl) * atten;
		// Extra sunlit warmth on upper outer crown crest
		float crest_glow = smoothstep(0.45, 0.95, crown_lift) * smoothstep(0.25, 0.85, sun_lit);

		float day_w = clamp(length(LIGHT_COLOR) * 0.36, 0.14, 1.0);
		vec3 night_sh = mix(vec3(0.24, 0.30, 0.44), shadow_tint, day_w);
		vec3 lit_albedo = ALBEDO * mix(night_sh, sun_tint, sun_lit);
		lit_albedo *= (1.0 + 0.14 * crest_glow);

		// Backlit stained-glass subsurface translucency through sunlit outer foliage (attenuated naturally at night!)
		float back_view = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.3);
		float sss_factor = (back_view * 0.82 + 0.18 * crest_glow) * (0.28 + 0.72 * crown_shell) * smoothstep(0.06, 0.72, ATTENUATION) * day_w;
		vec3 sss = ALBEDO * sss_color * sss_factor * sss_strength;

		// Crisp sunlit silhouette rim divided by PI so canopy edges never over-bloom!
		float fresnel = pow(1.0 - max(dot(vol_n, VIEW), 0.0), 2.8);
		float rim = fresnel * smoothstep(-0.08, 0.48, raw_ndl) * smoothstep(0.12, 0.76, ATTENUATION);

		DIFFUSE_LIGHT += lit_albedo * light_energy * (0.14 + 0.90 * sun_lit) + sss * light_energy + light_energy * rim * 0.28;
	}
}
