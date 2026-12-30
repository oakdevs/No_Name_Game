shader_type canvas_item;
render_mode unshaded;
uniform float phase;
uniform float side;
uniform vec4 ink : source_color;
uniform vec4 steel : source_color;
uniform vec2 origin = vec2(0.64, 0.5);
uniform vec2 across = vec2(0.8, 0.6);

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(19.31, 71.87))) * 1997.7);
}

void fragment() {
	vec2 q = UV;
	if (side < 0.0) { q.x = 1.0 - q.x; }
	float tear = smoothstep(0.79, 1.0, phase);
	float seam = dot(q - origin, across);
	float gap = tear * (0.54 * (abs(across.x) + abs(across.y)) + abs(dot(origin - vec2(0.5), across)));
	q -= sign(seam) * gap * across;
	if (q.x < 0.0 || q.x > 1.0) { discard; }
	float v = q.y + 0.21 * (q.x - 0.5);
	float bristle = grain(vec2(q.x * 17.0, v * 218.0));
	float limit = smoothstep(0.0, 0.13, phase) * 1.38 - 0.12;
	float edge = min(v - 0.12, 0.87 - v);
	float nick = abs(seam) - gap;
	if (edge < 0.0 || nick < 0.0 || q.x > limit + (v - 0.5) * 0.24 + bristle * 0.10) { discard; }

	// Broad loaded stroke, a broken rake of dry pigment and a fine bright lip.
	float u = q.x - 0.32 * phase;
	float stroke = v + 0.11 * u - 0.1 * u*u;
	float rag = 0.85 + 0.15 * sin(32.0 * u + stroke * 298.0);
	vec3 base = vec3(0.025, 0.036, 0.085);
	vec3 paint = mix(base, ink.rgb, 0.24 + 0.43 * sin(q.x * 3.14));
	if (abs(stroke - 0.51) < 0.16 + 0.045 * rag - 0.12 * u) { paint = ink.rgb * (0.87 + rag * 0.13); }
	if (abs(stroke + u * 0.17 - 0.7) < (0.11 - 0.1 * u) * rag) { paint = mix(paint, steel.rgb, 0.52); }
	if (abs(stroke - 0.27) < 0.028 * rag || abs(v - 0.8 + 0.3*u) < 0.016 * rag) { paint = mix(paint, base, 0.8); }
	for (int i = 0; i < 4; i++) {
		float x = fract(q.x * 0.74 - phase * 1.98 + float(i) * 0.39);
		float y = abs(v - (0.21 + 0.175 * float(i)) + 0.045 * x);
		float w = 0.018 * smoothstep(0.0, 0.32, x) * (1.0 - smoothstep(0.32, 0.38, x));
		paint = mix(paint, steel.rgb, 0.64 * (1.0 - smoothstep(w, w + 0.005, y)) * smoothstep(0.0, 0.004, w));
	}
	vec4 hero = texture(TEXTURE, q);
	vec3 result = mix(paint, hero.rgb, hero.a);
	if (edge < 0.033) { result = base; }
	if (edge < 0.012 + bristle * 0.005) { result = steel.rgb; }
	if (phase > 0.77 && nick < 0.011) { result = mix(steel.rgb, vec3(1.0), 0.65); }
	COLOR = vec4(result, 1.0);
}
