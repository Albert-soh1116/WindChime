// A photo of a building pressed into real depth. rg of "relief": height (0 = wall, 1 = nearest), see-through mask.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap;
uniform vec2 size = vec2(10.0, 6.0);
uniform float deep = 1.5;
uniform float base = 0.55;       // light that is already in the photo
uniform float warm = 1.2;        // extra shine of candle windows and lanterns
uniform float lit = 0.8;         // how much the lamps of the game light it
uniform vec3 tint = vec3(1.0);
uniform float wet = 0.5;
uniform float bump = 1.2;
uniform float edge = 0.0;        // fade to dark at the left and right end

void vertex() {
	VERTEX.z += textureLod(relief, UV, 0.0).r * deep;
}

void fragment() {
	vec2 r = texture(relief, UV).rg;
	ALPHA = r.g;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(pic, 0));
	vec3 c = texture(pic, UV).rgb;
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	vec2 e = 1.5 / vec2(textureSize(pic, 0));
	vec3 g = vec3(0.3, 0.6, 0.1);
	float gx = dot(texture(pic, UV + vec2(e.x, 0.0)).rgb - texture(pic, UV - vec2(e.x, 0.0)).rgb, g);
	float gy = dot(texture(pic, UV + vec2(0.0, e.y)).rgb - texture(pic, UV - vec2(0.0, e.y)).rgb, g);
	vec2 h = 6.0 / vec2(textureSize(relief, 0));
	float dx = (texture(relief, UV + vec2(h.x, 0.0)).r - texture(relief, UV - vec2(h.x, 0.0)).r) * deep / (2.0 * h.x * size.x);
	float dy = (texture(relief, UV + vec2(0.0, h.y)).r - texture(relief, UV - vec2(0.0, h.y)).r) * deep / (2.0 * h.y * size.y);
	float fire = smoothstep(0.22, 0.62, c.r) * smoothstep(0.06, 0.30, c.r - c.b);      // only candle-coloured bright parts
	vec3 n = normalize(vec3(-clamp(dx, -2.0, 2.0) - gx * bump * (1.0 - fire), clamp(dy, -2.0, 2.0) + gy * bump * (1.0 - fire), 1.0));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	c *= tint * mix(1.0, smoothstep(0.0, 0.10, min(UV.x, 1.0 - UV.x)), edge);
	ALBEDO = min(c * 1.5 * lit, vec3(0.8)) * (1.0 - fire);
	EMISSION = c * base + c * fire * warm;
	ROUGHNESS = mix(0.85, 0.35, wet * smoothstep(0.05, 0.3, lum) * (1.0 - fire));
	SPECULAR = 0.25;
}
