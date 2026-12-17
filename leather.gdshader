// Old saddle leather: small creases, darker in the folds, polished by fingers in the middle.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base : source_color = vec3(0.40, 0.235, 0.135);

vec2 rnd(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5); }
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + rnd(i + g) - f);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return smoothstep(0.0, 0.35, b - a);
}

void fragment() {
	vec2 p = UV * vec2(120.0, 44.0);
	float g = grain(p);
	float gx = grain(p + vec2(0.12, 0.0)) - g;
	float gy = grain(p + vec2(0.0, 0.12)) - g;
	float big = texture(noise, UV * vec2(0.9, 0.4)).r;
	float mid = 1.0 - smoothstep(0.1, 0.5, length((UV - 0.5) * vec2(1.6, 0.9)));
	float rim = smoothstep(0.36, 0.5, abs(UV.y - 0.5));
	ALBEDO = base * mix(0.76, 1.0, g) * mix(0.6, 1.35, big) * (1.0 + 0.35 * mid) * (1.0 - 0.45 * rim);
	ROUGHNESS = mix(0.62, 0.36, mid);
	SPECULAR = 0.45;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(n - vec3(gx, -gy, 0.0) * 0.22);
}
