shader_type spatial;

uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float rim = 0.0;
uniform bool leaf = false;
uniform bool lacquer = false;
uniform bool windows = false;
uniform float night = 0.0;
uniform sampler2D surface_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_arm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world;
varying vec3 wn;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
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
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (leaf) {
		float flutter = sin(world.x * 0.55 + world.z * 0.42 + TIME * 1.9);
		float gust = sin(world.x * 0.14 - TIME * 1.15) * 0.5 + 0.5;
		VERTEX *= 1.0 + 0.055 * sin(dot(world, vec3(5.2, 8.7, 12.4)));
		VERTEX.x += (0.042 + 0.035 * gust) * flutter;
		VERTEX.z += 0.028 * cos(world.y * 0.72 + world.z * 0.48 + TIME * 1.65);
	}
}

void fragment() {
	vec3 base = tint.rgb * COLOR.rgb;
	float rough = 0.56;
	float metal = 0.06;
	float spec = 0.48;
	vec3 back_lit = vec3(0.0);
	vec3 emission = base * (glow * COLOR.a * 1.45);

	// Organic layered foliage with dappled clusters & sunlit subsurface translucency
	if (leaf) {
		float cluster = vnoise(world.xz * 1.35 + vec2(world.y * 0.85, -world.y * 0.6));
		float leaf_fine = vnoise(world.xz * 4.2 + world.y * 3.1);
		float fine_fade = 1.0 - smoothstep(0.14, 0.65, length(fwidth(world)));
		float crown_lit = smoothstep(-0.22, 0.55, wn.y + (cluster - 0.5) * 0.48);
		vec3 cool_shadow = vec3(0.32, 0.48, 0.58);
		vec3 warm_crown = vec3(1.18, 1.12, 0.88);
		base *= mix(cool_shadow, warm_crown, crown_lit);
		base *= mix(0.86, 1.14, leaf_fine * fine_fade);
		rough = 0.78;
		metal = 0.0;
		spec = 0.25;
		back_lit = base * 0.52;
	} else if (lacquer) {
		// Forza/GT7 Automotive Liquid Metallic Clearcoat: deep velvety base pigment + grounded horizon contrast + mirror clearcoat!
		float horizon_grad = mix(0.46, 1.06, smoothstep(-0.32, 0.48, wn.y));
		base = pow(max(base, vec3(0.001)), vec3(1.36)) * 0.62 * horizon_grad;
		metal = 0.66;
		rough = 0.14;
		spec = 0.96;
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = 0.028;
	} else if (windows) {
		// Architectural glass curtain wall + concrete mullions + depth-faked warm/cool interiors
		vec2 wall = vec2(world.x + world.z, world.y);
		vec2 cell = wall / vec2(2.35, 3.7);
		vec2 pane = abs(fract(cell) - 0.5);
		vec2 pixel = max(fwidth(cell), vec2(0.003));
		vec2 frame = vec2(0.41, 0.34);
		vec2 mask = 1.0 - smoothstep(frame - pixel * 0.5, frame + pixel * 0.5, pane);
		mask = mix(mask, frame * 2.0, smoothstep(vec2(0.18), vec2(0.75), pixel));
		float glass = mask.x * mask.y * (1.0 - step(0.8, abs(wn.y)));
		float seed = hash21(floor(cell));
		float floor_seed = hash21(vec2(floor(cell.y), floor((world.x - world.z) * 0.04)));
		float distant = smoothstep(0.16, 0.88, max(pixel.x, pixel.y));
		float on = mix(step(0.56, seed) * (0.55 + 0.45 * seed), 0.35, distant);

		// Sleek dark architectural glass curtain wall + weathered travertine/steel mullions
		float blind = smoothstep(0.12, 0.45, fract(cell.y)) * (0.68 + 0.32 * floor_seed);
		vec3 frame_col = base * (0.52 + 0.14 * vnoise(wall * 0.35));
		vec3 glass_day = mix(vec3(0.022, 0.052, 0.085), vec3(0.058, 0.125, 0.185), blind);
		base = mix(frame_col, glass_day, glass);

		// Glass panes catch crisp HDRI sky reflections; concrete/steel mullions stay grounded matte
		rough = mix(0.76, 0.07, glass);
		metal = mix(0.16, 0.54, glass);
		spec = mix(0.32, 0.94, glass);

		float cool = step(0.44, hash21(vec2(floor(cell.x * 0.35), floor(cell.y * 0.5))));
		vec3 interior_warm = vec3(1.85, 1.05, 0.46);
		vec3 interior_cool = vec3(0.32, 1.08, 1.62);
		vec3 light = mix(interior_warm, interior_cool, mix(cool, 0.45, distant));
		float louver = 1.0 - smoothstep(0.02, 0.12, abs(fract(cell.y) - 0.31));
		float lobby_band = smoothstep(14.0, 4.0, world.y) * 0.85;
		float lit_win = clamp(on * 1.15 + lobby_band, 0.0, 1.25);
		vec3 facade_glow = vec3(0.05, 0.12, 0.18) * (1.0 - glass) * night * 0.55;
		emission = glass * night * lit_win * light * (0.72 + 0.35 * blind) * (1.0 - 0.25 * louver * (1.0 - distant)) + facade_glow;
	} else {
		// Keep actors (rim > 0) silky-clean with zero gritty stone noise; subtle architectural relief on world props only
		float lum = dot(base, vec3(0.299, 0.587, 0.114));
		float goldish = clamp((base.r - base.b) * 2.2, 0.0, 1.0) * smoothstep(0.35, 0.72, lum);
		if (rim > 0.01) {
			metal = mix(0.02, 0.55, goldish);
			rough = mix(0.52, 0.22, goldish);
		} else {
			// Real Poly Haven 1K stone/masonry normal & AO/roughness micro-detail on architectural monuments, bridges & walls!
			vec2 tri_uv = abs(wn.y) > 0.6 ? world.xz * 0.22 : vec2((world.x + world.z) * 0.22, world.y * 0.22);
			vec3 arm = texture(surface_arm, tri_uv).rgb;
			vec2 dn = (texture(surface_nor, tri_uv).rg * 2.0 - 1.0) * 0.34;
			base *= mix(0.84, 1.06, arm.r);
			metal = mix(0.05, 0.62, goldish * 0.55);
			rough = clamp(mix(arm.g * 0.88, 0.26, goldish * 0.55), 0.16, 0.94);
			if (glow <= 0.01) {
				vec3 perturb = normalize(wn + vec3(dn.x, dn.y * 0.45, dn.y));
				NORMAL = normalize((VIEW_MATRIX * vec4(perturb, 0.0)).xyz);
			}
		}
		if (glow > 0.01) {
			rough = 0.20;
		}
	}

	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec;
	BACKLIGHT = back_lit;
	EMISSION = emission;
}
