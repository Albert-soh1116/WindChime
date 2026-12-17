// Old cast bronze: engraved bands, rubbed bright on the high parts, dark and green in the hollows.
// UV.x goes round, UV.y goes down; below 1.0 is the outside, above 1.0 the plain inside.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float deep = 1.0;
uniform float green = 1.0;
uniform float glow = 0.0;         // 1 while playing, so it is easy to see
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 n = normalize(ln);
	float inside = step(1.0, UV.y);
	vec3 m = texture(relief, UV).rgb;
	m = mix(m, vec3(0.5, 0.5, 0.62), inside);
	float ang = UV.x * 6.28318;
	vec3 T = normalize(vec3(-sin(ang), 0.0, cos(ang)));
	vec3 D = normalize(cross(n, T));          // down the outside
	D *= D.y > 0.0 ? -1.0 : 1.0;
	float w1 = texture(noise, vec2(UV.x * 2.0, UV.y * 0.7) + 0.13).r;
	float w2 = texture(noise, vec2(UV.x * 7.0, UV.y * 2.6)).r;
	float w3 = texture(noise, vec2(UV.x * 23.0, UV.y * 8.0)).r;
	vec3 nn = normalize(n + (T * (m.x * 2.0 - 1.0) + D * (m.y * 2.0 - 1.0)) * deep + (T * (w3 - 0.5) + D * (w2 - 0.5)) * 0.10);
	float hollow = smoothstep(0.48, 0.66, m.z);
	float high = 1.0 - smoothstep(0.34, 0.5, m.z);

	// verdigris sits in the hollows and runs down in streaks
	float run = texture(noise, vec2(UV.x * 9.0, UV.y * 0.35)).r;
	float patch_ = smoothstep(0.50, 0.68, w1 * 0.55 + w2 * 0.30 + run * 0.15);           // only here and there
	float patina = clamp(patch_ * (0.35 + 0.65 * hollow) + hollow * smoothstep(0.45, 0.65, w2) * 0.30, 0.0, 1.0) * (1.0 - high * 0.85) * green;
	// brown skin of age over the metal, rubbed off where hands and wind touch it
	float rubbed = clamp(high * 0.9 + (w2 - 0.45) * 0.5 + (1.0 - hollow) * 0.18, 0.0, 1.0);
	vec3 metal = mix(vec3(0.30, 0.150, 0.062), vec3(0.83, 0.545, 0.27), rubbed);
	metal *= mix(0.68, 1.1, w1) * (1.0 - 0.45 * hollow * (1.0 - high));
	vec3 crust = mix(vec3(0.10, 0.12, 0.085), vec3(0.20, 0.33, 0.26), w3);
	float k = patina * 0.75;
	ALBEDO = mix(metal, crust, k) * mix(1.0, 0.45, inside);
	METALLIC = mix(0.88, 0.1, k);
	ROUGHNESS = clamp(mix(0.34, 0.82, k) + (w3 - 0.5) * 0.22 - high * 0.08, 0.15, 1.0);
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nn, 0.0)).xyz);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = vec3(1.0, 0.62, 0.22) * (metal.r * (0.04 + 0.30 * glow) + rim * (0.05 + 0.35 * glow)) * (1.0 - k * 0.6) * (1.0 - inside * 0.8);
}
