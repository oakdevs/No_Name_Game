shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
varying vec2 at;
varying vec4 tint;
varying float ground;
void vertex() {
	tint = COLOR;
	ground = INSTANCE_CUSTOM.x;
	at = VERTEX.xy;
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	VERTEX = middle + (ground > 0.5 ? mat3(VIEW_MATRIX) * vec3(at.x,0.0,at.y) : vec3(at,0.0)) * size;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	if (ground > 0.5) {
		float d = dot(at,at);
		ALBEDO = main;
		ALPHA = tint.a * exp(-4.6*d) * (1.0-smoothstep(0.60,1.0,d));
	} else {
		float near = clamp(1.0 - length(at), 0.0, 1.0);
		// It tints what is behind it: added light would only turn a bright sky white.
		ALBEDO = mix(main, core, pow(near, 1.6));
		ALPHA = clamp((pow(near, 1.7) * 0.75 + pow(near, 5.0) * 0.5) * tint.a, 0.0, 1.0);
	}
}
