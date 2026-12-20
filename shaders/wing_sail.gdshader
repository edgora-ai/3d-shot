shader_type spatial;
render_mode cull_disabled;

uniform vec3 silk_core : source_color = vec3(0.08, 0.72, 0.78);
uniform vec3 silk_edge : source_color = vec3(0.96, 0.94, 0.84);
uniform vec3 trim_gold : source_color = vec3(0.96, 0.74, 0.32);
uniform vec3 energy_glow : source_color = vec3(0.38, 0.98, 1.0);

varying vec2 w_uv;
varying float flutter;

void vertex() {
	w_uv = UV;
	// Subtle aerodynamic fabric flutter increasing toward the trailing edge & wingtip
	float tip = UV.x;
	float trail = UV.y;
	flutter = sin(TIME * 11.5 - tip * 5.2 - trail * 4.0) * 0.045 * trail * (0.25 + 0.75 * tip);
	VERTEX.y += flutter;
}

void fragment() {
	float span = w_uv.x; // 0 = shoulder root, 1 = outer wingtip
	float chord = w_uv.y; // 0 = leading spar, 1 = scalloped feathered trailing edge

	// Feathered notched trailing edge silhouette (12 layered sail-feather vanes!)
	float vane_pos = span * 11.0;
	float vane_f = fract(vane_pos);
	float vane_arch = sin(vane_f * PI);
	float trail_cut = 1.0 - 0.24 * (1.0 - vane_arch) * smoothstep(0.15, 0.9, span);
	float tip_taper = 1.0 - pow(max(0.0, span - 0.78) / 0.22, 1.8) * 0.65;
	if (chord > trail_cut * tip_taper) {
		discard;
	}

	// Feather rib seams, woven sail texture & gilded ornamental leading border
	float rib = 1.0 - smoothstep(0.04, 0.11, abs(vane_f - 0.5));
	float weave = 0.94 + 0.06 * sin(span * 110.0) * sin(chord * 65.0);
	float leading_trim = 1.0 - smoothstep(0.05, 0.11, chord);
	float trailing_trim = smoothstep(trail_cut * tip_taper - 0.12, trail_cut * tip_taper - 0.02, chord);
	float rune_arc = 1.0 - smoothstep(0.015, 0.038, abs(chord - 0.42 - 0.08 * sin(span * PI * 2.0)));

	vec3 base = mix(silk_edge, silk_core, smoothstep(0.12, 0.85, chord)) * weave;
	base = mix(base, trim_gold, max(leading_trim * 0.92, rib * 0.35 * (1.0 - chord * 0.5)));
	base = mix(base, energy_glow, max(trailing_trim * 0.85, rune_arc * 0.75));

	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	vec3 em = energy_glow * (trailing_trim * 1.1 + rune_arc * 1.35 + fres * 0.45 * smoothstep(0.3, 1.0, span));
	em += trim_gold * leading_trim * 0.35;

	ALBEDO = base;
	ROUGHNESS = mix(0.42, 0.22, leading_trim);
	METALLIC = mix(0.08, 0.65, leading_trim);
	BACKLIGHT = base * 0.72;
	EMISSION = em;
}
