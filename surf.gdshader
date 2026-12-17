// One material for rocks, ground, stone and props: photo textures + snow or moss on top + rain wetness.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform bool tri = false;
uniform float scale = 0.5;
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform float bump = 1.0;
uniform float top = 0.0;          // 0 = none, 1 = thick snow or moss on everything that looks up
uniform vec3 top_col = vec3(0.8);
uniform float wet = 0.0;
uniform float metal = 0.0;
uniform float cut = 0.0;          // leaves: see-through parts of the picture
uniform vec3 glow = vec3(0.0);
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) n = -n;
	vec4 d; vec3 arm; vec3 nn = n;
	if (tri) {
		vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z;
		vec2 a = wp.zy * scale; vec2 b = wp.xz * scale; vec2 c = wp.xy * scale;
		d = texture(tex_d, a) * w.x + texture(tex_d, b) * w.y + texture(tex_d, c) * w.z;
		arm = texture(tex_r, a).rgb * w.x + texture(tex_r, b).rgb * w.y + texture(tex_r, c).rgb * w.z;
		vec3 ta = texture(tex_n, a).rgb * 2.0 - 1.0; vec3 tb = texture(tex_n, b).rgb * 2.0 - 1.0; vec3 tc = texture(tex_n, c).rgb * 2.0 - 1.0;
		nn = normalize(n + bump * (vec3(0.0, ta.y, ta.x) * w.x + vec3(tb.x, 0.0, -tb.y) * w.y + vec3(tc.x, tc.y, 0.0) * w.z));
	} else {
		d = texture(tex_d, UV);
		arm = texture(tex_r, UV).rgb;
		vec3 t = texture(tex_n, UV).rgb * 2.0 - 1.0;
		vec3 tv = normalize((INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
		vec3 bv = normalize((INV_VIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
		nn = normalize(n + bump * (tv * t.x + bv * t.y));
	}
	if (cut > 0.0) { ALPHA = d.a; ALPHA_SCISSOR_THRESHOLD = cut; BACKLIGHT = vec3(0.12); }
	vec3 col = mix(vec3(dot(d.rgb, vec3(0.3, 0.6, 0.1))), d.rgb, sat) * tint;
	float rough = arm.g;
	float spots = texture(noise, wp.xz * 0.35).r * 0.6 + texture(noise, wp.zy * 0.8 + 0.2).r * 0.4;
	float t = top > 0.0 ? smoothstep(1.02 - top, 1.22 - top * 0.9, nn.y * 0.75 + (spots - 0.5) * 1.1 + 0.28) : 0.0;
	float puddle = smoothstep(0.42, 0.6, spots) * wet;
	col *= 1.0 - 0.42 * wet;
	rough = mix(rough, 0.12 + 0.35 * rough, wet * 0.75 + puddle * 0.25);
	col = mix(col, top_col * (0.82 + 0.36 * spots), t);
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.9, t);
	METALLIC = arm.b * metal * (1.0 - t);
	SPECULAR = 0.45;
	AO = mix(1.0, arm.r, 0.9);
	EMISSION = glow * d.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(nn, n, t * 0.6), 0.0)).xyz);
}
