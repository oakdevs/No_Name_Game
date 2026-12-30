shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, fog_disabled;
// Props of the duel's scenery, painted by tools/duel_scenery. Alpha of the picture: 1 is lit, 0 glows by itself.
// Vertex colour: light that reaches the corner; alpha is how far the wind moves it.
#include "res://assets/models/duel/scenery/distance.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform sampler2D bump : hint_normal, filter_linear_mipmap;
uniform float bumpy = 0.0;
uniform vec3 tint = vec3(1.0);
uniform float gain = 1.0;
uniform float glow = 1.5;
uniform vec3 haze : source_color = vec3(0.8, 0.9, 1.0);
// Metres from the camera where the haze begins and where it is thickest, and how thick that is.
uniform vec3 veil = vec3(6.0, 17.0, 0.55);
uniform float wind = 0.02;

// Critical show: local wind on the flexible vertices, even on instanced patches.
uniform vec3 front = vec3(0.0, 0.0, -1.0);
uniform bool tuft = false;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.3 + at.x * 1.1 + at.z * 0.7) + 0.5 * sin(TIME * 2.9 + at.x * 2.3 + at.y * 3.0);
	VERTEX.x += sway * wind * COLOR.a;
	if (front.z >= 0.0) {
		vec2 away = MODEL_MATRIX[3].xz - front.xy;
		float t = front.z - length(away) / 6.2;
		float bend = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.16, 0.42, t));
		// Short return past upright as the gust moves on.
		bend -= 0.24 * smoothstep(0.30, 0.43, t) * (1.0 - smoothstep(0.43, 0.61, t));
		bend *= 1.0 - smoothstep(0.84, 1.0, front.z);
		vec3 outward = vec3(away.x, 0.0, away.y) / max(length(away), 0.001);
		vec3 local = transpose(mat3(MODEL_MATRIX)) * outward;
		local /= max(length(local), 0.001);
		if (tuft) {
			float height = max(VERTEX.y, 0.0);
			VERTEX += height * (local * sin(1.53 * bend) + vec3(0.0, cos(1.53 * bend) - 1.0, 0.0));
			// The underside catches the sun as the blades roll away from the impact.
			COLOR.rgb *= 1.0 + 0.52 * bend * smoothstep(0.005, 0.07, height);
		} else {
			VERTEX += local * COLOR.a * bend * 0.42;
		}
	}
}

void fragment() {
	vec4 c = texture(picture, UV);
	float h = smoothstep(veil.x, veil.y, -VERTEX.z) * veil.z;
	ALBEDO = before_film(c.rgb * tint, COLOR.rgb * gain * (1.0 - h));
	if (bumpy > 0.0) {
		NORMAL_MAP = texture(bump, UV).rgb;
		NORMAL_MAP_DEPTH = bumpy;
	}
	EMISSION = c.rgb * (1.0 - c.a) * glow + before_film(haze * h, vec3(strip_light));
	ROUGHNESS = 0.8;
}
