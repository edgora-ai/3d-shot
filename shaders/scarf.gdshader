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
	float phase = t*7.6 - clock*(3.2 + speed_w*3.4 + abs(lift)*2.6) + side*1.4;
	float flutter = (sin(phase)*(.022 + speed_w*.042 + abs(lift)*.022) + sin(phase*1.51)*(.010 + speed_w*.016));
	float reach = (0.72 + speed_w*0.30) + side*.10;
	// Gravity-respecting coastal silk drape: hangs naturally DOWN along back when idle/aiming (tilt~1.44 rad),
	// streaming smoothly backward only when running, dashing, or gliding!
	float tilt = clamp(1.44 - speed_w*1.12 - lift*.54 + .08*cos(phase*.63), -.48, 1.50);
	float width = (UV.x-.5)*(.115+side*.018)*(1.-.42*t);
	float fold = phase*.36 + turn*.58;
	vec3 pos = vec3(width*cos(fold),width*sin(fold),0.);
	pos.x += t*(side*(.055 + .085*speed_w) - .06*speed_w + turn*.54 + sin(phase*.49)*(.026 + speed_w*.085 + abs(lift)*.04));
	pos.y += t*(-sin(tilt)*.76 + lift*.36 + flutter*1.35)+.032*sin(t*3.14)*speed_w;
	pos.z += t*(cos(tilt)*.82 + .03*sin(phase) + .04);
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
