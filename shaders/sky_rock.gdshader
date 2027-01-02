shader_type spatial;
uniform sampler2D cliff_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform int map_id = 0;
varying vec3 lpos;
varying vec3 lnorm;
void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}
void fragment() {
	// Seamless triplanar projection (eliminates -X atan wrap seam & mipmap derivative stripe!)
	vec3 blend = pow(abs(normalize(lnorm)), vec3(3.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);
	vec3 tx = texture(cliff_diff, lpos.zy * 0.045).rgb;
	vec3 ty = texture(cliff_diff, lpos.xz * 0.045).rgb;
	vec3 tz = texture(cliff_diff, lpos.xy * 0.045).rgb;
	vec3 raw = tx * blend.x + ty * blend.y + tz * blend.z;
	float lum = dot(raw, vec3(0.299, 0.587, 0.114));
	float ang = atan(lpos.z, lpos.x);
	float strata = 0.72 + 0.28 * sin(lpos.y * 0.48 + sin(ang * 4.0) * 1.4);
	vec3 rock = mix(vec3(0.08, 0.10, 0.12), vec3(0.28, 0.31, 0.34), clamp(lum * 1.85, 0.0, 1.0)) * strata;
	if (map_id == 1) {
		rock = mix(vec3(0.36, 0.14, 0.07), vec3(0.62, 0.34, 0.16), clamp(lum * 1.65, 0.0, 1.0)) * strata;
	} else if (map_id == 2) {
		rock = mix(vec3(0.10, 0.16, 0.24), vec3(0.42, 0.58, 0.72), clamp(lum * 1.75, 0.0, 1.0)) * strata;
	} else {
		float rim_moss = smoothstep(-9.0, -1.2, lpos.y) * smoothstep(0.15, 0.75, 0.5 + 0.5 * sin(ang * 7.0 + lpos.y * 0.25));
		rock = mix(rock, vec3(0.06, 0.18, 0.05), rim_moss * 0.78);
	}
	float core_glow = (1.0 - smoothstep(-56.0, -28.0, lpos.y)) * pow(0.5 + 0.5 * sin(ang * 6.0 - lpos.y * 0.18 + TIME * 1.5), 3.0);
	vec3 aether = map_id == 1 ? vec3(1.0, 0.72, 0.24) : vec3(0.28, 0.94, 1.0);
	ALBEDO = rock;
	EMISSION = aether * core_glow * 1.35;
	ROUGHNESS = 0.84;
}
