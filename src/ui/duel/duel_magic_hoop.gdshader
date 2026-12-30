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

void vertex() {
	data = INSTANCE_CUSTOM;
	float angle = UV.x * 6.2831853;
	float cut = abs(data.z);
	float arc = angle - cut*0.24*sin(angle*2.0);
	vec3 axis = vec3(cos(arc),sin(arc),0.0);
	vec3 side = axis*cos(UV.y) + vec3(0.0,0.0,sin(UV.y));
	grain = drift(axis,data.x);
	float gap = smoothstep(0.02,0.25,cut);
	float width = data.y * mix(1.0,smoothstep(0.66*cut,0.98,abs(sin(angle))),gap);
	if (data.z < 0.0) width *= smoothstep(0.0,0.35,sin(angle));
	VERTEX = axis*(1.0+grain*0.005) + side*width;
	NORMAL = side;
}
void fragment() {
	float facing = max(0.0,dot(NORMAL,VIEW));
	float sun = dot(NORMAL,normalize(vec3(-0.52,0.79,0.34)));
	float h = clamp(0.31+0.38*sun+0.30*facing+0.09*grain,0.0,1.0);
	vec3 blue = mix(deep,vec3(0.04,0.40,1.0),h);
	vec3 c = mix(blue,main,smoothstep(0.45,0.98,h)*0.67);
	c = mix(c,mix(main,core,smoothstep(0.47,0.83,facing)*0.70),data.w*(0.21+0.79*facing));
	c = mix(c,core,smoothstep(0.84,1.0,h)*0.9);
	ALBEDO = c;
	ALPHA = 1.0 - smoothstep(0.66,1.12,abs(data.z));
}
