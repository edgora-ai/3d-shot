shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_normal = true;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.32;
uniform float alpha_cutoff : hint_range(0.1, 0.9) = 0.42;

// Bespoke artistic botanical palette per species (Ghibli / BotW / Tidefall cinematic grading!)
uniform float albedo_gain : hint_range(0.2, 1.5) = 0.58;
uniform float sat_boost : hint_range(0.7, 1.5) = 1.12;
uniform vec3 sun_tint : source_color = vec3(1.06, 1.02, 0.84);
uniform vec3 shadow_tint : source_color = vec3(0.22, 0.42, 0.48);
uniform vec3 sss_color : source_color = vec3(0.72, 0.88, 0.28);
uniform float sss_strength : hint_range(0.0, 2.0) = 0.45;
uniform vec3 hue_cool : source_color = vec3(0.86, 1.02, 1.04);
uniform vec3 hue_warm : source_color = vec3(1.12, 1.02, 0.82);
uniform float wind_sway : hint_range(0.0, 1.0) = 0.16;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.72;

varying float tree_var;
varying float crown_lift;
varying vec3 v_col;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	tree_var = hash12(floor(inst_pos.xz * 0.5));
	v_col = COLOR.rgb;
	crown_lift = clamp(VERTEX.y, 0.0, 1.0);

	// Organic dual-frequency ocean wind: whole-crown slow sway + near-field outer leaf flutter (attenuated at distance to prevent sub-pixel shimmer!)
	float flex = clamp(COLOR.a, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_d = length(CAMERA_POSITION_WORLD - wp);
	float near_flutter = 1.0 - smoothstep(32.0, 78.0, cam_d);
	float far_sway = 1.0 - smoothstep(140.0, 320.0, cam_d);
	float gust = 0.68 + 0.32 * sin(TIME * 0.62 + inst_pos.x * 0.045 - inst_pos.z * 0.038);
	float slow_p = TIME * 1.25 + inst_pos.x * 0.12 + inst_pos.z * 0.09;
	float fast_p = TIME * 3.10 + wp.x * 1.45 + wp.z * 1.25 + wp.y * 0.9;
	float amp = wind_sway * flex * gust;
	VERTEX.x += (sin(slow_p) * 0.052 * far_sway + sin(fast_p) * 0.015 * near_flutter) * amp;
	VERTEX.z += (cos(slow_p * 0.86 + 0.9) * 0.044 * far_sway + cos(fast_p * 0.92) * 0.013 * near_flutter) * amp;
	VERTEX.y += sin(fast_p * 1.15) * 0.009 * near_flutter * amp;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	// Subtle per-tree hue/warmth diversity + rich cinematic botanical exposure (ZERO washed-out pastel mint!)
	vec3 var_tint = mix(hue_cool, hue_warm, tree_var);
	// Crown height shading: richer deeper canopy belly -> warm sunlit crown crest!
	float crown_grad = mix(0.76, 1.08, smoothstep(0.35, 0.92, crown_lift));
	vec3 base = tex.rgb * v_col * var_tint * (albedo_gain * crown_grad);
	float luma = dot(base, vec3(0.2126, 0.7152, 0.0722));
	base = max(vec3(0.0), mix(vec3(luma), base, sat_boost));

	ALBEDO = base;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.12;

	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}

void light() {
	// True outward spherical canopy normal already restored in fragment(); sculptural daylight crown shading!
	vec3 view_up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 soft_n = normalize(mix(NORMAL, view_up, 0.12));

	float raw_ndl = dot(soft_n, LIGHT);
	// Sculptural Ghibli / Tidefall wrapped canopy volume: keep self-shadowed foliage clean & velvety (NEVER pitch black!)
	float wrap_ndl = clamp(raw_ndl * 0.62 + 0.38, 0.0, 1.0);
	float atten = mix(0.28, 1.0, smoothstep(0.05, 0.72, ATTENUATION));
	float sun_lit = smoothstep(0.22, 0.80, wrap_ndl) * atten;

	vec3 lit_albedo = ALBEDO * mix(shadow_tint, sun_tint, sun_lit);

	// Backlit stained-glass subsurface sun translucency through outer sunlit leaves!
	float back_view = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.5);
	float sss_factor = back_view * (0.30 + 0.70 * crown_lift) * smoothstep(0.08, 0.68, ATTENUATION);
	vec3 sss = ALBEDO * sss_color * sss_factor * sss_strength;

	// Crisp golden sunlit silhouette rim giving 3D separation against hills & sky!
	float fresnel = pow(1.0 - max(dot(soft_n, VIEW), 0.0), 3.1);
	float rim = fresnel * smoothstep(-0.05, 0.50, raw_ndl) * smoothstep(0.15, 0.78, ATTENUATION);

	vec3 light_energy = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lit_albedo * light_energy * (0.18 + 0.82 * sun_lit) + sss * light_energy + LIGHT_COLOR * rim * 0.10;
}
