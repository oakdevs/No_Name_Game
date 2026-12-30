shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// A painted flame on a square that always faces the camera.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float beat = 0.0;

void vertex() {
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * size, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(cross(right, vec3(0.0, 1.0, 0.0)) * size, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 0.9 + beat;
	float a = texture(noise_tex, vec2(UV.x * 0.55 + beat, UV.y * 0.42 + t * 0.55)).r - 0.5;
	float b = texture(noise_tex, vec2(UV.x * 1.3 - beat, UV.y * 0.9 + t * 1.05)).r - 0.5;
	p.x += (a * 0.8 + b * 0.35) * p.y * 1.3;
	// Three tongues, the middle one tallest.
	float body = 0.0;
	for (int i = 0; i < 3; i++) {
		float x = float(i - 1) * 0.36;
		float tall = i == 1 ? 0.95 : 0.60 + 0.12 * sin(t * 3.0 + float(i) * 2.0);
		float y = p.y / tall;
		float w = 0.44 * pow(max(1.0 - y, 0.0), 0.75) * (0.55 + 0.9 * sqrt(max(y, 0.0)) * (1.0 - 0.5 * y));
		body = max(body, 1.0 - abs(p.x - x * (1.0 - 0.45 * y)) / max(w, 0.001));
	}
	body *= step(0.0, p.y);
	float shape = body + a * 0.30 * smoothstep(-0.4, 0.2, body);
	// Nothing reaches the rim of the square.
	shape -= smoothstep(0.75, 1.0, abs(UV.x * 2.0 - 1.0)) + smoothstep(0.85, 1.0, p.y);
	float hot = clamp(shape * 1.15 - p.y * 0.55, 0.0, 1.0);
	vec3 c = mix(vec3(0.95, 0.20, 0.02), vec3(1.0, 0.52, 0.06), smoothstep(0.02, 0.35, hot));
	c = mix(c, vec3(1.0, 0.88, 0.40), smoothstep(0.30, 0.70, hot));
	ALBEDO = c * 1.6;
	ALPHA = smoothstep(0.02, 0.16, shape) * smoothstep(0.0, 0.05, p.y);
}
