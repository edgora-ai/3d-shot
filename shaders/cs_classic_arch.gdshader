shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// True-Color Photo-Scanned 1K PBR Triplanar Architectural Shader (Dust2, Mirage, Inferno)
// Uses grayscale photo luminance + real normal/ARM maps so chalk-white stucco, cool grey cobbles,
// dark charcoal asphalt, sage villas & lush green grass stay 100% color-faithful (ZERO orange tint bleed!).
uniform sampler2D tex_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nor  : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_arm  : filter_linear_mipmap, repeat_enable;
uniform float use_arm = 1.0;

uniform vec3 base_col   : source_color = vec3(0.88, 0.85, 0.78);
uniform vec3 accent_col : source_color = vec3(0.75, 0.72, 0.65);
uniform vec3 mortar_col : source_color = vec3(0.42, 0.40, 0.37);
uniform vec3 dado_col   : source_color = vec3(0.0, 0.0, 0.0); // Optional colored lower wall wainscot / tile band!
uniform float dado_h    = 0.0; // > 0 activates crisp painted/tiled dado band up to dado_h meters
uniform float tile_scale = 0.24;
uniform float rough_val = 0.82;
uniform float bump_strength = 0.55;
// 0 = courtyard paving / road, 1 = stucco/limestone wall with plinth & optional colored dado,
// 2 = terracotta clay barrel roof tiles, 3 = cool porphyry cobblestone,
// 4 = weathered timber / vaulted tunnel stone, 5 = desert sand dunes / lush grass hills,
// 6 = worn dark charcoal-slate asphalt roadway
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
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

	// Dual-scale photo-scanned PBR sampling using pure luminance breakup (ZERO unintended hue contamination!)
	vec3 tex_c1 = texture(tex_diff, uv_p).rgb;
	vec3 tex_c2 = texture(tex_diff, uv_p * 0.37 + vec2(0.41, 0.73)).rgb;
	float blend_t = fbm(uv_p * 0.45);
	vec3 tex_c = mix(tex_c1, tex_c2, blend_t * 0.45);
	float tex_luma = dot(tex_c, vec3(0.299, 0.587, 0.114));
	vec3 n_raw = texture(tex_nor, uv_p).rgb * 2.0 - 1.0;
	vec3 arm_s = use_arm > 0.5 ? texture(tex_arm, uv_p).rgb : vec3(1.0, rough_val, 0.02);

	float n_macro = fbm(uv_p * 0.55);
	vec3 tint = mix(accent_col, base_col, clamp(n_macro * 0.72 + 0.16, 0.0, 1.0));
	float micro_mod = mix(0.76, 1.18, clamp(tex_luma * 1.15, 0.0, 1.0));
	vec3 col = tint * micro_mod;

	vec2 extra_n = vec2(0.0);
	float ao_val = mix(0.68, 1.0, arm_s.r);
	float rough_out = clamp(mix(rough_val, arm_s.g, 0.52), 0.42, 0.96);

	if (mat_mode > 5.5) {
		// Worn weathered charcoal-slate asphalt road with sandy dust curb feathering & tire-track polish!
		float track = smoothstep(0.35, 0.75, n_macro);
		float edge_dust = smoothstep(0.55, 0.90, fbm(uv_p * 1.45));
		col = mix(base_col, accent_col, track * 0.55) * mix(0.80, 1.16, tex_luma);
		col = mix(col, mortar_col, edge_dust * 0.34);
		rough_out = clamp(mix(0.88, 0.66, track), 0.58, 0.94);
	} else if (mat_mode > 4.5) {
		// Natural landscape (desert sand dunes OR lush Tuscan green grass hills) preserving photo color richness!
		float rip = sin(uv_p.x * 4.6 + n_macro * 4.0) * 0.5 + 0.5;
		col = mix(accent_col, base_col, clamp(rip * 0.32 + n_macro * 0.68, 0.0, 1.0)) * mix(vec3(0.80), vec3(1.18), tex_c);
		extra_n = vec2(cos(uv_p.x * 4.6 + n_macro * 4.0) * 0.14, 0.0);
		rough_out = 0.88;
	} else if (mat_mode > 3.5) {
		// Weathered cedar timber / cool vaulted tunnel stone
		col = mix(accent_col, base_col, tex_luma) * mix(0.78, 1.16, tex_luma);
		rough_out = clamp(rough_val + (0.5 - tex_luma) * 0.18, 0.58, 0.95);
	} else if (mat_mode > 2.5) {
		// Authentic ~15cm European cool blue-grey granite porphyry cobblestones with analytic fwidth() anti-moire band-limiting!
		float cam_d = length(VERTEX);
		vec2 cuv = uv_p * vec2(14.5, 12.5);
		vec2 fw_v = fwidth(cuv);
		float fw = max(fw_v.x, fw_v.y);
		float aa_fade = 1.0 - smoothstep(0.14, 0.42, fw);
		float cobble_fade = min(1.0 - smoothstep(18.0, 42.0, cam_d), aa_fade);
		cuv.x += mod(floor(cuv.y), 2.0) * 0.46;
		vec2 f = fract(cuv) - 0.5;
		float box_d = max(abs(f.x) * 1.04, abs(f.y) * 1.12);
		float d = mix(box_d, length(f * vec2(1.0, 1.08)), 0.30);
		float edge_w = clamp(fw * 0.85 + 0.045, 0.055, 0.24);
		float mask = 1.0 - smoothstep(0.41 - edge_w, 0.41 + edge_w, d);
		float ch = hash21(floor(cuv));
		vec3 stone_hi = mix(base_col, accent_col, clamp(ch * 0.56 + n_macro * 0.44, 0.0, 1.0)) * mix(0.84, 1.14, tex_luma);
		vec3 cob_col = mix(mortar_col, stone_hi, mix(0.50, 1.0, mask));
		vec3 far_col = mix(accent_col, base_col, clamp(n_macro * 0.65 + 0.18, 0.0, 1.0)) * mix(0.86, 1.12, tex_luma);
		col = mix(far_col, cob_col, cobble_fade);
		extra_n = f * (1.0 - mask) * (0.78 * cobble_fade);
		ao_val *= mix(1.0, mix(0.70, 1.0, mask), cobble_fade);
		rough_out = clamp(mix(0.84, mix(0.90, 0.60 + ch * 0.14, mask), cobble_fade), 0.52, 0.94);
	} else if (mat_mode > 1.5) {
		// Rich corrugated crimson/terracotta clay barrel roof tiles
		vec2 tuv = uv_p * vec2(7.5, 4.2);
		vec2 f = fract(tuv);
		float rib = sin(f.x * 3.14159);
		float lap = smoothstep(0.0, 0.14, f.y);
		float ch = hash21(floor(tuv));
		vec3 clay = mix(base_col, accent_col, ch * 0.65 + n_macro * 0.30) * mix(0.78, 1.18, tex_luma);
		col = clay * (0.76 + rib * 0.30 * lap);
		col = mix(mortar_col * 0.72, col, smoothstep(0.04, 0.18, f.y));
		extra_n = vec2(-cos(f.x * 3.14159) * 0.55, (1.0 - lap) * 0.45);
		rough_out = clamp(0.72 - rib * 0.12, 0.48, 0.88);
	} else if (mat_mode > 0.5) {
		// Architectural plaster / dressed limestone wall + optional colored lower wainscot/tile dado + weathering!
		float local_y = v_world_pos.y - floor_y;
		float contact_ao = smoothstep(0.0, 0.78, local_y);
		float wxz = v_world_pos.x + v_world_pos.z;
		float drip = fbm(vec2(wxz * 0.65, local_y * 0.22));
		// Wall-floor rising damp & street-dust grime band (local_y < 0.65m)
		float grime_n = fbm(vec2(wxz * 1.45, local_y * 2.2));
		float grime_band = (1.0 - smoothstep(0.0, 0.68, local_y)) * (0.45 + 0.55 * grime_n);
		// Subtle chipped-plaster roughness & undercoat breakup on upper stucco
		float chip_n = fbm(uv_p * 1.85 + vec2(3.7, 1.9));
		float chip_mask = smoothstep(0.64, 0.82, chip_n) * smoothstep(0.45, 1.4, local_y);
		if (dado_h > 0.05 && local_y < dado_h + 0.08) {
			float in_dado = 1.0 - smoothstep(dado_h - 0.04, dado_h + 0.04, local_y);
			float trim_line = smoothstep(dado_h - 0.14, dado_h - 0.04, local_y) * in_dado;
			vec2 dgrid = uv_p * vec2(5.5, 5.5);
			vec2 df = fract(dgrid);
			float dseam = 1.0 - smoothstep(0.03, 0.09, min(min(df.x, 1.0 - df.x), min(df.y, 1.0 - df.y)));
			vec3 dcol = mix(dado_col, dado_col * 0.76, dseam * 0.45) * mix(0.84, 1.14, tex_luma);
			dcol = mix(dcol, mortar_col * 0.85, trim_line * 0.55);
			col = mix(col, dcol, in_dado);
			rough_out = mix(rough_out, 0.48, in_dado * 0.65);
			chip_mask *= (1.0 - in_dado * 0.85);
		}
		// Apply chipped plaster exposure, grime grounding & warm Mediterranean sunlit upper stucco bounce
		col = mix(col, mortar_col * 1.18, chip_mask * 0.28);
		col = mix(col, mortar_col * 0.62, grime_band * 0.42);
		col = mix(mortar_col * 0.78, col, mix(0.62, 1.0, contact_ao));
		float sun_bleach = smoothstep(2.0, 5.8, local_y) * (0.62 + 0.38 * n_macro);
		col *= mix(vec3(0.95, 0.95, 0.96), vec3(1.09, 1.05, 0.98), sun_bleach) * (1.0 - drip * 0.065);
		ao_val *= mix(0.60, 1.0, contact_ao) * (1.0 - grime_band * 0.18);
		rough_out = clamp(rough_out + grime_band * 0.14 + chip_mask * 0.10, 0.44, 0.97);
		extra_n += vec2(chip_mask * 0.22, -grime_band * 0.14);
	} else {
		// Clean pale travertine / limestone courtyard paving slabs with crisp mortar bevels
		vec2 puv = uv_p * vec2(2.2, 2.2);
		puv.x += mod(floor(puv.y), 2.0) * 0.38;
		vec2 f = fract(puv);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float seam = 1.0 - smoothstep(0.010, 0.038, edge);
		float ch = hash21(floor(puv));
		col = mix(base_col, accent_col, clamp(ch * 0.44 + n_macro * 0.48, 0.0, 1.0)) * micro_mod;
		col = mix(col, mortar_col * 0.88, seam * 0.34);
		ao_val *= (1.0 - seam * 0.22);
	}

	vec2 np = (n_raw.xy * bump_strength + extra_n * 0.45);
	vec3 wn = normalize(v_world_norm + t_u * np.x + t_v * np.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = rough_out;
	AO = ao_val;
	AO_LIGHT_AFFECT = 0.42;
	METALLIC = 0.015;
}
