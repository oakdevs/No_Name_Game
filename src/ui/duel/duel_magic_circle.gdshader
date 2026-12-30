shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform float strength = 0.0;
uniform float turn = 0.0;
varying vec2 at;
void vertex() { at = VERTEX.xz * 2.0; }
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	float r = length(at);
	float angle = atan(at.y, at.x);
	float a = line(r - 0.94, 0.050) + line(r - 0.74, 0.034);
	float sign_at = fract((angle + turn) / 6.28318 * 18.0);
	float which = floor((angle + turn) / 6.28318 * 18.0);
	float high = 0.35 + 0.65 * fract(sin(which * 12.9) * 437.5);
	a += step(abs(r - 0.845), 0.060 * high) * smoothstep(0.30, 0.20, abs(sign_at - 0.5)) * 0.9;
	float star = 0.0;
	for (int i = 0; i < 6; i++) {
		float way = float(i) * 1.047198 - turn * 1.6;
		star = max(star, line(dot(at, vec2(cos(way), sin(way))) - 0.37, 0.032));
	}
	a += star * step(r, 0.74);
	a = clamp(a, 0.0, 1.0) + smoothstep(1.0, 0.0, r) * 0.30;
	float tooth = abs(fract((angle-turn)*1.90986)-0.5);
	a += line(r - 0.65 + tooth*0.42,0.026);
	ALBEDO = mix(vec3(0.17,0.065,0.16), mix(main,core,smoothstep(0.85,1.18,a)),smoothstep(0.26,0.72,a));
	a = max(a,0.60*step(r,0.98));
	ALPHA = clamp(a, 0.0, 1.0) * strength * step(r, 1.0);
}
