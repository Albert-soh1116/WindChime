// Mist in front of the painting. COLOR.a = fixed mist; a moving bank of fog floats over the water.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
uniform vec4 haze : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float drift = 1.0;
uniform float thick = 0.5;

void fragment() {
	// UV.x = way around, UV.y = height in metres
	vec2 p = vec2(UV.x * 1.5, UV.y * 0.07);
	float n = texture(noise, p + vec2(-TIME * 0.008 * drift, 0.0)).r * 0.6
			+ texture(noise, p * 2.3 + vec2(-TIME * 0.015 * drift, TIME * 0.004)).r * 0.4;
	float bank = exp(-pow((UV.y - 0.6) / 2.6, 2.0));
	float a = bank * smoothstep(0.36, 0.72, n) * thick;
	ALBEDO = haze.rgb * 1.08;
	ALPHA = max(COLOR.a, a);
}
