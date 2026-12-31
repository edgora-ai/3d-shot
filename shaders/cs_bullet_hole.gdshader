shader_type spatial;
render_mode cull_back, depth_draw_never, unshaded;

// Procedural circular scorched bullet hole crater + radial cracked plaster halo (zero square sticker edges!)
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.96) discard;
	float ang = atan(p.y, p.x);
	float jag = sin(ang * 7.0) * 0.08 + cos(ang * 13.0) * 0.05;
	float rn = r + jag;
	float core = 1.0 - smoothstep(0.24, 0.46, rn);
	float scorch = 1.0 - smoothstep(0.40, 0.76, rn);
	float halo = smoothstep(0.42, 0.62, rn) * (1.0 - smoothstep(0.68, 0.92, rn));
	vec3 col = mix(vec3(0.72, 0.66, 0.56), vec3(0.14, 0.12, 0.10), scorch);
	col = mix(col, vec3(0.02, 0.02, 0.02), core);
	float alpha = clamp(core * 0.96 + scorch * 0.72 + halo * 0.34, 0.0, 0.96);
	if (alpha < 0.04) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
