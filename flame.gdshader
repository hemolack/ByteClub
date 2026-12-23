shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// One instanced billboard per particle. Age comes from simulation time,
// so the shape freezes with the plume when the match pauses.
varying vec4 state;
void vertex() {
	state = INSTANCE_CUSTOM;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
	vec2 a = floor(p);
	vec2 b = fract(p);
	b = b*b*(3.0-2.0*b);
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),b.x),
		mix(hash(a+vec2(0.,1.)),hash(a+vec2(1.)),b.x),b.y);
}

void fragment() {
	float age = state.x;
	vec2 p = 2.0*UV-1.0;
	float rad = length(p);
	if (state.z>0.5) {
		ALBEDO = mix(vec3(1.0,0.93,0.36),vec3(1.0,0.26,0.015),age);
		ALPHA = (1.-smoothstep(0.2,1.,rad))*(1.-age);
	} else {
		vec2 uv = vec2(p.x,p.y+age*2.)+state.y*65.;
		float swirl = noise(uv*2.4)*0.68 + noise(uv*5.2)*0.32;
		float dist = rad+(swirl-0.5)*0.68;
		float heat = clamp(1.18-age*0.86-dist*0.65+state.w*0.12,0.,1.);
		vec3 edge = vec3(0.94,0.075,0.009);
		vec3 flame = mix(edge,vec3(1.,0.44,0.018),smoothstep(0.18,0.49,heat));
		flame = mix(flame,vec3(1.,0.85,0.15),smoothstep(0.47,0.83,heat));
		ALBEDO = mix(flame,vec3(1.,0.99,0.84),smoothstep(0.78,1.,heat));
		ALPHA = (1.-smoothstep(0.12,0.94,dist))*(1.-smoothstep(0.42,1.0,age))*0.94;
	}
}
