shader_type spatial;
render_mode diffuse_lambert, specular_disabled, fog_disabled;
// Ground of a duel: under every fighter the terrain of its tile, each with a trodden middle and a verge; far away it
// melts into the painted distance.
#include "distance.gdshaderinc"

// Anisotropic filtering would be sharper far away, but costs ten times as much where the processor draws. A small bias
// towards the finer pictures does nearly the same.
const float SHARPER = -0.7;
uniform sampler2D left_path : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D right_path : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D left_verge : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D right_verge : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 left_path_tint = vec3(1.0);
uniform vec3 right_path_tint = vec3(1.0);
uniform vec3 left_verge_tint = vec3(1.0);
uniform vec3 right_verge_tint = vec3(1.0);
// Repeats per metre: left path, right path, left verge, right verge.
uniform vec4 repeats = vec4(0.4);
// Where the path ends: left behind, left in front, right behind, right in front.
uniform vec4 edges = vec4(-1.3, 1.7, -1.3, 1.7);
// How wavy that edge is, and how much the path mirrors the sky: left, right.
uniform vec4 ways = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec3 haze : source_color = vec3(0.8, 0.9, 1.0);
// Where the ground begins to melt into the distance and where it is gone, metres behind the fight.
uniform vec2 melt = vec2(5.0, 11.0);
uniform float gain = 1.0;
// Shade of leaves on the ground in front.
uniform float dapple = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 side(sampler2D path, sampler2D verge, vec3 path_tint, vec3 verge_tint, vec2 often, vec2 edge, float wavy, float broad, float fine, out float on_path) {
	vec2 p = world.xz;
	float off = ((broad - 0.5) * 1.1 + (fine - 0.5) * 0.5) * wavy;
	// In front the grass comes further in at the corners than in the middle.
	float front = edge.y + (0.55 * smoothstep(1.3, 0.2, abs(p.x)) - 0.55 * smoothstep(1.4, 2.4, abs(p.x))) * wavy;
	on_path = smoothstep(-0.05, 0.05, p.y - edge.x - off * 0.6) * smoothstep(-0.05, 0.05, front - p.y + off * 0.6);
	vec3 a = texture(path, p * often.x, SHARPER).rgb * path_tint;
	vec3 v = mix(texture(verge, p * often.y, SHARPER).rgb, texture(verge, vec2(p.y, -p.x) * often.y * 0.61, SHARPER).rgb, smoothstep(0.40, 0.60, fine)) * verge_tint;
	// A dark, worn lip where the turf ends.
	float lip = on_path * (1.0 - on_path) * 4.0 * wavy;
	return mix(v, a, on_path) * (1.0 - 0.22 * lip);
}

void fragment() {
	float broad = texture(noise_tex, world.xz * 0.055).r;
	float fine = texture(noise_tex, world.zx * 0.31 + 0.3).r;
	float on_left;
	float on_right;
	vec3 a = side(left_path, left_verge, left_path_tint, left_verge_tint, repeats.xz, edges.xy, ways.x, broad, fine, on_left);
	vec3 b = side(right_path, right_verge, right_path_tint, right_verge_tint, repeats.yw, edges.zw, ways.y, broad, fine, on_right);
	float over = smoothstep(-0.10, 0.10, world.x + (fine - 0.5) * 0.9 + (broad - 0.5) * 1.3);
	vec3 c = mix(a, b, over) * (0.88 + 0.24 * broad);
	float mirror = mix(on_left * ways.z, on_right * ways.w, over);
	// Light that falls through a crown outside the picture.
	vec2 slant = vec2(world.x * 0.8 + world.z * 0.35, world.z);
	float leaves = texture(noise_tex, slant * vec2(0.30, 0.62) + 0.17).r * 0.55 + texture(noise_tex, slant * vec2(1.1, 2.1)).r * 0.45;
	float shade = smoothstep(0.45, 0.60, leaves) * dapple * smoothstep(0.70, 1.9, world.z + (broad - 0.5) * 0.8);
	c *= mix(vec3(1.0), vec3(0.62, 0.63, 0.74), shade);

	// The front of the picture lies a little darker and leads the eye to the fight.
	c *= 1.0 - 0.20 * smoothstep(0.9, 2.6, world.z);

	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	float gone = smoothstep(melt.x, melt.y, -world.z + (broad - 0.5) * 2.2 + abs(world.x) * 0.04);
	float veil = 0.55 * smoothstep(1.5, melt.y, -world.z);
	// In full sun the ground looks exactly as it is painted.
	vec3 lit = to_light(before_film(c, vec3(gain)));
	vec3 own = vec3(0.0);
	if (mirror > 0.0) {
		vec3 up = normalize(vec3((fine - 0.5) * 0.05, 1.0, (broad - 0.5) * 0.05));
		vec3 back = reflect(eye, up);
		float f = mirror * mix(0.10, 0.75, pow(1.0 - clamp(dot(-eye, up), 0.0, 1.0), 4.0));
		own = strip_at(vec3(back.x, abs(back.y) + 0.10, back.z)) * f;
		lit *= 1.0 - f;
	}
	vec3 far = strip_at(eye);
	ALBEDO = to_paint(lit * (1.0 - veil) * (1.0 - gone));
	EMISSION = before_film(mix(own * (1.0 - veil), far, gone) + haze * veil * (1.0 - gone), vec3(strip_light));
	ROUGHNESS = 1.0;
}
