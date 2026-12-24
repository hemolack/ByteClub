shader_type spatial;
render_mode unshaded;
uniform float clock;
varying vec2 plane;
void vertex() {
	plane = VERTEX.xz;
}
void fragment() {
	vec2 p = plane * 3.2;
	float t = clock * 1.7;
	p += vec2(sin(t + p.y * 0.54),cos(t * 0.8 - p.x * 0.57));
	float swirl = sin(p.x + sin(p.y + t)) + cos(p.y - t) + sin(p.x * 0.75 + p.y * 0.86 + t);
	float foam = smoothstep(0.93,1.0,cos(swirl*2.6 + t + length(plane)));
	vec3 color = mix(vec3(0.075,0.34,0.018),vec3(0.64,0.98,0.038),smoothstep(-2.6,2.6,swirl));
	ALBEDO = mix(color,vec3(0.86,1.0,0.34),foam*0.65);
}
