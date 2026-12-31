shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform sampler2D shade_map : filter_linear_mipmap, repeat_disable;
uniform float atlas_half = 4164.0;
uniform float atlas_span = 8328.0;
uniform float shade_half = 4162.0;
uniform float shade_span = 8324.0;
uniform int map_id = 0;
uniform bool flowers = false;
uniform float span = 86.0;
uniform float near_fade = 0.7;
uniform float wind_strength = 1.0;
uniform float wetness = 0.0;
uniform vec3 wake_pos = vec3(0.0, -999.0, 0.0);
uniform float wake_radius = 2.2;
uniform float wake_strength = 0.0;

varying vec3 shade;
varying float tip_v;
varying vec3 wind_n;

void vertex() {
	vec2 pos = MODEL_MATRIX[3].xz;
	vec2 h = textureLod(atlas, (pos + atlas_half) / atlas_span, 0.0).rg;
	vec2 town = abs(pos - vec2(780.0, -480.0));
	float range = distance(vec3(pos.x, h.r, pos.y), CAMERA_POSITION_WORLD);
	float fade = smoothstep(near_fade, near_fade + 2.15, distance(pos, CAMERA_POSITION_WORLD.xz))
		* (1.0 - smoothstep(span * 0.34, span * 0.50, range));
	float size = smoothstep(7.35, 9.5, h.g) * smoothstep(5.4, 8.6, h.r) * (1.0 - smoothstep(142.0, 168.0, h.r)) * fade;
	// Clear grass cleanly around Ferrari overlook parking pad & story terminal (Pacific cafés & Mirror City cutouts strictly on map_id == 0!)
	size *= smoothstep(3.1, 5.4, distance(pos, vec2(-4.32, 577.45)));
	size *= smoothstep(1.7, 2.8, distance(pos, vec2(-23.4, 566.6)));
	if (map_id == 0) {
		size *= smoothstep(4.6, 6.4, distance(pos, vec2(-18.0, 564.0)));
		size *= smoothstep(3.2, 4.8, distance(pos, vec2(-17.2, 568.4)));
		size *= smoothstep(2.0, 3.3, distance(pos, vec2(-13.2, 566.8)));
		size *= smoothstep(1.8, 2.9, distance(pos, vec2(-11.6, 562.2)));
		size *= smoothstep(1.8, 2.9, distance(pos, vec2(-24.2, 560.8)));
		size *= smoothstep(5.4, 7.6, distance(pos, vec2(-32.5, 560.5)));
		if (max(town.x, town.y) < 310.0) {
			size = 0.0;
		}
	} else if (flowers) {
		size = 0.0;
	}

	float patch = 0.5 + 0.28 * sin(pos.x * 0.39 + pos.y * 0.47) + 0.22 * sin(pos.y * 0.78 + pos.x * 0.083);
	float wind_roll = sin(pos.x * 0.14 + pos.y * 0.11 - TIME * (1.75 * wind_strength));
	float breeze = sin(pos.x * 0.38 + pos.y * 0.21 - TIME * (2.28 * wind_strength));
	float wave = breeze + 0.45 * sin(pos.x * 1.4 + pos.y * 0.59 - TIME * (4.31 * wind_strength)) + 0.45 * wind_roll;

	float tip = UV.y;
	tip_v = tip;
	vec3 local = VERTEX * size * (0.76 + patch * 0.56);
	local.y *= 1.24;
	local.xz *= 1.12;
	vec2 gust = vec2(0.082 * wave + 0.075, 0.045 * sin(TIME * 2.0 * wind_strength + pos.y * 0.6)) * wind_strength;
	// Interactive player/vehicle/shockwave grass parting & trampling response!
	vec2 to_blade = pos - wake_pos.xz;
	float wdist = length(to_blade);
	float w_v = abs(h.r - wake_pos.y);
	float push = (1.0 - smoothstep(0.15, max(0.5, wake_radius), wdist)) * (1.0 - smoothstep(2.2, 5.2, w_v)) * wake_strength;
	vec2 push_dir = wdist > 0.001 ? (to_blade / wdist) : vec2(1.0, 0.0);
	gust += push_dir * (push * 0.52);
	local.y *= (1.0 - clamp(push * 0.48, 0.0, 0.62) * tip);
	local.xz += gust * mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz) * (tip * tip * size);
	VERTEX = local + vec3(0.0, h.r - 0.065, 0.0);
	wind_n = normalize(vec3(gust.x * (0.45 * tip), 1.0, gust.y * (0.45 * tip)));
	NORMAL = wind_n;

	// Lush coastal emerald meadow blades harmonized with land.gdshader & tree_canopy.gdshader
	vec3 root_col = mix(vec3(0.044, 0.132, 0.052), vec3(0.062, 0.168, 0.062), patch);
	vec3 tip_col  = mix(vec3(0.112, 0.244, 0.076), vec3(0.184, 0.308, 0.094), patch);
	if (map_id == 1) {
		root_col = vec3(0.24, 0.15, 0.055);
		tip_col = vec3(0.52, 0.36, 0.14);
	} else if (map_id == 2) {
		root_col = vec3(0.32, 0.42, 0.48);
		tip_col = vec3(0.72, 0.84, 0.92);
	} else if (distance(pos, vec2(-840.0, 394.0)) < 580.0 || distance(pos, vec2(1160.0, 990.0)) < 760.0 || distance(pos, vec2(-2680.0, 2340.0)) < 820.0) {
		root_col = vec3(0.14, 0.062, 0.022);
		tip_col = vec3(0.34, 0.180, 0.055);
	}
	float canopy = textureLod(shade_map, (pos + shade_half) / shade_span, 0.0).r;
	float wind_sheen = 0.92 + 0.20 * smoothstep(0.16, 0.90, wind_roll * 0.6 + breeze * 0.4);
	shade = mix(root_col, tip_col, pow(tip, 0.80)) * wind_sheen * mix(vec3(1.0), vec3(0.48, 0.60, 0.72), canopy * 0.74);
	if (flowers && map_id == 0 && tip > 0.84) {
		shade = COLOR.rgb * (0.86 - 0.20 * canopy);
	}
}

void fragment() {
	// Keep wind-tilted skyward normal on BOTH front & back faces of double-sided grass blades (organic wind-wave specular without black spikes!)
	NORMAL = normalize((VIEW_MATRIX * vec4(wind_n, 0.0)).xyz);
	ALBEDO = shade * mix(1.0, 0.84, wetness);
	ROUGHNESS = mix(mix(0.84, 0.56, tip_v), 0.24, wetness * 0.65);
	SPECULAR = mix(0.16, 0.52, wetness);
	BACKLIGHT = shade * (flowers && tip_v > 0.86 ? 0.55 : 0.72);
	if (flowers && tip_v > 0.86) {
		EMISSION = shade * 0.04;
	}
}
