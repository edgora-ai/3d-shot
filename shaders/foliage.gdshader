shader_type spatial;
render_mode cull_disabled;

uniform bool palm = false;
uniform bool pine = false;

varying vec3 world_pos;
varying vec3 base_col;
varying float crown_h;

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
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	base_col = COLOR.rgb;
	crown_h = clamp(VERTEX.y * 0.5 + 0.5, 0.0, 1.0);

	// Natural multi-frequency breeze sway
	float phase = world_pos.x * 0.24 + world_pos.z * 0.19 - TIME * 1.85;
	float gust = 0.65 + 0.35 * sin(world_pos.x * 0.06 - TIME * 0.75);
	float flex = palm ? UV.y * UV.y : (0.35 + 0.65 * crown_h);
	VERTEX.x += sin(phase) * 0.065 * gust * flex;
	VERTEX.z += cos(phase * 0.82 + 1.1) * 0.048 * gust * flex;
	if (palm) {
		VERTEX.y += sin(phase * 1.45 + UV.y * 2.5) * 0.032 * UV.y;
	}
}

void fragment() {
	float mask = 1.0;
	float leaf_var = 0.5;
	float vein = 0.0;

	if (palm) {
		// Feathered tropical palm frond: central rib + serrated radiating leaflets
		float along = UV.y; // 0 at stem base, 1 at frond tip
		float side = abs(UV.x - 0.5) * 2.0; // 0 at midrib, 1 at outer tip
		float envelope = sin(pow(clamp(along, 0.0, 1.0), 0.72) * PI) * (1.0 - 0.18 * along);
		float ribs = sin((along * 26.0 - side * 4.2) * PI);
		float leaflet = smoothstep(-0.35, 0.25, ribs);
		float midrib = 1.0 - smoothstep(0.0, 0.09, side);
		float shape = max(midrib, leaflet * (1.0 - smoothstep(envelope * 0.78, envelope + 0.04, side)));
		mask = shape * smoothstep(0.0, 0.04, along) * (1.0 - smoothstep(0.95, 1.0, along));
		leaf_var = 0.4 + 0.35 * along + 0.25 * (1.0 - side);
		vein = midrib * 0.25;
	} else if (pine) {
		// Feathered evergreen conifer needle clusters
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float sprig = 0.55 + 0.25 * sin(ang * 7.0 + vnoise(UV * 6.0) * 2.0) + 0.18 * sin(ang * 15.0);
		float needle_tex = vnoise(UV * 14.0 + world_pos.xz * 0.3);
		mask = (1.0 - smoothstep(sprig - 0.18, sprig + 0.08, r)) * smoothstep(0.18, 0.45, needle_tex + (1.0 - r) * 0.55);
		leaf_var = needle_tex;
	} else {
		// Stylized botanical broadleaf cluster (overlapping sculpted leaf petals!)
		vec2 uv = UV * 2.0 - 1.0;
		float d = 0.0;
		// 7 organic overlapping leaves forming a crisp painterly foliage tuft
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float a = fi * 2.39996 + 0.4;
			float rad = (i == 0) ? 0.0 : (0.34 + 0.18 * fract(fi * 0.37));
			vec2 center = vec2(cos(a), sin(a)) * rad;
			vec2 q = uv - center;
			// Rotate each leaf outward
			float ca = cos(-a), sa = sin(-a);
			vec2 rq = vec2(q.x * ca - q.y * sa, q.x * sa + q.y * ca);
			// Pointed almond leaf shape
			float leaf_r = length(vec2(rq.x * 1.08, rq.y * 1.55));
			float tip_pinch = 1.0 - 0.22 * clamp(rq.x * 1.6, 0.0, 1.0);
			float lf = 1.0 - smoothstep(0.32 * tip_pinch, 0.43 * tip_pinch, leaf_r);
			d = max(d, lf);
		}
		float edge_noise = vnoise(UV * 9.0 + world_pos.xz * 0.25);
		mask = d * (0.78 + 0.35 * edge_noise);
		leaf_var = 0.35 + 0.65 * vnoise(UV * 6.5 + world_pos.xy * 0.4);
	}

	if (mask < 0.42) {
		discard;
	}

	// Crisp Breath-of-the-Wild painterly crown shading (sunlit warm gold-green -> clean turquoise-blue interior!)
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float sun_top = smoothstep(-0.22, 0.62, wn.y * 0.60 + crown_h * 0.52);
	vec3 cool_inner = vec3(0.34, 0.58, 0.72);
	vec3 warm_outer = vec3(1.08, 1.08, 0.86);
	vec3 col = base_col * mix(cool_inner, warm_outer, sun_top);
	col *= mix(0.88, 1.12, leaf_var);
	col += vec3(0.12, 0.15, 0.05) * vein;

	ALBEDO = col;
	ROUGHNESS = palm ? 0.58 : 0.75;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}

void light() {
	// Ghibli / BotW cel-shaded tree foliage with crisp warm rim & backlit leaf glow
	float ndl = dot(NORMAL, LIGHT);
	float cel = smoothstep(-0.14, 0.26, ndl) * smoothstep(0.18, 0.68, ATTENUATION);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0) * smoothstep(-0.1, 0.4, ndl) * ATTENUATION;
	float sss = pow(max(0.0, dot(VIEW, -LIGHT)), 2.5) * ATTENUATION;
	vec3 cool_shadow = ALBEDO * vec3(0.28, 0.52, 0.76) * (1.0 - cel) * 0.34;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * (0.28 + 1.02 * cel + 0.38 * sss) + cool_shadow + LIGHT_COLOR * rim * 0.16;
}
