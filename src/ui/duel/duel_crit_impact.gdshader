shader_type canvas_item;
render_mode unshaded;

// Print the actual held image, retaining the shape of the floor, shadows and the thin edge of a blade.
uniform vec2 wound;
uniform vec4 steel : source_color;
uniform float aspect;
uniform int beat;
uniform float progress;

float fleck(float seed) {
	return fract(sin(seed * 74.19) * 1837.31);
}

void fragment() {
	vec3 scene = COLOR.rgb;
	vec2 q = (UV - wound) * vec2(aspect, 1.0);
	float d = length(q);
	float lum = dot(scene, vec3(0.27, 0.63, 0.10));
	vec3 paper = vec3(1.0, 0.97, 0.84);
	vec3 ink = vec3(0.014, 0.016, 0.069);
	// One dark print, one coloured print, then the real light breaks through from the wound.
	vec3 dye = steel.rgb * steel.rgb;
	vec3 dark = mix(ink, dye, 0.24 * smoothstep(0.16, 0.38, lum));
	vec3 cut = mix(dark, paper, smoothstep(0.42, 0.55, lum));
	vec3 paint = mix(cut, scene, 0.25);
	if (beat > 0) {
		vec3 charged = mix(dye * 0.52, paper, smoothstep(0.39, 0.62, lum));
		paint = mix(mix(ink, charged, smoothstep(0.14, 0.34, lum)), scene, 0.34);
	}
	// Uneven shafts rise from the same point. Keep the centre and lit surfaces clear.
	float angle = atan(q.y, q.x + 0.00001) * 12.0;
	float n = fleck(floor(angle));
	float start = 0.09 + 0.33 * n;
	float width = 0.025 + 0.13 * fleck(floor(angle) + 13.0);
	float edge = abs(fract(angle) - 0.5);
	float ray = (1.0 - smoothstep(width * 0.3, width, edge)) * smoothstep(start, start + 0.24, d);
	if (beat == 0) {
		ray *= 0.2;
	}
	paint = mix(paint, mix(steel.rgb, paper, n), ray * (1.0 - smoothstep(0.28, 0.48, lum)));
	if (beat == 2) {
		float radius = progress * 1.7 - 0.15;
		paint = mix(scene, paint, smoothstep(radius, radius + 0.18, d + 0.13 * n));
	}
	COLOR.rgb = paint;
}
