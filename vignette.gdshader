// Dark corners, so the eye goes to the middle.
shader_type canvas_item;
uniform float strength = 0.6;
uniform float rush = 0.0;       // 0 to 1: the bead has just been shot
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 0.92);
	float d = smoothstep(0.30, 0.74, length(p));
	vec4 c = vec4(0.01, 0.015, 0.035, d * strength);
	// thin lines of light run past at the edge of the picture
	float a = atan(p.y, p.x) * 34.0;
	float id = floor(a);
	float r1 = fract(sin(id * 91.7) * 4375.5);
	float run = fract(length(p) * 1.3 - TIME * (1.6 + r1) + r1 * 7.0);
	float line = smoothstep(0.5, 0.1, abs(fract(a) - 0.5)) * step(0.55, r1) * smoothstep(0.0, 0.5, run) * smoothstep(1.0, 0.7, run);
	float l = line * rush * smoothstep(0.30, 0.62, length(p)) * 0.5;
	COLOR = mix(c, vec4(1.0, 0.86, 0.62, 1.0), l);
}
