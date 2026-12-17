// Moving background: clouds drift, water ripples, waterfalls run, lamps flicker, lightning flashes.
// The mask picture says what may move: r = sky, g = water, b = lamps, a = 1 - waterfall.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D pic : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 shown = vec2(0.0, 1.0);
uniform bool has_mask = false;
uniform float cloud_speed = 1.0;
uniform float wave = 1.0;
uniform float fire = 0.0;      // 0 = calm lamps, 1 = restless flames
uniform float flash = 0.0;
uniform float calm = 0.0;      // 1 = softer, darker, less colour, so the wind chime stands out
uniform vec3 dim = vec3(1.0);   // evening colour of the painting; lamps keep their light

vec4 parts(vec2 uv) {
	return has_mask ? texture(mask, uv) : vec4(0.0, smoothstep(0.8, 0.87, uv.y), 0.0, 1.0);
}

void fragment() {
	vec2 uv = vec2(UV.x, mix(shown.x, shown.y, UV.y));
	float t = TIME;
	float way = COLOR.g > 0.5 ? -1.0 : 1.0;          // mirrored copies drift the same way on screen
	vec4 m = parts(uv);
	float water = max(m.g, COLOR.r);
	float near = COLOR.r > 0.5 ? 1.0 : clamp((uv.y - 0.74) * 4.0, 0.0, 1.0);

	// water: two layers of small waves bend the picture
	float n1 = texture(noise, UV * vec2(5.0, 22.0) + t * vec2(0.020, 0.035)).r - 0.5;
	float n2 = texture(noise, UV * vec2(8.0, 31.0) - t * vec2(0.026, 0.021)).r - 0.5;
	vec2 bend = vec2(n1 + n2, (n1 - n2) * 0.5) * vec2(0.020, 0.009) * water * wave * (0.25 + near);
	vec2 at = clamp(uv + bend, vec2(0.002), vec2(0.998));
	float soft = calm * 2.2;
	vec3 col = texture(pic, at, soft).rgb;

	// clouds: two copies slide and cross-fade, so the drift never ends
	if (m.r > 0.01) {
		float p1 = fract(t * 0.045 * cloud_speed);
		float p2 = fract(p1 + 0.5);
		float reach = 0.05;
		vec2 u1 = vec2(clamp(uv.x - way * reach * (p1 - 0.5), 0.002, 0.998), uv.y);
		vec2 u2 = vec2(clamp(uv.x - way * reach * (p2 - 0.5), 0.002, 0.998), uv.y);
		vec3 c1 = mix(col, texture(pic, u1, soft).rgb, parts(u1).r);
		vec3 c2 = mix(col, texture(pic, u2, soft).rgb, parts(u2).r);
		col = mix(col, mix(c1, c2, abs(p1 * 2.0 - 1.0)), m.r);
	}

	// waterfalls: bright streaks run down
	float fall = 1.0 - m.a;
	float streak = texture(noise, vec2(uv.x * 22.0, uv.y * 3.5 - t * 0.55)).r;
	col += fall * (streak - 0.42) * 0.55;

	col *= mix(dim * mix(0.82, 1.08, smoothstep(0.02, 0.5, dot(col, vec3(0.3, 0.6, 0.1)))), vec3(1.0), m.b * 0.8);

	// lamps and fires
	float fl = texture(noise, uv * vec2(7.0, 5.0) + vec2(t * mix(0.05, 0.6, fire), t * mix(0.03, 0.4, fire))).r;
	col *= 1.0 + m.b * (fl - 0.42) * 2.6;

	// glitter on the water
	float g = texture(noise, UV * vec2(14.0, 60.0) + t * vec2(0.03, 0.02)).r * texture(noise, UV * vec2(19.0, 47.0) - t * vec2(0.02, 0.03)).r;
	float lum = dot(col, vec3(0.3, 0.6, 0.1));
	col += water * smoothstep(0.30, 0.48, g) * (0.05 + lum) * 0.5;

	col += flash * (m.r * 0.75 + 0.10 + water * 0.12) * vec3(0.62, 0.74, 1.0);
	col = mix(col, mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 0.68) * 0.70, calm);
	ALBEDO = col;
}
