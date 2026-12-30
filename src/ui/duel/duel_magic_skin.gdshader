shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform vec3 deep : source_color;
varying vec3 p;
varying vec4 data;
varying float opacity;
varying float height;
varying float elevation;
// Smooth three-dimensional interference, sampled in the moving skin.
float swell(vec3 v) {
	return dot(sin(v + cos(v.zxy * 1.41)), cos(v.yzx * 0.86)) * 0.39;
}
void vertex(){
	data = INSTANCE_CUSTOM;
	opacity = COLOR.a;
	int k = int(data.x + 0.5);
	float t = data.y;
	float phase = data.z;
	p = VERTEX;
	float h = 0.5 + asin(clamp(p.y,-1.0,1.0))/3.14159;
	height = h;
	float f = swell(p*3.4 + vec3(phase,t*1.7,-t));
	float rough = k==5 ? 0.085 : (k==2 || k==8 || k==11 ? 0.22 : 0.055);
	VERTEX *= 1.0 + f*rough;
	elevation = (MODEL_MATRIX * vec4(VERTEX,1.0)).y;
	if(k==3 || k==4 || k==8){
		float a = phase + h*4.65 - t*6.0;
		float bend = k==4 ? data.w*sin(h*3.35)*h*2.45 : data.w*sin(a);
		VERTEX.xz *= (1.38-h*1.29);
		VERTEX.y = h*2.0-1.0;
		VERTEX.xz += vec2(bend,cos(a)*0.84)*sin(h*2.05);
		NORMAL.y *= 0.3;
	} else if(k==9){
		float a = UV.x*6.283185;
		vec3 arm = vec3(sin(a),0.0,cos(a));
		p = arm;
		vec2 side = vec2(cos(UV.y*6.283185),-sin(UV.y*6.283185));
		NORMAL = arm*side.x + vec3(0.0,side.y,0.0);
		VERTEX = arm + NORMAL*data.w*(1.0+0.22*f);
	}
}
void fragment(){
	int k = int(data.x+0.5);
	vec3 q = p*3.7 + vec3(data.z,data.y*1.7,-data.y);
	float f = swell(q) + 0.42*swell(q*2.31);
	vec3 n = normalize(NORMAL + (k==5 ? 0.38 : 0.09)*sin(q.yzx+f*2.2));
	float d = max(0.0,dot(n,VIEW));
	float sun = max(0.0,dot(n,vec3(-0.53,0.73,0.43)));
	float shine = pow(sun,19.0);
	float hot = clamp(0.51*d + 0.46*sun + 0.21*f,0.0,1.0);
	vec3 c = mix(deep,main,hot);
	float a = 1.0;
	if(k==0){
		c = mix(main,core,smoothstep(0.0,0.64,d))+0.14*d;
	} else if(k==1){
		c = mix(deep*0.28,main,0.18*sun+0.39*pow(1.0-d,2.0)+0.18*f)+core*shine*0.52;
		a = 1.0-0.98*smoothstep(0.963,0.999,d);
	} else if(k==2){
		c = mix(main,core,smoothstep(0.1,0.85,f+0.42*sun));
		a = smoothstep(-0.24,0.45,f)*(1.0-0.77*d);
	} else if(k==3 || k==4 || k==11){
		c = mix(deep*0.43,main,hot*hot*1.12)+core*shine*0.49;
		if(k==11) a = smoothstep(-0.12,0.46,d+f*0.35);
	} else if(k==5){
		float fold = smoothstep(0.24,0.82,0.34+0.43*f+0.28*sun-0.21*n.y);
		c = mix(deep*0.72,main,0.18*sun + 0.66*fold*fold) + core*0.29*pow(fold,5.0);
		if(data.w > 1.5){
			float curl = 1.0 - smoothstep(0.07,0.48,abs(p.y + 0.38*p.x + f*0.23));
			c = mix(deep,core,curl*(0.57+0.36*fold));
		}
		// Fade with the undisturbed normal. A bent normal can point at us even at the silhouette.
		float depth = max(0.0,dot(normalize(NORMAL),VIEW));
		a = smoothstep(0.31,0.93,depth)*smoothstep(0.0,0.135,elevation)
			*clamp(0.60+0.31*f+0.18*d,0.0,0.96);
	} else if(k==6){
		c = mix(deep,main,0.26*d+0.56*max(0.0,-n.y))+core*(shine+0.6*pow(1.0-d,2.0));
		c += core*(0.65*pow(sun,7.0)+0.5*max(0.0,-n.y));
		a = (0.91-0.36*d)*smoothstep(0.23,0.59,d);
	} else if(k==7){
		vec2 eye = vec2(abs(p.x)-0.31,p.y+0.09);
		float face = smoothstep(0.11,0.16,length(eye*vec2(1.0,0.55)));
		c = mix(deep*0.32,mix(main,core,smoothstep(0.0,0.85,d)+0.09*f),face);
		if(p.y>0.47+0.06*cos(10.0*p.x) || p.y< -0.82) c = deep*(0.36+sun)+core*shine;
	} else if(k==8 || k==9){
		c = mix(mix(deep,main,smoothstep(0.02,0.68,hot)),core,smoothstep(0.54,1.0,hot+height*0.45));
		a = smoothstep(-0.1,0.32,d+0.3*f);
		if(k==8) a *= smoothstep(0.04,0.52,d+f*0.26)*(1.0-smoothstep(0.62,1.04,height-f*0.16));
	} else if(k==12){
		c = deep*0.4 + main*0.35*shine;
	} else if(k==10){
		c = mix(vec3(1.0,0.52,0.04),core,d*d);
		c = mix(deep*0.24,c,smoothstep(0.08,0.18,abs(p.x)+p.y*p.y*0.24))+core*shine;
	}
	ALBEDO = c;
	ALPHA = clamp(a*opacity,0.0,1.0);
}
