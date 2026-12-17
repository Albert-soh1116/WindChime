// Strip of old cloth: hangs when it is calm, streams out with the wind.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise : repeat_enable;
uniform vec3 col : source_color = vec3(0.5, 0.1, 0.08);
uniform float wind = 0.0;      // -1 left, 1 right
void vertex() {
	float s = -VERTEX.y;                                   // way down the cloth
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 1.7 + o.z;
	float a = wind * 1.15 + 0.10 * sin(TIME * 1.3 + ph) + (0.10 + 0.30 * abs(wind)) * sin(TIME * (3.0 + 5.0 * abs(wind)) + ph - s * 5.0) * smoothstep(0.0, 0.5, s);
	vec3 w = vec3(sin(a) * s, -cos(a) * s, 0.12 * s * sin(TIME * 2.6 + ph * 2.0 - s * 4.0));
	vec3 side = MODEL_MATRIX[0].xyz * VERTEX.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o + w + side * (0.6 + 0.4 * cos(a)), 1.0)).xyz;
}
void fragment() {
	float n = texture(noise, UV * vec2(0.5, 1.3)).r;
	if (UV.y > 0.80 + 0.3 * texture(noise, vec2(UV.x * 1.4, 0.3)).r) discard;      // frayed end
	ALBEDO = col * mix(0.45, 1.15, n) * (UV.x < 0.07 || UV.x > 0.93 ? 1.5 : 1.0);
	ROUGHNESS = 0.9;
	BACKLIGHT = col * 0.5;
}
