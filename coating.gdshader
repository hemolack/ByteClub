shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform vec4 enamel : source_color;
uniform mat4 to_body;
uniform float gloss = 0.0;
uniform vec2 damage = vec2(0.0);
uniform vec3 dents[4];
uniform bool custom_deck = false;
varying vec3 coord;
varying vec3 facing;

void vertex() {
	coord = (to_body * vec4(VERTEX, 1.0)).xyz;
	facing = mat3(to_body) * NORMAL;
	if (custom_deck && coord.y > 0.31) {
		vec2 gradient = vec2(0.);
		float sink = 0.;
		for (int i=0; i<4; i++) {
			vec2 delta = coord.xz-dents[i].xy;
			float weight = max(0.,1.-dot(delta,delta)*2.35);
			sink += dents[i].z*weight*weight;
			gradient += dents[i].z*weight*delta*9.4;
		}
		VERTEX.y -= min(sink,(coord.y-0.31)*0.64);
		NORMAL = normalize(NORMAL - vec3(gradient.x,0.,gradient.y)*NORMAL.y);
	}
}

float cut(vec2 p, vec2 a, vec2 b) {
	vec2 v = b-a;
	float t = clamp(dot(p-a,v)/dot(v,v), 0., 1.);
	return length(p-a-t*v) + abs(t-0.5)*0.007;
}

void fragment() {
	vec2 uv = coord.xz*0.25+0.5;
	vec4 layer = texture(artwork,uv);
	float visible = smoothstep(0.16,0.5,normalize(facing).y);
	vec3 base = mix(enamel.rgb,layer.rgb+enamel.rgb*(1.0-layer.a),visible);
	float wear = coord.x<0. ? damage.x : damage.y;
	float chip = 0.;
	if (wear>0.0) {
		vec2 q = vec2(abs(coord.x),coord.z);
		float d = cut(q,vec2(0.10,0.76),vec2(0.84,0.21));
		d = min(d,cut(q,vec2(0.25,0.71),vec2(0.81,0.30)));
		d = min(d,cut(q,vec2(0.18,0.91),vec2(0.51,0.66)));
		if (wear>0.33) {
			d = min(d,cut(q,vec2(0.14,-0.52),vec2(0.75,-0.17)));
			d = min(d,cut(q,vec2(0.04,-0.42),vec2(0.58,-0.16)));
			d = min(d,cut(q,vec2(0.48,0.22),vec2(1.01,-0.31)));
		}
		float w = 0.012+wear*0.013;
		chip = 1.-smoothstep(w,w+0.008,d);
		base *= 1.0-0.30*wear;
		base = mix(base,vec3(0.05,0.055,0.064),chip);
		base = mix(base,vec3(0.76,0.80,0.83),1.-smoothstep(0.003,w*0.68,d));
		if (wear>0.52) {
			float split = cut(q,vec2(0.91,-0.04),vec2(0.55,0.13));
			split = min(split,cut(q,vec2(0.55,0.13),vec2(0.66,0.19)));
			split = min(split,cut(q,vec2(0.66,0.19),vec2(0.24,0.43)));
			split = min(split,cut(q,vec2(0.55,0.13),vec2(0.35,0.03)));
			base = mix(base,vec3(0.62,0.65,0.68),1.-smoothstep(0.027,0.034,split));
			base = mix(base,vec3(0.016,0.02,0.025),1.-smoothstep(0.013,0.022,split));
		}
	}
	ALBEDO = base*0.81;
	METALLIC = mix(0.11,0.67,chip);
	ROUGHNESS = mix(0.90,0.20,gloss)+chip*0.08;
	SPECULAR = mix(0.18,0.77,gloss);
	// Studio strip lights reflected in the clear coat.
	vec3 r = reflect(-VIEW,NORMAL);
	float bands = smoothstep(0.79,0.93,cos(12.*r.x+5.*r.y+2.*r.z));
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	EMISSION = vec3(0.82,0.93,1.)*(0.25*bands+0.24*rim)*gloss*(1.-wear);
}
