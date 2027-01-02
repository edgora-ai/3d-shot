shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_add;

uniform vec3 bell_color : source_color = vec3(0.45, 0.88, 1.0);
uniform vec3 core_color : source_color = vec3(0.95, 0.36, 0.78);
uniform float pulse_speed = 1.65;

varying float v_height;
varying float v_radial;
varying float v_kind; // 0 = outer bell, 1 = inner core/organs, 2 = trailing tentacles

void vertex() {
	v_kind = UV2.x;
	v_height = UV.y;
	v_radial = UV.x;
	float phase = TIME * pulse_speed + MODEL_MATRIX[3].x * 0.23 + MODEL_MATRIX[3].z * 0.19;
	float pulse = sin(phase);
	if (v_kind < 0.5) {
		// Organic radial bell contraction + gentle vertical undulation
		float rim = 1.0 - v_height;
		float expand = 1.0 + 0.16 * pulse * rim * rim;
		VERTEX.xz *= expand;
		VERTEX.y += 0.08 * cos(phase) * rim;
	} else if (v_kind > 1.5) {
		// Delicate multi-frequency trailing tentacle ribbons swaying in ocean currents
		float lag = v_height * 3.8;
		float sway = v_height * v_height;
		VERTEX.x += sin(phase - lag + VERTEX.z * 2.5) * 0.28 * sway;
		VERTEX.z += cos(phase * 0.85 - lag + VERTEX.x * 2.5) * 0.24 * sway;
		VERTEX.xz *= 1.0 + 0.12 * pulse * (1.0 - v_height);
	} else {
		// Glowing inner core pulses softly with the bell
		VERTEX *= 1.0 + 0.07 * pulse;
	}
}

void fragment() {
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	if (v_kind < 0.5) {
		// Translucent glowing bell dome with radial bioluminescent ribs & lacy scalloped rim
		float ribs = 0.5 + 0.5 * sin(v_radial * TAU * 16.0);
		float spot = pow(ribs, 3.0) * smoothstep(0.1, 0.8, 1.0 - v_height);
		float rim_glow = (1.0 - smoothstep(0.0, 0.35, v_height));
		vec3 col = mix(bell_color * 0.65, vec3(0.86, 0.97, 1.0), fresnel * 0.8 + rim_glow * 0.5);
		col += core_color * (0.28 * smoothstep(0.45, 0.95, v_height));
		ALBEDO = col;
		EMISSION = col * (0.75 + 0.85 * fresnel + 0.45 * spot);
		ALPHA = clamp(0.14 + 0.58 * fresnel + 0.26 * rim_glow + 0.16 * spot, 0.0, 0.88);
	} else if (v_kind < 1.5) {
		// Iconic glowing magenta-pink moon jellyfish internal clover rings!
		vec3 col = mix(core_color, vec3(1.0, 0.68, 0.92), fresnel);
		ALBEDO = col;
		EMISSION = col * 1.85;
		ALPHA = clamp(0.48 + 0.45 * fresnel, 0.0, 0.92);
	} else {
		// Delicate gossamer glowing tentacles fading smoothly at tips
		float fade = (1.0 - smoothstep(0.25, 1.0, v_height)) * smoothstep(0.0, 0.08, v_height);
		float shimmer = 0.72 + 0.28 * sin(v_height * 18.0 - TIME * 3.5);
		vec3 col = mix(core_color * 0.85, bell_color, smoothstep(0.0, 0.75, v_height));
		ALBEDO = col;
		EMISSION = col * (1.25 * shimmer);
		ALPHA = clamp(fade * (0.42 + 0.45 * fresnel), 0.0, 0.82);
	}
}
