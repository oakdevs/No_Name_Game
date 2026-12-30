shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform float strength;
uniform float hit;
uniform float origin_y;
void fragment() {
	float r = length(UV);
	float rim = smoothstep(0.93,0.99,r);
	float fresnel = pow(1.0-abs(dot(normalize(NORMAL),VIEW)),2.0);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float shine = smoothstep(0.95,1.0,dot(ray,vec3(-0.62,0.66,0.42)));
	float arc = 1.0-smoothstep(0.006,0.021,abs(r-0.84));
	float crest = 1.0-smoothstep(0.01,0.043,abs(abs(UV.x)*1.52+abs(UV.y)-0.49));
	float wave = (1.0-smoothstep(0.0,0.17,abs(length(UV-vec2(0.0,origin_y))-hit*(1.26-0.74*origin_y))))*step(0.001,hit);
	// The struck cell and its neighbours flare in turn on the front face.
	vec2 grid = vec2(1.0,1.7320508);
	vec2 point = (UV-vec2(0.0,origin_y))*3.2;
	vec2 a = mod(point, grid)-grid*0.5;
	vec2 b = mod(point-grid*0.5, grid)-grid*0.5;
	vec2 cell = dot(a,a)<dot(b,b) ? a : b;
	float pulse = 1.0-smoothstep(0.54,1.37,abs(length(point-cell)-hit*4.8));
	wave = max(wave,pulse*step(0.001,hit)*(1.0-UV2.x));
	float etch = (arc+crest)*(1.0-UV2.x);
	vec3 sky = mix(vec3(0.12,0.11,0.41),main,0.38+ray.y*0.37);
	ALBEDO = mix(sky,core,clamp(0.65*fresnel+0.72*shine+etch+rim*(0.72+0.25*UV.y)+wave,0.0,1.0));
	ALPHA = strength*min(0.94,0.14+fresnel*0.44+0.52*shine+rim*0.82+etch*0.78+wave*0.46);
}
