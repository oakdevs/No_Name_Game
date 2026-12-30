shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform vec3 deep : source_color;
varying vec4 data;
varying float grain;
float drift(vec3 p, float t) {
	return sin(dot(p,vec3(2.3,3.7,-1.9))+t)*cos(dot(p,vec3(-3.4,1.5,4.3))-t*0.7)
		+ 0.4*sin(dot(p,vec3(7.2,-5.1,3.4))+t*1.2);
}

varying vec3 local;
varying vec3 bend;
void vertex() {
	data = INSTANCE_CUSTOM;
	local = VERTEX;
	grain = drift(local,data.x);
	bend = vec3(grain,drift(local.zxy,data.x),drift(local.yzx,data.x));
	if (data.y > 3.5) {
		VERTEX.xz *= (0.70+0.50*VERTEX.y);
		VERTEX.x += grain*0.09;
	}
	VERTEX *= 1.0 + grain * (data.y > 2.5 && data.y < 3.5 ? 0.21 : 0.063);
}
void fragment() {
	float mist = step(2.5,data.y);
	vec3 n = normalize(NORMAL + bend*(0.11+mist*0.23));
	float depth = max(0.0,dot(NORMAL,VIEW));
	float lamp = dot(n,normalize(vec3(-0.46,0.63,0.60)));
	float light = depth*0.74 + lamp*0.36 + grain*0.13;
	vec3 c = mix(deep,main,smoothstep(-0.16,0.66,light));
	c = mix(c,core,smoothstep(0.50,1.07,light));
	float a = 1.0;
	if (data.y < 0.5) c = core;
	else if (data.y < 1.5) {
		c = mix(deep,c,smoothstep(0.52,0.86,depth));
		a = 1.0-0.58*depth*depth;
	}
	else if (data.y < 2.5) {
		float cut = drift(local*1.45,data.x);
		a = smoothstep(-0.23,0.83,cut)*0.59*depth;
		c = mix(main,core,smoothstep(0.4,1.0,lamp));
	} else if (data.y > 3.5) {
		c = mix(mix(deep,main,0.54),core,smoothstep(0.42,0.98,depth));
		a = smoothstep(0.0,0.77,depth)*(0.76+0.52*local.y);
	} else {
		c = mix(vec3(0.27,0.51,0.77),core,smoothstep(-0.7,0.86,lamp+grain*0.32));
		c += main*max(0.0,-n.y)*data.z*0.48;
		a = smoothstep(0.17,1.0,depth+grain*0.13)*0.55;
	}
	ALBEDO = c;
	ALPHA = a*data.z;
}
