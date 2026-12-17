// Silk lantern lit from inside: bright middle, deep colour at the rim, dark ribs.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 light : source_color = vec3(1.0, 0.3, 0.1);
uniform float phase = 0.0;
varying vec3 q;
void vertex() { q = VERTEX; }
void fragment() {
	float face = clamp(dot(normalize(VIEW), normalize(NORMAL)), 0.0, 1.0);
	float ribs = mix(0.62, 1.0, smoothstep(0.0, 0.35, abs(sin(atan(q.z, q.x) * 6.0))));
	float flame = 0.94 + 0.06 * sin(TIME * 5.0 + phase) * sin(TIME * 2.3 + phase * 2.0);
	float low = clamp(0.62 - q.y * 2.2, 0.0, 1.0);
	vec3 c = light * mix(0.22, 0.95, pow(face, 1.3)) * ribs;
	c += mix(light, vec3(1.0, 0.86, 0.6), 0.6) * pow(face, 5.0) * low * 0.65;
	ALBEDO = c * flame;
}
