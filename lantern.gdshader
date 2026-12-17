// Old paper lantern: ribs, a flame behind the paper, darker towards the rim, a few stains.
shader_type spatial;
uniform vec3 paper : source_color = vec3(1.0, 0.72, 0.42);
uniform float power = 1.5;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rib = smoothstep(0.0, 0.22, abs(fract(UV.y * 15.0) - 0.5));
	float stain = texture(noise, UV * vec2(2.0, 1.0)).r;
	float flame = exp(-pow((UV.y - 0.56) * 3.4, 2.0));
	float body = mix(0.20, 1.0, pow(face, 1.4)) * mix(0.45, 1.0, flame) * mix(0.62, 1.0, rib) * mix(0.7, 1.15, stain);
	vec3 c = mix(paper * vec3(0.8, 0.42, 0.22), paper, body);
	ALBEDO = paper * 0.35;
	EMISSION = c * body * power;
	ROUGHNESS = 0.8;
}
