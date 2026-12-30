shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled, shadows_disabled;
#include "duel_magic_noise.gdshaderinc"
uniform float seconds;
uniform vec3 source;
varying vec4 data;
varying vec3 local;
varying vec3 world;

void vertex() {
	data = INSTANCE_CUSTOM;
	local = VERTEX;
	float time = seconds * (data.x >= 4.0 ? 1.1 : 3.8);
	vec3 p = VERTEX * 2.1 + vec3(data.y,-time,0.0);
	float n = noise3(p) - 0.5;
	float f = noise3(p*2.2+time) - 0.5;
	if (data.x < -0.5) {
		float t = VERTEX.y*0.5+0.5;
		float a = t*(1.14+sin(data.y)*0.68)+n*0.49;
		VERTEX.xz *= (1.5-t)*(1.0+n*0.88);
		VERTEX.xz += vec2(cos(a),sin(a))*(data.w*(0.73+sin(4.0*t)*0.29)+f*t*1.55);
		VERTEX.y = t + f*t*0.32;
	} else if (data.x == 3.0) {
		float t = VERTEX.y*0.5+0.5;
		float a = t*3.95 + n*0.6;
		VERTEX.xz *= (1.28-t)*(1.0+n*0.55);
		VERTEX.xz += vec2(cos(a),sin(a))*(data.w*(1.0-t*0.38)+t*f*1.55);
		VERTEX.y = t + f*t*0.18;
	} else {
		VERTEX *= 1.0+(n+f*0.47)*(data.x>=4.0 ? 0.48 : 0.12+data.x*0.107+data.w*0.24);
	}
	NORMAL = normalize(NORMAL+vec3(n,f,-n)*0.35);
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	float kind = round(data.x);
	float heat = data.z;
	float depth = clamp(dot(normalize(NORMAL),VIEW),0.0,1.0);
	vec3 p = local*2.35+data.y;
	p.y -= seconds*(kind>=4.0 ? 0.73 : 2.6);
	float n = noise3(p);
	float f = noise3(p*2.21+n*0.7);
	float field = n*0.68+f*0.32;
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX)*NORMAL+vec3(f-0.5,n-0.5,0.0)*0.62);
	float sun = dot(normal,vec3(-0.62,0.66,0.42))*0.5+0.5;
	vec3 soot = mix(vec3(0.105,0.082,0.126),vec3(0.57,0.54,0.56),sun*sun);
	if (kind>=4.0) {
		vec3 ray = source-world;
		float lit = max(dot(normal,normalize(ray+vec3(0.0001))),0.0);
		if (kind>4.5) { soot = mix(soot,vec3(0.94,0.70,0.44),0.52); }
		ALBEDO = soot*(0.65+field*0.66)+heat*(0.15+lit)*vec3(1.1,0.42,0.055);
		ALPHA = data.w*smoothstep(0.24,0.98,depth+field*0.35-0.19)*smoothstep(0.12,0.54,field);
	} else {
		float fire = depth*0.68 + field*0.84 + sun*0.23;
		float alpha = 1.0;
		if (kind< -0.5) {
			fire -= 0.18 + local.y*0.31;
			alpha = smoothstep(0.15,0.63,field-local.y*0.23)*smoothstep(-1.0,-0.35,local.y);
		} else if (kind<0.5) {
			fire += 0.49;
		} else if (kind<1.5) {
			alpha = 1.0-smoothstep(0.53,0.68,field)*0.92;
		} else if (kind<2.5) {
			fire -= 0.39;
			alpha = (1.0-smoothstep(0.34,0.55,field))*smoothstep(0.02,0.37,depth);
		} else {
			fire -= local.y*0.39;
			alpha = smoothstep(0.14,0.55,field-local.y*0.21)*(0.74+0.26*local.y);
		}
		if (kind>=0.0 && kind<2.5 && data.w>0.0) {
			float cooling = (1.0-heat)*(0.93-field)+data.w*0.17;
			fire += (field-0.55)*0.79-cooling;
			if (kind>1.5) {
				alpha = (1.0-smoothstep(0.18+cooling,0.43+cooling,field))*smoothstep(0.0,0.41,depth);
				fire += 0.23;
				alpha *= 0.76*smoothstep(0.2,0.54,heat);
			}
		}
		vec3 color = mix(soot*0.89+vec3(0.13,0.024,0.0),vec3(0.96,0.28,0.018),smoothstep(0.28,0.64,fire));
		color = mix(color,vec3(1.0,0.68,0.025),smoothstep(0.58,1.02,fire));
		color = mix(color,vec3(1.0,1.0,0.81),smoothstep(1.0,1.29,fire));
		ALBEDO = mix(soot,color,smoothstep(0.04,0.65,heat));
		ALPHA = alpha*smoothstep(0.0,0.44,heat)*(0.15+0.85*smoothstep(0.0,0.45,depth));
	}
}
