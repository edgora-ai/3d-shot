shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_tex = true;
uniform bool has_normal = false;
uniform vec3 bark_tint : source_color = vec3(0.62, 0.46, 0.34);
uniform float albedo_gain : hint_range(0.5, 4.0) = 1.85;
uniform vec3 moss_tint : source_color = vec3(0.28, 0.40, 0.24);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.28;
uniform float wind_sway : hint_range(0.0, 1.0) = 0.14;
uniform float roughness_val : hint_range(0.4, 1.0) = 0.88;

varying float v_height;
varying float v_ao;
varying vec3 v_world_n;
varying float v_cam_d;

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	v_height = clamp(VERTEX.y, 0.0, 1.0);
	// Remap GLB vertex-color AO gently (0.66..1.0) so upper trunks stay warm organic wood instead of burnt black!
	float raw_ao = clamp(dot(COLOR.rgb, vec3(0.3333)), 0.0, 1.0);
	v_ao = mix(0.66, 1.0, smoothstep(0.08, 0.85, raw_ao));

	// Sync subtle upper-trunk sway with tree_canopy.gdshader
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_d = length(CAMERA_POSITION_WORLD - wp);
	float far_sway = 1.0 - smoothstep(140.0, 320.0, cam_d);
	float gust = 0.68 + 0.32 * sin(TIME * 0.62 + inst_pos.x * 0.045 - inst_pos.z * 0.038);
	float slow_p = TIME * 1.25 + inst_pos.x * 0.12 + inst_pos.z * 0.09;
	float bend = v_height * v_height * wind_sway * gust * far_sway;
	VERTEX.x += sin(slow_p) * 0.030 * bend;
	VERTEX.z += cos(slow_p * 0.86 + 0.9) * 0.025 * bend;

	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_cam_d = cam_d;
}

void fragment() {
	vec3 tex_col = has_tex ? texture(albedo_tex, UV).rgb : vec3(0.56, 0.45, 0.36);
	// Preserve bark furrow contrast even on dark linear bark scans without chalky washout
	vec3 lifted = pow(max(tex_col, vec3(0.012)), vec3(0.62));
	vec3 wood = lifted * bark_tint * albedo_gain;
	// Root contact AO grounding where trunks meet earth + subtle mossy buttress base
	float root_zone = 1.0 - smoothstep(0.02, 0.20, v_height);
	float root_contact = mix(0.74, 1.0, smoothstep(0.0, 0.14, v_height));
	float up_moss = smoothstep(0.35, 0.88, v_world_n.y) * (0.35 + 0.65 * root_zone);
	wood *= root_contact;
	wood = mix(wood, mix(wood, moss_tint, 0.50), up_moss * moss_amount);
	float canopy_shade = mix(1.0, 0.88, smoothstep(0.45, 0.82, v_height));
	ALBEDO = clamp(wood * v_ao * canopy_shade, vec3(0.04), vec3(0.74));
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.14;
	if (has_normal && v_cam_d < 48.0) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.48 * (1.0 - smoothstep(32.0, 48.0, v_cam_d));
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 energy = LIGHT_COLOR / PI;
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ALBEDO * energy * max(ndl, 0.0) * ATTENUATION;
	} else {
		float wrap = clamp(ndl * 0.58 + 0.42, 0.0, 1.0);
		float atten = mix(0.32, 1.0, smoothstep(0.06, 0.76, ATTENUATION));
		float lit = smoothstep(0.10, 0.82, wrap) * atten;
		vec3 shadow_col = ALBEDO * vec3(0.54, 0.60, 0.70);
		vec3 sun_col = ALBEDO * vec3(1.16, 1.05, 0.90);
		float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0) * smoothstep(-0.1, 0.45, ndl) * atten;
		DIFFUSE_LIGHT += mix(shadow_col, sun_col, lit) * energy * (0.24 + 0.84 * lit) + energy * rim * 0.18;
	}
}
