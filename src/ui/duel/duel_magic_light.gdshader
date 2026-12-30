shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
uniform float held = 0.0;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform vec3 deep : source_color;
uniform vec3 smoke : source_color;
varying vec4 data;
varying vec3 local;
varying float eddy;
varying vec3 lamp;

#include "duel_magic_noise.gdshaderinc"

void vertex() {
	data = INSTANCE_CUSTOM;
	int k = int(data.x+0.5);
	float t = data.y + held;
	if (k==4 || k>=10) data.z += floor(held*24.0)*2.4;
	local = VERTEX;
	lamp = vec3(0.0);
	vec3 p = VERTEX*1.85+vec3(data.z,t*2.8,t);
	eddy = noise3(p)-0.5;
	if (k == 4 || k >= 10) {
		// All three shells use the same centre line. Bends are fractions of the length,
		// independent of the thickness. The ends close at the poles.
		float v = 1.0-UV.y;
		float row = floor(v*6.0+0.5);
		float bend = sin(row*2.81+data.z)*0.15+sin(row*5.3+data.z)*0.105;
		float reach = length(MODEL_MATRIX[1].xyz)/max(length(MODEL_MATRIX[0].xyz),0.0001);
		vec2 offset = vec2(bend,cos(row*4.32+data.z)*0.078);
		float shape = smoothstep(0.0,0.12,min(v,1.0-v));
		vec2 radial = VERTEX.xz/max(0.0001,length(VERTEX.xz));
		VERTEX.xz = shape*(offset*reach+radial*(1.31-v*0.75+eddy*0.34));
		VERTEX.y = v*2.0-1.0;
		NORMAL.y *= 0.035;
	} else if (k == 5) {
		float v = 1.0-UV.y;
		float reach = length(MODEL_MATRIX[1].xyz)/max(length(MODEL_MATRIX[0].xyz),0.0001);
		VERTEX.xz *= 1.0+eddy*0.46;
		VERTEX.x += sin(3.14159265*v)*data.z*reach;
		VERTEX.y = 2.0*v-1.0;
		NORMAL.y *= 0.09;
	} else if (k == 8) {
		float a = UV.x*3.14159265;
		float b = UV.y*6.2831853;
		vec3 ray = vec3(cos(a),0.0,sin(a));
		NORMAL = ray*cos(b)+vec3(0.0,sin(b),0.0);
		VERTEX = ray + NORMAL*0.061;
	} else if (k == 6) {
		float point = abs(VERTEX.x*VERTEX.x-VERTEX.z*VERTEX.z);
		VERTEX.xz *= 0.24+0.76*point;
		VERTEX.y *= 0.30;
	} else if (k >= 7) {
		VERTEX.xz *= 1.0-abs(VERTEX.y)*0.90;
		if (k == 9) {
			VERTEX.xz *= 1.0+0.50*VERTEX.y;
			VERTEX.x += 0.81*VERTEX.y*VERTEX.y;
			VERTEX.z *= 0.28;
		}
	} else if (k == 3) {
		VERTEX *= 1.0+eddy*0.34;
		VERTEX.x += held*1.55*sin(data.z*3.1);
		VERTEX.y += held*0.68*cos(data.z);
		// Colour carries the offset of the flash from this cloud's centre in metres.
		lamp = mat3(VIEW_MATRIX)*(COLOR.rgb-vec3(0.5)-mat3(MODEL_MATRIX)*VERTEX);
		NORMAL = normalize(NORMAL+vec3(eddy,noise3(p.yzx)-0.5,noise3(p.zxy)-0.5)*0.72);
	} else {
		if (k >= 4 || data.z < 0.0) {
			if (abs(VERTEX.y) < 0.98) {
				VERTEX.xz = normalize(VERTEX.xz);
				VERTEX.y *= 1.31;
			}
			NORMAL.y *= 0.12;
		}
		if (data.z < -1.5) VERTEX.xz *= 0.77+0.34*cos(local.y*4.4+t*37.0);
		VERTEX.xz *= 1.0+eddy*(k==2 ? 0.52 : 0.19);
	}
}
void fragment() {
	int k = int(data.x+0.5);
	vec3 n = normalize(NORMAL);
	float face = abs(dot(n,VIEW));
	float sun = dot(n,normalize(vec3(-0.52,0.8,0.38)));
	float a = data.w;
	vec3 c = core;
	if (k==3) {
		float curl = noise3(local*3.5+vec3(data.z,(data.y+held)*3.8,0.0))-0.5;
		c = mix(deep,smoke,smoothstep(-0.12,1.15,sun+curl*0.66));
		float beat = data.y + held;
		float spark = pow(max(0.0,sin(beat*52.0+data.z*1.8)),3.0);
		float flash = max(0.0,dot(n,normalize(lamp))) / (1.0+dot(lamp,lamp)*9.0);
		c += vec3(0.46,0.10,0.47)*smoothstep(0.32,1.0,-n.y+curl*0.52);
		c = mix(c,vec3(1.0,0.72,0.39),spark*smoothstep(0.08,0.63,flash+curl*0.53)*smoothstep(0.7,1.0,a));
		a *= smoothstep(0.19,0.86,face+curl*0.33-0.08);
	} else if (k==12) {
		c = mix(deep,vec3(0.71,0.32,1.0),smoothstep(0.08,0.62,face));
		c = mix(c,vec3(1.0,0.88,1.0),smoothstep(0.72,0.95,face));
	} else if (k==10) {
		c = core;
	} else if (k==11) {
		c = mix(smoke,core,face);
		a *= smoothstep(0.18,0.62,face+eddy*0.8);
	} else if (k>=6) {
		vec3 plane = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		float lit = dot(plane,normalize(vec3(-0.65,0.70,0.32)));
		c = mix(vec3(0.68,0.31,0.035),main,smoothstep(-0.75,0.34,lit));
		c = mix(c,core,smoothstep(0.30,0.85,lit)+0.28*face);
		if (k==9) {
			float shaft = 1.0-smoothstep(0.03,0.16,abs(local.x));
			c = mix(c,core,0.25+0.56*shaft);
		}
	} else if (k==5) {
		c = mix(deep,vec3(0.58,0.29,1.0),smoothstep(0.50,1.0,face+eddy*0.34));
		c = mix(c,smoke,smoothstep(0.89,1.09,face+eddy*0.24)*0.72);
	} else if (k==2) {
		float w = noise3(local*vec3(5.0,2.0,5.0)+vec3(data.z,data.y*4.0,0.0));
		c = mix(main,core,face*w);
		a *= smoothstep(0.32,0.78,w+eddy*0.45)*face;
	} else if (k!=0) {
		c = mix(vec3(0.83,0.38,0.025),main,smoothstep(0.05,0.64,face+0.15*sun));
		c = mix(c,core,smoothstep(0.64,0.97,face+eddy*0.21));
		if (k==1 || k==4) a *= 1.0-0.72*face*face;
	}
	if (k <= 2 && data.z < -1.5) {
		float wave = 0.5+0.5*cos(local.y*4.4+(data.y+held)*37.0);
		c = mix(c,core,wave*wave);
		a *= 0.42+0.58*wave;
	}
	ALBEDO = c;
	ALPHA = a;
}
