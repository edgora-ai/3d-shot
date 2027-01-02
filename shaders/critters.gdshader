shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform float atlas_half = 4164.0;
uniform float atlas_span = 8328.0;
uniform int map_id = 0;
uniform float day = 1.0;
uniform float storm = 0.0;

varying vec3 crit_col;
varying float glow_amt;
varying float fade_a;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 box = vec3(44.0, 10.0, 44.0);
	float ph = seed.x * 1.37 + seed.z * 2.13;
	// Organic meandering flight path around the player!
	vec3 wander = vec3(
		sin(TIME * 0.75 + ph) * 2.8 + cos(TIME * 0.31 + seed.y) * 1.9,
		sin(TIME * 1.45 + ph * 1.3) * 0.95,
		cos(TIME * 0.68 + ph * 0.85) * 2.8 + sin(TIME * 0.27 + seed.x) * 1.9
	);
	vec2 xz = mod(seed.xz + wander.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5 + CAMERA_POSITION_WORLD.xz;
	vec2 h = textureLod(atlas, clamp((xz + atlas_half) / atlas_span, vec2(0.001), vec2(0.999)), 0.0).rg;
	float ground_y = h.r;
	// Only spawn over lush vegetated meadows & maple groves (NOT barren Red-Rock Canyon or Desert/Frost maps!)
	float not_desert = map_id == 0 ? smoothstep(520.0, 680.0, length(xz - vec2(1140.0, 980.0))) : 0.0;
	float valid = smoothstep(5.5, 9.0, ground_y) * (1.0 - smoothstep(138.0, 160.0, ground_y)) * smoothstep(6.5, 11.0, h.g) * not_desert;
	float dist = length(xz - CAMERA_POSITION_WORLD.xz);
	float range_fade = smoothstep(5.5, 9.5, dist) * (1.0 - smoothstep(14.5, 20.5, dist));
	// Hide butterflies in heavy storm rain (fireflies peek out softly at twilight/night!)
	float weather_vis = 1.0 - storm * 0.92;
	fade_a = valid * range_fade * weather_vis;

	float y_pos = ground_y + 0.65 + fract(seed.y * 0.17) * 2.6 + wander.y;
	vec3 world_p = vec3(xz.x, y_pos, xz.y);

	// Dual-phase magic: Day = Fluttering Swallowtail Butterflies; Dusk/Night = Pulsing Golden-Emerald Fireflies!
	float night_mix = (1.0 - smoothstep(0.18, 0.55, day));
	glow_amt = night_mix;
	vec3 local = VERTEX;
	if (night_mix < 0.5) {
		// Delicate natural-sized swallowtail butterfly (never giant paper triangles!)
		float flap = sin(TIME * 15.5 + ph * 3.0) * 0.92;
		local.y += abs(local.x) * flap;
		local *= (0.052 + 0.020 * fract(ph)) * (1.0 - night_mix * 1.4);
		float yaw = TIME * 0.65 + ph;
		float cy = cos(yaw), sy = sin(yaw);
		local.xz = mat2(vec2(cy, -sy), vec2(sy, cy)) * local.xz;
	} else {
		float pulse = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(TIME * 2.6 + ph * 2.4), 2.0);
		local *= 0.042 * (0.65 + 0.65 * pulse) * night_mix;
		fade_a *= (0.35 + 0.65 * pulse);
	}

	VERTEX = local + world_p - seed;
	// Palette: Day = Morpho Sapphire / Monarch Gold / Sakura Ivory; Night = Warm Firefly Amber-Emerald!
	float kind = fract(sin(dot(seed.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 b_col = kind < 0.38 ? vec3(0.24, 0.78, 1.0) : (kind < 0.72 ? vec3(1.0, 0.66, 0.18) : vec3(1.0, 0.86, 0.92));
	vec3 f_col = kind < 0.65 ? vec3(1.15, 0.94, 0.30) : vec3(0.45, 1.18, 0.68);
	crit_col = mix(b_col, f_col * 2.4, night_mix);
}

void fragment() {
	if (fade_a < 0.02) discard;
	ALBEDO = crit_col;
	ALPHA = fade_a * mix(0.92, 0.95, glow_amt);
}
