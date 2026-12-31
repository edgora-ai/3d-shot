shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_col : source_color = vec3(0.95, 0.83, 0.62);
uniform vec3 accent_col : source_color = vec3(0.84, 0.69, 0.48);
uniform vec3 mortar_col : source_color = vec3(0.68, 0.56, 0.40);
uniform float tile_scale = 0.45;
uniform float rough_val = 0.84;
uniform float wall_mode = 0.0; // 0 = warm sunlit Dust2 sandstone paving, 1 = Mediterranean stucco/ashlar plaster, 2 = terracotta clay barrel tiles
uniform float floor_y = 92.0; // de_skyport deck elevation so plinth/cornice weathering aligns to true local height!

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	if (an.y >= an.x && an.y >= an.z) {
		uv_p = v_world_pos.xz * tile_scale;
	} else if (an.x >= an.z) {
		uv_p = vec2(v_world_pos.z, v_world_pos.y) * tile_scale;
	} else {
		uv_p = vec2(v_world_pos.x, v_world_pos.y) * tile_scale;
	}

	if (wall_mode > 1.5) {
		// Ribbed terracotta Mediterranean barrel roof tiles
		vec2 tuv = uv_p * vec2(2.8, 1.5);
		vec2 cid = floor(tuv);
		vec2 f = fract(tuv);
		float rib = sin(f.x * 3.14159);
		float step_line = 1.0 - smoothstep(0.03, 0.12, f.y);
		float h = hash21(cid);
		vec3 clay = mix(base_col, accent_col, h * 0.70) * (0.80 + rib * 0.26);
		ALBEDO = mix(clay, mortar_col, step_line * 0.55);
		ROUGHNESS = clamp(0.76 - rib * 0.08, 0.58, 0.92);
		METALLIC = 0.02;
	} else {
		// Natural organic sunlit Mediterranean sandstone & weathered plaster with analytic fwidth() anti-moire!
		float n_macro = vnoise(uv_p * 0.35);
		float n_mid = vnoise(uv_p * 1.45);
		vec2 fw_uv = fwidth(uv_p);
		float fw_m = max(fw_uv.x, fw_uv.y);
		float fine_fade = 1.0 - smoothstep(0.06, 0.22, fw_m);
		float n_fine = (vnoise(uv_p * 4.2) * 0.06 - 0.03) * fine_fade;
		vec2 cell_uv = uv_p * (wall_mode > 0.5 ? vec2(0.75, 1.15) : vec2(0.65, 0.65));
		if (wall_mode > 0.5) {
			cell_uv.x += mod(floor(cell_uv.y), 2.0) * 0.5;
		}
		vec2 cid = floor(cell_uv);
		vec2 f = fract(cell_uv);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		vec2 fw_c = fwidth(cell_uv);
		float seam_w = max(max(fw_c.x, fw_c.y) * 1.25, 0.018);
		float seam_fade = 1.0 - smoothstep(0.18, 0.45, max(fw_c.x, fw_c.y));
		float seam = (1.0 - smoothstep(0.012, 0.012 + seam_w, edge)) * seam_fade;
		float h = hash21(cid);

		vec3 stone = mix(base_col, accent_col, clamp(n_macro * 0.55 + h * 0.28 + n_mid * 0.22, 0.0, 1.0)) + vec3(n_fine);
		// Warm sunlit dust, grounded masonry plinth patina & weathered coastal stucco (breaks flat graybox walls!)
		if (wall_mode > 0.5) {
			float local_y = v_world_pos.y - floor_y;
			float plinth = 1.0 - smoothstep(0.15, 1.25, local_y);
			float cornice = smoothstep(3.4, 4.4, local_y) * 0.16;
			stone = mix(stone, mortar_col * 0.84, plinth * 0.36 + seam * 0.28);
			stone = mix(stone, base_col * 1.08, cornice);
		} else {
			float sand_patch = smoothstep(0.45, 0.82, n_macro);
			stone = mix(stone, base_col * 1.05, sand_patch * 0.38);
			stone = mix(stone, mortar_col, seam * 0.30 * (1.0 - sand_patch * 0.55));
		}
		ALBEDO = stone;
		ROUGHNESS = clamp(rough_val + seam * 0.08 + n_fine * 0.4, 0.64, 0.96);
		METALLIC = 0.01;
	}
}
