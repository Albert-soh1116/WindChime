// Small flame that always faces the camera and licks upward.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D noise : repeat_enable;
uniform float power = 1.6;
varying float seed;
void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 5.3);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - o));
	float s = length(MODEL_MATRIX[1].xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o + side * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0), 1.0)).xyz;
}
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float n = texture(noise, vec2(u.x * 0.15 + seed, u.y * 0.25 - TIME * 0.7 + seed * 7.0)).r - 0.5;
	u.x += n * 0.9 * u.y;
	float w = 0.62 * pow(1.0 - u.y, 0.7) * smoothstep(0.0, 0.16, u.y);
	float f = 1.0 - smoothstep(0.0, max(w, 0.001), abs(u.x));
	vec3 c = mix(vec3(1.0, 0.30, 0.05), vec3(1.0, 0.85, 0.5), f);
	ALBEDO = c * f * power * (0.85 + n);
}
