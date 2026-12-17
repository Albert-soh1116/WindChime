// Twisted silk cord. The stick mesh is stretched along y, so the twist uses real length.
shader_type spatial;
uniform vec3 silk : source_color = vec3(0.46, 0.10, 0.07);
uniform float twist = 230.0;
varying vec2 p;
void vertex() { p = vec2(atan(VERTEX.x, VERTEX.z), VERTEX.y * length(MODEL_MATRIX[1].xyz)); }
void fragment() {
	float s = abs(sin(p.x * 1.0 + p.y * twist * 0.5));
	float fine = 0.85 + 0.15 * sin(p.x * 14.0 + p.y * twist * 4.0);
	ALBEDO = silk * mix(0.28, 1.25, s) * fine;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
	EMISSION = silk * 0.05 * s;
}
