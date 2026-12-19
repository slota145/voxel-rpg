shader_type spatial;
// Terrain, trees and houses: colours come from the vertices (sRGB). The vertex alpha carries extra meaning:
// 1 = still; between 0.1 and 1 = sways in the wind (the lower, the more: leaves, grass tops);
// below 0.05 = glows (lamps).
render_mode cull_back;

uniform float sway = 0.09;
uniform float glow_energy = 2.5;

varying float v_glow;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	float a = COLOR.a;
	v_glow = a < 0.05 ? 1.0 : 0.0;
	if (a > 0.05 && a < 0.99) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float w = 1.0 - a;
		float t = TIME * 1.7 + world.x * 0.31 + world.z * 0.23;
		float gust = 0.6 + 0.4 * sin(TIME * 0.37 + world.x * 0.05);
		VERTEX.x += (sin(t) + 0.35 * sin(t * 2.3)) * sway * w * gust;
		VERTEX.z += cos(t * 0.83) * sway * 0.6 * w * gust;
	}
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	if (v_glow > 0.5) {
		EMISSION = COLOR.rgb * glow_energy;
	}
}
