// The painted distance of a duel: a strip that goes around the horizon and stays where it is when the camera moves.

uniform sampler2D strip : source_color, filter_linear, repeat_enable;
// Turns of the strip per full circle, where it begins, row of the horizon, height of the strip in units of its slope.
uniform vec4 strip_place = vec4(5.0, 0.0, 0.6667, 0.47);
uniform vec3 strip_tint : source_color = vec3(1.0);
uniform vec3 sky_deep = vec3(0.92, 0.95, 1.0);
// 1 over the exposure of the picture.
uniform float strip_light = 1.4;
// Contrast and colour strength that the environment adds at the end.
uniform vec2 grade = vec2(1.0);
// Stars and a moon for the dark hours, 0 to 1.
uniform float night = 0.0;

vec3 to_light(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 to_paint(vec3 c) {
	return max(vec3(1.055) * pow(max(c, vec3(0.0)), vec3(0.416666667)) - vec3(0.055), vec3(0.0));
}

// What a surface has to be painted with so that, lit `strength` times as bright, the camera's film curve (filmic,
// white 1) shows `c`. This renderer takes ALBEDO, EMISSION and the sky's COLOR as paint and turns them into light itself.
vec3 before_film(vec3 c, vec3 strength) {
	c = mix(vec3(dot(c, vec3(0.33333))), c, 1.0 / grade.y);
	c = clamp((c - 0.5) / grade.x + 0.5, 0.0, 1.0);
	vec3 k = min(to_light(c), vec3(0.985)) * 0.5784 + 0.033333;
	vec3 a = 0.88 * (1.0 - k);
	vec3 b = 0.6 * (0.1 - k);
	return to_paint((-b + sqrt(max(b * b - 0.8 * a * (0.01 - 0.3 * k), vec3(0.0)))) / (2.0 * a) * strength);
}

vec3 strip_at(vec3 dir) {
	float flat_long = max(length(dir.xz), 0.02);
	float slope = dir.y / flat_long;
	// More of the sky fits above the hills: it is pressed together towards the top.
	slope += 1.6 * max(slope, 0.0) * max(slope, 0.0);
	float top = strip_place.z * strip_place.w * 0.98;
	float free = top * 0.65;
	slope = slope > free ? top - (top - free) * exp((free - slope) / (top - free)) : slope;
	// So is the land below the horizon; the picture never runs out on either side.
	float room = (1.0 - strip_place.z) * strip_place.w * 0.98;
	slope = slope < 0.0 ? -room * (1.0 - exp(slope / room)) : slope;
	vec2 at = vec2(atan(dir.x, -dir.z) / 6.2831853 * strip_place.x + strip_place.y, clamp(strip_place.z - slope / strip_place.w, 0.003, 0.997));
	vec3 c = textureLod(strip, at, 0.0).rgb;
	// Deeper towards the top of the picture, as in the paintings.
	c *= mix(vec3(1.0), sky_deep, smoothstep(0.02, 0.22, slope));
	return c * strip_tint;
}
