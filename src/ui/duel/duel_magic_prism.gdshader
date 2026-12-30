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
void vertex() {
	data = INSTANCE_CUSTOM;
	local = VERTEX;
	grain = drift(VERTEX,data.x);
	VERTEX.xz *= 1.0 + grain * (data.y > 1.5 ? 0.13 : 0.04);
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float sun = dot(n,normalize(vec3(-0.55,0.78,0.32)));
	float depth = abs(dot(n,VIEW));
	float vein = abs(length(local.xz) - 0.78 + local.y*0.24 + grain*0.075);
	float shine = smoothstep(0.74,0.99,depth) + 0.85*sun;
	vec3 c = mix(deep,main,smoothstep(-0.43,0.55,shine+grain*0.2));
	c = mix(c,core,smoothstep(0.55,1.3,shine)*0.87 + 0.28*(1.0-smoothstep(0.0,0.024,vein)));
	float a = 1.0;
	if (data.y < 0.5) c = core;
	else if (data.y < 1.5) {
		a = 0.98 - depth*depth*0.25;
		c = mix(c,core,smoothstep(0.94,1.0,depth)*0.43);
	}
	else {
		float cut = drift(local*1.9,data.x);
		a = 0.57*smoothstep(0.34,0.87,cut);
		c = mix(main,core,smoothstep(0.2,0.9,depth+sun));
	}
	ALBEDO = c;
	ALPHA = a*data.z;
}
