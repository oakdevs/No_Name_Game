shader_type sky;
// Sky and far country of a duel.
#include "distance.gdshaderinc"

float star(vec2 p) {
	vec2 i = floor(p);
	vec2 h = fract(sin(vec2(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)))) * 43758.5453);
	float d = length(fract(p) - 0.2 - 0.6 * h);
	return smoothstep(0.075 * h.x + 0.02, 0.0, d) * step(0.55, h.y);
}

void sky() {
	vec3 c = strip_at(EYEDIR);
	if (night > 0.0) {
		vec2 p = vec2(atan(EYEDIR.x, -EYEDIR.z), EYEDIR.y) * 26.0;
		c += vec3(0.62, 0.70, 0.90) * (star(p) + 0.6 * star(p * 1.7 + 9.3)) * smoothstep(0.10, 0.26, EYEDIR.y) * night;
		float m = distance(vec2(atan(EYEDIR.x, -EYEDIR.z), EYEDIR.y), vec2(-0.30, 0.175));
		c += (vec3(0.85, 0.88, 0.95) * smoothstep(0.0175, 0.0155, m) * (0.86 + 0.14 * smoothstep(-0.010, 0.012, EYEDIR.y - 0.175)) + vec3(0.10, 0.13, 0.22) * exp(-m * 14.0)) * night;
	}
	if (AT_CUBEMAP_PASS) {
		// What metal mirrors: the same picture, never brighter than the lamps.
		COLOR = c * 0.75;
	} else {
		COLOR = before_film(c, vec3(strip_light));
	}
}
