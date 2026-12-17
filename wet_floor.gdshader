// Wet stone: the terrace mirrors lanterns, roof and sky. A second camera below the floor makes the mirror picture.
shader_type spatial;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform float wet = 1.0;
uniform float rain = 0.0;
uniform vec3 tint = vec3(0.50, 0.51, 0.56);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wp.xz * 0.45;
	vec3 n = texture(stone_n, uv).rgb;
	float spots = texture(noise, wp.xz * 0.075).r * 0.65 + texture(noise, wp.xz * 0.21 + 0.3).r * 0.35;
	float puddle = smoothstep(0.44, 0.58, spots);
	float gloss = mix(0.6, 1.0, puddle) * wet;

	// small waves: still water shivers a little, rain shakes it
	vec2 shiver = vec2(texture(noise, wp.xz * 0.9 + TIME * vec2(0.03, 0.05)).r, texture(noise, wp.xz * 0.9 - TIME * vec2(0.05, 0.02)).r) - 0.5;
	vec2 bend = (n.xy - 0.5) * mix(0.085, 0.018, puddle) + shiver * mix(0.012, 0.05, rain);
	vec2 at = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + bend;
	// rough stone smears the picture up and down, like lights on a wet street
	float smear = mix(0.050, 0.010, puddle);
	vec3 m = vec3(0.0);
	float sum = 0.0;
	float grain = texture(noise, wp.xz * 2.3).r - 0.5;
	for (int i = -4; i <= 4; i++) {
		float k = float(i) / 4.0;
		float w = 1.0 - 0.75 * k * k;
		m += texture(mirror, clamp(at + vec2(k * smear * 0.12, k * smear), vec2(0.003), vec2(0.997))).rgb * w;
		sum += w;
	}
	m /= sum;
	// lamps run out into long streaks, like car lights on a night road
	vec3 s = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float k = (float(i) + grain) / 8.0;
		vec3 c = texture(mirror, clamp(at + vec2(0.0, (k - 0.35) * 0.30), vec2(0.003), vec2(0.997))).rgb;
		float hot = smoothstep(0.42, 0.95, max(c.r, max(c.g, c.b))) * (0.25 + max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)));
		s += c * hot * (1.0 - abs(k - 0.4) * 1.3);
	}
	m += s * 0.26;
	float edge = pow(1.0 - clamp(dot(normalize(VIEW), normalize(NORMAL)), 0.0, 1.0), 2.5);
	ALBEDO = texture(stone, uv).rgb * tint * (1.0 - 0.45 * gloss);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(1.0, 0.2, puddle);
	ROUGHNESS = mix(0.5, 0.16, puddle);
	SPECULAR = 0.25;
	EMISSION = m * gloss * mix(0.42, 1.0, edge);
}
