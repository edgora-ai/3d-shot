shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float flow = 0.;
uniform float turn = 0.;
uniform float clock = 0.;
uniform float side = 1.;
uniform vec3 silk_base : source_color = vec3(.84,.112,.093);
uniform vec3 silk_end : source_color = vec3(1.,.37,.156);
uniform vec3 embroidery : source_color = vec3(1.,.84,.47);

void vertex() {
	float t = UV.y;
	float phase = t*8.4 - clock*5.7 + side*1.4;
	float flutter = sin(phase)*.055 + sin(phase*1.51)*.021;
	float reach = 1.03 + side*.17;
	float tilt = .9 - flow*.83 + .13*cos(phase*.63);
	float width = (UV.x-.5)*(.135+side*.022)*(1.-.42*t);
	float fold = phase*.41 + turn*.64;
	vec3 pos = vec3(width*cos(fold),width*sin(fold),0.);
	pos.x += t*(-.38+side*.18+turn*.64+sin(phase*.49)*.112);
	pos.y += t*(-sin(tilt)*.84 + flutter*1.8)+.064*sin(t*3.14);
	pos.z += t*(cos(tilt)*.95 + .04*sin(phase));
	VERTEX = pos*reach;
	NORMAL = normalize(vec3(-sin(fold),cos(fold),.5));
}
void fragment() {
	float edge = abs(UV.x-.5);
	float mark = abs(abs(UV.y-.861)-edge*.135);
	float trim = max(step(.447,edge),1.-smoothstep(.009,.014,mark));
	vec3 silk = mix(silk_base,silk_end,smoothstep(.13,.96,UV.y));
	ALBEDO = mix(silk,embroidery,trim);
	EMISSION = ALBEDO*(.21+.37*trim);
}
