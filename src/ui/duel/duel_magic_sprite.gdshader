shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform vec3 deep : source_color;
uniform vec3 smoke : source_color;
varying vec4 kind;
varying vec2 at;
varying float strength;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	kind = INSTANCE_CUSTOM;
	strength = COLOR.a;
	at = VERTEX.xy;
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 along = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xy;
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(along);
	along = high > 0.0001 ? along / high : vec2(0.0, 1.0);
	VERTEX = middle + vec3(vec2(along.y, -along.x) * wide * at.x + along * high * at.y, 0.0);
	if ((kind.w >= 18.0 && kind.w < 22.0) || kind.w == 41.0) {
		VERTEX = middle + mat3(VIEW_MATRIX) * vec3(at.x * wide, 0.0, at.y * length(MODEL_MATRIX[1].xyz));
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float age = kind.x;
	int shape = int(kind.w + 0.5);
	float t = (at.y + 1.0) * 0.5;
	float r = length(at);
	vec2 q = at * 1.7 + vec2(kind.y * 17.0, kind.y * 31.0 - kind.z);
	float ragged = noise(q) * 0.65 + noise(q * 2.4) * 0.35 - 0.5;
	float a = 0.0;
	vec3 c = main;
	if (shape == 3) { // star with four points
		float d = sqrt(abs(at.x)) + sqrt(abs(at.y));
		a = smoothstep(1.0, 0.95, d) * (1.0 - age * age);
		c = mix(mix(deep, main, smoothstep(0.96, 0.84, d)), mix(core, vec3(1.0), 0.6), smoothstep(0.84, 0.62, d));
	} else if (shape == 5) { // ring
		float line = abs(r - 0.88 + ragged * 0.03);
		a = smoothstep(0.115, 0.09, line) * (1.0 - age);
		c = mix(mix(deep, main, smoothstep(0.095, 0.065, line)), core, smoothstep(0.05, 0.02, line));
	} else if (shape == 8) { // spark
		float w = 1.0 - abs(at.x) * 2.2 - at.y * at.y;
		a = smoothstep(0.0, 0.25, w) * (1.0 - smoothstep(0.5, 1.0, age));
		c = mix(main, core, smoothstep(0.35, 0.8, w) * (1.0 - age));
	} else if (shape == 40) {
		float falloff = max(0.0, 1.0 - r);
		c = mix(main, core, pow(falloff, 2.0));
		a = pow(falloff, 1.85) * 0.62;
	} else if (shape == 41) {
		c = mix(main, core, 0.6 * (1.0 - r));
		a = (1.0 - smoothstep(0.24, 0.97, r + 0.18 * ragged)) * (0.74 + ragged);
	} else {
		// A ragged footprint with branching seams in the broken ground.
		float edge = r + ragged * 0.31;
		float grain = noise(at * 38.0);
		float angle = atan(at.y, at.x + 0.00001);
		float vein = abs(sin(angle * 6.0 + noise(at*6.0)*3.4 + grain*0.58));
		float seam = 1.0 - smoothstep(0.014,0.09,vein*r);
		a = (1.0-smoothstep(0.41,0.97,edge)) * (1.0-smoothstep(0.28,1.0,age));
		if (shape == 18) {
			c = vec3(0.085,0.045,0.049);
			a *= 0.81 + ragged * 0.34;
		} else if (shape == 19) {
			c = mix(core,main,r);
			a *= seam;
		} else if (shape == 20) {
			c = mix(main,core,grain);
			a *= 0.29 + seam * 0.63 + ragged * 0.36;
		} else {
			c = vec3(0.76,0.57,0.38);
			a *= smoothstep(0.2,0.62,edge)*(0.49 + ragged);
		}
	}
	ALBEDO = c;
	ALPHA = a * strength;
}
