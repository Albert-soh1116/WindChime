shader_type spatial;
// Short plush fur made of shells: the same mesh drawn several times, each a little further out,
// with fewer hairs left in each layer. layer = 0 is the skin, 1 the hair tips.
render_mode cull_back, depth_draw_opaque;

uniform vec4 root_col : source_color = vec4(0.62, 0.48, 0.28, 1.0);
uniform vec4 tip_col : source_color = vec4(1.0, 0.9, 0.66, 1.0);
uniform float layer = 0.0;
uniform float fur_len = 0.009;
uniform float density = 190.0;
uniform float rim = 0.3;

varying vec3 op;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	op = VERTEX;
	// the hairs droop a little at the tips
	VERTEX += NORMAL * fur_len * layer - vec3(0.0, 1.0, 0.0) * fur_len * 0.35 * layer * layer;
}

void fragment() {
	float strand = hash(floor(op * density));
	float clump = vnoise(op * density * 0.06);
	if (layer > 0.0 && strand * 0.75 + clump * 0.25 < layer * 0.9) {
		discard;
	}
	// velvet: soft and a bit brighter where the surface turns away (light caught in the hair tips)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = mix(root_col.rgb, tip_col.rgb, clamp(0.55 + layer * 0.45 + (clump - 0.5) * 0.12, 0.0, 1.0));
	ALBEDO = c * mix(0.9, 1.0, layer) + tip_col.rgb * fres * 0.07;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	RIM = rim;
	RIM_TINT = 0.7;
	BACKLIGHT = tip_col.rgb * 0.12;
}
