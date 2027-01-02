shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

// Lightweight Mobile GLES3 Architectural Shader for Classic CS Maps (Dust2, Mirage, Inferno).
// Preserves color fidelity, dado bands, cobbles, roof tiles & grounding contact AO at ~15x lower fragment ALU
// (single-octave noise, single diffuse lookup, no ARM texture fetch, distance-culled cobbles).
uniform sampler2D tex_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nor  : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_arm  : filter_linear_mipmap, repeat_enable;
uniform float use_arm = 0.0;

uniform vec3 base_col   : source_color = vec3(0.88, 0.85, 0.78);
uniform vec3 accent_col : source_color = vec3(0.75, 0.72, 0.65);
uniform vec3 mortar_col : source_color = vec3(0.42, 0.40, 0.37);
uniform vec3 dado_col   : source_color = vec3(0.0, 0.0, 0.0);
uniform float dado_h    = 0.0;
uniform float tile_scale = 0.24;
uniform float rough_val = 0.82;
uniform float bump_strength = 0.45;
uniform float mat_mode = 0.0;
uniform float floor_y = 92.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 an = abs(v_world_norm);
	vec2 uv_p;
	vec3 t_u;
	vec3 t_v;
	if (an.y >= an.x && an.y >= an.z) {
		uv_p = v_world_pos.xz * tile_scale;
		t_u = vec3(1.0, 0.0, 0.0);
		t_v = vec3(0.0, 0.0, 1.0);
	} else if (an.x >= an.z) {
		uv_p = vec2(v_world_pos.z, v_world_pos.y) * tile_scale;
		t_u = vec3(0.0, 0.0, 1.0);
		t_v = vec3(0.0, 1.0, 0.0);
	} else {
		uv_p = vec2(v_world_pos.x, v_world_pos.y) * tile_scale;
		t_u = vec3(1.0, 0.0, 0.0);
		t_v = vec3(0.0, 1.0, 0.0);
	}

	vec3 tex_c = texture(tex_diff, uv_p).rgb;
	float tex_luma = dot(tex_c, vec3(0.299, 0.587, 0.114));
	float n_macro = vnoise(uv_p * 0.55);
	vec3 tint = mix(accent_col, base_col, clamp(n_macro * 0.70 + 0.16, 0.0, 1.0));
	float micro_mod = mix(0.78, 1.16, clamp(tex_luma * 1.12, 0.0, 1.0));
	vec3 col = tint * micro_mod;
	float ao_val = 1.0;
	float rough_out = clamp(rough_val, 0.44, 0.96);

	if (mat_mode > 5.5) {
		float track = smoothstep(0.35, 0.75, n_macro);
		col = mix(base_col, accent_col, track * 0.55) * mix(0.82, 1.14, tex_luma);
		rough_out = clamp(mix(0.88, 0.68, track), 0.58, 0.94);
	} else if (mat_mode > 4.5) {
		col = mix(accent_col, base_col, n_macro) * mix(vec3(0.82), vec3(1.16), tex_c);
		rough_out = 0.88;
	} else if (mat_mode > 3.5) {
		col = mix(accent_col, base_col, tex_luma) * mix(0.80, 1.14, tex_luma);
	} else if (mat_mode > 2.5) {
		float cam_d = length(VERTEX);
		vec3 far_col = mix(accent_col, base_col, clamp(n_macro * 0.65 + 0.18, 0.0, 1.0)) * mix(0.86, 1.12, tex_luma);
		if (cam_d < 24.0) {
			float cobble_fade = 1.0 - smoothstep(14.0, 24.0, cam_d);
			vec2 cuv = uv_p * vec2(14.5, 12.5);
			cuv.x += mod(floor(cuv.y), 2.0) * 0.46;
			vec2 f = fract(cuv) - 0.5;
			float d = max(abs(f.x) * 1.04, abs(f.y) * 1.12);
			float mask = 1.0 - smoothstep(0.34, 0.46, d);
			float ch = hash21(floor(cuv));
			vec3 stone_hi = mix(base_col, accent_col, clamp(ch * 0.56 + n_macro * 0.44, 0.0, 1.0)) * mix(0.84, 1.14, tex_luma);
			vec3 cob_col = mix(mortar_col, stone_hi, mix(0.55, 1.0, mask));
			col = mix(far_col, cob_col, cobble_fade);
			ao_val *= mix(1.0, mix(0.75, 1.0, mask), cobble_fade);
		} else {
			col = far_col;
		}
	} else if (mat_mode > 1.5) {
		vec2 tuv = uv_p * vec2(7.5, 4.2);
		vec2 f = fract(tuv);
		float rib = sin(f.x * 3.14159);
		float lap = smoothstep(0.0, 0.14, f.y);
		vec3 clay = mix(base_col, accent_col, hash21(floor(tuv)) * 0.6 + n_macro * 0.3) * mix(0.80, 1.16, tex_luma);
		col = mix(mortar_col * 0.72, clay * (0.78 + rib * 0.28 * lap), smoothstep(0.04, 0.18, f.y));
		rough_out = 0.68;
	} else if (mat_mode > 0.5) {
		float local_y = v_world_pos.y - floor_y;
		float contact_ao = smoothstep(0.0, 0.78, local_y);
		if (dado_h > 0.05 && local_y < dado_h + 0.08) {
			float in_dado = 1.0 - smoothstep(dado_h - 0.04, dado_h + 0.04, local_y);
			vec3 dcol = dado_col * mix(0.86, 1.12, tex_luma);
			col = mix(col, dcol, in_dado);
			rough_out = mix(rough_out, 0.52, in_dado * 0.60);
		}
		if (local_y < 0.78) {
			float grime = (1.0 - smoothstep(0.0, 0.74, local_y)) * (0.34 + 0.16 * n_macro);
			col = mix(col, mortar_col * 0.62, grime);
		}
		float sun_bleach = smoothstep(2.0, 5.8, local_y) * (0.60 + 0.40 * n_macro);
		col = mix(mortar_col * 0.78, col, mix(0.62, 1.0, contact_ao));
		col *= mix(vec3(0.95, 0.95, 0.96), vec3(1.08, 1.04, 0.97), sun_bleach);
		ao_val *= mix(0.62, 1.0, contact_ao);
	} else {
		vec2 puv = uv_p * vec2(2.2, 2.2);
		puv.x += mod(floor(puv.y), 2.0) * 0.38;
		vec2 f = fract(puv);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float seam = 1.0 - smoothstep(0.012, 0.040, edge);
		col = mix(base_col, accent_col, clamp(hash21(floor(puv)) * 0.44 + n_macro * 0.48, 0.0, 1.0)) * micro_mod;
		col = mix(col, mortar_col * 0.86, seam * 0.32);
		ao_val *= (1.0 - seam * 0.20);
	}

	vec3 n_raw = texture(tex_nor, uv_p).rgb * 2.0 - 1.0;
	vec2 np = n_raw.xy * (bump_strength * 0.72);
	vec3 wn = normalize(v_world_norm + t_u * np.x + t_v * np.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = rough_out;
	AO = ao_val;
	AO_LIGHT_AFFECT = 0.38;
	METALLIC = 0.015;
}
