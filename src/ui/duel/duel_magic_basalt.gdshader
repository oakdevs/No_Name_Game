shader_type spatial;
#include "duel_magic_noise.gdshaderinc"
uniform float seconds;
uniform vec3 source;
varying vec3 local;
varying vec4 heat;

// The gap between the two closest cells narrows at the seam.
float seam(vec3 p) {
	float a = 10.0, b = 10.0;
	for (int i=0;i<16;i++) {
		float y = float(i)*0.125-0.94;
		float theta = float(i)*2.4;
		vec3 q = vec3(cos(theta)*sqrt(1.0-y*y),y,sin(theta)*sqrt(1.0-y*y));
		float d = dot(p-q,p-q)+0.12*sin(theta*4.3);
		b = min(b,max(a,d));
		a = min(a,d);
	}
	return b-a;
}

void vertex() {
	heat = INSTANCE_CUSTOM;
	local = VERTEX;
	float n = noise3(local*2.0+3.5);
	float h = noise3(local*5.0);
	VERTEX *= 0.72+0.39*n+0.17*h-0.09*(1.0-smoothstep(0.0,0.15,seam(local + 0.095*(noise3(local*7.0)-0.5))));
}
void fragment() {
	vec3 normal = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(normal,NORMAL)<0.0) { normal = -normal; }
	NORMAL = normal;
	float n = noise3(local*7.0);
	float d = seam(normalize(local)+0.095*(n-0.5));
	float face = dot(normalize(mat3(MODEL_MATRIX)*local),heat.xyz);
	float gap = 1.0-smoothstep(0.016,0.08,d);
	float hot = smoothstep(0.38,0.87,face+n*0.19);
	ALBEDO = mix(vec3(0.072,0.052,0.086),vec3(0.29,0.22,0.23),n)*smoothstep(0.01,0.12,d);
	ROUGHNESS = 0.73;
	EMISSION = heat.w*(vec3(1.0,0.31,0.014)*(gap+hot+0.19*exp(-6.0*d))+vec3(0.36,0.68,0.48)*(hot*hot+gap*gap*0.55));
}
