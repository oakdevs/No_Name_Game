shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 main : source_color;
uniform vec3 core : source_color;
uniform vec3 deep : source_color;
uniform vec3 smoke : source_color;
varying vec4 part;
varying vec3 field;
varying float height;
varying float opacity;
varying vec2 around;

#include "duel_magic_noise.gdshaderinc"

void vertex() {
	part = INSTANCE_CUSTOM;
	opacity = COLOR.a;
	float t = asin(clamp(VERTEX.y,-1.,1.)) * 0.63662;
	height = t;
	around = VERTEX.xz;
	float time = part.w;
	field = vec3(VERTEX.x, t, VERTEX.z) * vec3(1.7,3.4,1.7) + vec3(time, -time*1.9, time*0.55);
	float n = noise3(field)-0.5;
	vec3 v = VERTEX;
	if (part.x < 1.5) {
		// A sharp ridge. The heart lies just inside the cutting edge.
		v.xz *= (1.0 + n * (part.x > 0.5 ? 0.36 : 0.12));
		v.y = t;
		v.x -= part.y*t*t*(0.60+0.4*t*t);
		v.x += part.z * 1.10 * (1.-t*t);
		v.z += 0.45*sin(t*3.0+time)* (1.-t*t);
		NORMAL.y += (1.2+1.6*t*t)*t*part.y*NORMAL.x;
	} else if (part.x < 2.5) {
		// One rising turn with a widening mouth.
		float a = t * 2.43 + time;
		vec2 r = vec2(cos(a),sin(a));
		float radius = 0.77 + part.y*t;
		v.xz = r*(radius + v.x*part.z + n*0.021);
		v.y = t - v.z*part.z*0.72;
		NORMAL = vec3(r.x*v.x,-v.z,r.y*v.x);
	} else if (part.x > 4.5) {
		// A sheared column with a flared mouth. Noise travels up the axis.
		vec2 radial = normalize(v.xz + vec2(0.00001));
		float angle = time - 5.0*t;
		vec2 turn = vec2(cos(angle),sin(angle));
		float ridge = dot(radial,turn);
		float radius = (0.61 + t*0.49) * (1.0 + 0.075*ridge + n*0.15);
		float soft = 1.0 - smoothstep(0.56,1.,abs(t));
		v.y = t + 0.047*ridge*soft + n*0.10;
		v.xz = (radial*radius + turn*0.106) * sqrt(soft);
		NORMAL = vec3(radial.x,-0.19+0.16*ridge+n*0.35+smoothstep(0.55,0.92,t),radial.y);
		field = vec3(radial*1.9 + turn*0.54, 5.0*t+time*0.6);
	} else if (part.x > 3.5) {
		v.x *= (1.-abs(t)*0.72)*(1.+0.35*t);
		v.x += 0.57*t*t;
		v.z += 0.84*abs(v.x) + sin(3.*t);
	} else {
		v *= 1.0 + n*0.48;
		NORMAL += vec3(n, noise3(field.zxy)-0.5, noise3(field.yzx)-0.5)*0.72;
	}
	VERTEX = v;
}
void fragment() {
	vec3 normal = normalize(NORMAL);
	float depth = abs(dot(normal,VIEW));
	float sun = dot(normal,vec3(-0.48,0.72,0.49));
	float noise_at = noise3(field*1.7);
	float hot = clamp(0.45*depth+0.35*sun+0.31*noise_at,0.,1.);
	vec3 c = mix(deep, main, smoothstep(0.13,0.82,hot));
	float a = 0.78+0.22*depth;
	if (part.x > 4.5) {
		float twist = height*10.8 + part.w + noise_at*0.46;
		float band = dot(normalize(around+vec2(0.00001)),vec2(cos(twist),sin(twist)));
		float shine = clamp(hot + 0.17*band + 0.14*noise_at + part.z,0.,1.);
		c = mix(deep,main,smoothstep(0.22,0.84,shine));
		c = mix(c,core,smoothstep(0.78,1.08,shine));
		c = mix(c,core,0.95*smoothstep(0.93,0.999,band));
		a = smoothstep(0.23,0.91,depth+0.23*(noise_at-0.5))*(1.-smoothstep(0.56,0.94,abs(height)));
		a *= 0.67+0.33*smoothstep(-0.68,0.45,band+noise_at);
		if (part.x > 5.5) a *= smoothstep(0.30,0.80,noise_at+band*0.22);
	} else if (part.x > 3.5) {
		c = mix(vec3(0.015,0.23,0.08),vec3(0.76,1.,0.11),clamp(0.41+sun*0.49+height*0.24,0.,1.));
		a = 1.;
	} else if (part.x > 2.5) {
		c = mix(deep,smoke,hot);
		c += main * (0.16+0.35*max(0.,-normal.y))*depth;
		if (part.y > 0.5) c = mix(vec3(0.25,0.17,0.08), vec3(0.84,0.76,0.53), hot);
		a = smoothstep(0.16,0.88,depth+0.36*(noise_at-0.5));
	} else {
		float heat = part.x < 1.5 ? part.z : (part.z < 0.12 ? 1.0 : 0.0);
		c = mix(c,core,smoothstep(0.68,1.08,hot+heat*0.97));
		c += core*pow(max(0.,sun),12.)*0.45;
		if (part.x > 0.5 && part.x < 1.5) a *= smoothstep(0.26,0.73,noise_at);
		if (part.x > 1.5) a *= (0.52 + 0.48*depth)*(1.0-smoothstep(0.47,1.,abs(height)));
	}
	ALBEDO = c;
	ALPHA = opacity*a;
}
