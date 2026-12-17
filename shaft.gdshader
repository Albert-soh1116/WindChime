// A soft beam of light from a to b. It always turns its flat side to the camera.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 a;
uniform vec3 b;
uniform float wide = 1.5;
uniform vec3 light : source_color = vec3(1.0);
uniform float power = 0.2;
uniform float seed = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying float near;

void vertex() {
	vec3 c = mix(a, b, UV.y);
	vec3 to_cam = CAMERA_POSITION_WORLD - c;
	vec3 side = normalize(cross(b - a, to_cam));
	VERTEX = c + side * (UV.x - 0.5) * wide * mix(0.7, 1.35, UV.y);
	near = length(to_cam);
}

void fragment() {
	float across = pow(sin(clamp(UV.x, 0.0, 1.0) * PI), 1.6);
	float lines = mix(0.35, 1.0, smoothstep(0.35, 0.65, texture(noise, vec2(UV.x * 0.55 + seed, 0.1 + TIME * 0.004)).r));
	float dust = mix(0.65, 1.2, texture(noise, vec2(UV.x * 0.3 + seed - TIME * 0.006, UV.y * 0.9 - TIME * 0.012)).r);
	float ends = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
	ALBEDO = light * power * across * lines * dust * ends * smoothstep(1.0, 5.0, near);
}
