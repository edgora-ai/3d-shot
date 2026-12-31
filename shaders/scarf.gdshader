shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float flow = 0.;
uniform float turn = 0.;
uniform float clock = 0.;
uniform float side = 1.;
uniform float lift = 0.;
uniform vec3 silk_base : source_color = vec3(.84,.112,.093);
uniform vec3 silk_end : source_color = vec3(1.,.37,.156);
uniform vec3 embroidery : source_color = vec3(1.,.84,.47);

void vertex() {
	float t = UV.y;
	float speed_w = clamp(flow, 0.0, 1.0);
	float phase = t*6.8 - clock*(2.4 + speed_w*3.2 + abs(lift)*2.2) + side*1.3;
	float flutter = (sin(phase)*(.012 + speed_w*.036 + abs(lift)*.018) + sin(phase*1.47)*(.006 + speed_w*.014));
	float reach = (0.64 + speed_w*0.28) + side*.06;
	// Gravity-respecting coastal silk drape: hangs gracefully straight DOWN along back when idle/title,
	// streaming smoothly backward only when running, dashing, or gliding (zero spiky corkscrew pinches!).
	float tilt = clamp(1.48 - speed_w*1.12 - lift*.48 + .05*cos(phase*.55), -.42, 1.54);
	float width = (UV.x-.5)*(.084+side*.010)*(1.-.52*t);
	float fold = sin(phase*.42)*.18 + turn*.28;
	vec3 pos = vec3(width*cos(fold),width*sin(fold),0.);
	pos.x += t*(side*(.022 + .048*speed_w) - .04*speed_w + turn*.42 + sin(phase*.45)*(.014 + speed_w*.065 + abs(lift)*.03));
	pos.y += t*(-sin(tilt)*.74 + lift*.32 + flutter*1.15)+.024*sin(t*3.14)*speed_w;
	pos.z += t*(cos(tilt)*.78 + .02*sin(phase) + .025);
	VERTEX = pos*reach;
	NORMAL = normalize(vec3(-sin(fold),cos(fold),.5));
}
void fragment() {
	float edge = abs(UV.x-.5);
	float mark = abs(abs(UV.y-.861)-edge*.135);
	float trim = max(step(.447,edge),1.-smoothstep(.009,.014,mark));
	vec3 silk = mix(silk_base,silk_end,smoothstep(.13,.96,UV.y));
	float shimmer = 0.85 + 0.25 * sin(UV.y * 14.0 - clock * 4.5);
	ALBEDO = mix(silk,embroidery,trim);
	EMISSION = ALBEDO*(.21+.42*trim*shimmer);
}
