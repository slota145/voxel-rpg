shader_type spatial;
// The sea: a clear blue that gets deeper towards the distance, slow waves of light and dark, small glints of the
// sun moving over it. Drawn on one big flat plane following the player.
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 shallow : source_color = vec4(0.2, 0.62, 0.85, 0.72);
uniform vec4 deep : source_color = vec4(0.08, 0.32, 0.66, 0.85);
uniform float glint = 1.0;

float wave(vec2 p, float t) {
	return sin(p.x * 0.35 + t) * 0.5 + sin(p.y * 0.27 - t * 0.8) * 0.5 + sin((p.x + p.y) * 0.18 + t * 0.6) * 0.5;
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world.xz;
	float t = TIME;
	float w = wave(p, t) * 0.5 + 0.5;
	float far = clamp(length(VERTEX) / 120.0, 0.0, 1.0);
	vec4 c = mix(shallow, deep, far * 0.7 + w * 0.15);
	// little moving sparkles
	vec2 q = p * 1.3 + vec2(t * 0.4, t * 0.25);
	float s = sin(q.x) * sin(q.y * 1.3) * sin((q.x - q.y) * 0.7 + t);
	float sparkle = smoothstep(0.86, 0.98, s) * glint * (1.0 - far);
	ALBEDO = c.rgb + vec3(sparkle * 0.6);
	EMISSION = vec3(sparkle * 0.9);
	ALPHA = c.a;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(sin(p.x * 0.9 + t * 1.3) * 0.06, 0.0, cos(p.y * 0.8 - t) * 0.06, 0.0)).xyz);
}
