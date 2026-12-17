// Real wood: photo grain along the length, year rings on the cut ends, worn edges.
// Every piece tells its size through CUSTOM0: xyz = half size, w = kind (0 box, 1 round stick, 2 bent branch) + a random part.
shader_type spatial;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nr : filter_linear_mipmap_anisotropic, repeat_enable;   // normal xy, roughness
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float tile = 0.6;        // metres for one photo
uniform float bump = 1.0;
uniform float gloss = 0.0;       // 0 = dry, 1 = varnished
uniform float plank = 0.0;       // > 0: cut the face into boards this wide
uniform float worn = 1.0;
uniform float sat = 1.0;
varying flat vec4 shape;
varying vec3 lp;
varying vec3 ln;
varying vec2 branch;

void vertex() {
	shape = CUSTOM0;
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc;
	ln = NORMAL;
	branch = UV;
}

float hash(float x) { return fract(sin(x * 127.1 + 3.7) * 43758.5453); }

vec3 turn(vec3 v, int axis) { return axis == 0 ? v.yxz : (axis == 2 ? v.xzy : v); }

void fragment() {
	int kind = int(floor(shape.w + 0.001));
	float seed = fract(shape.w) * 97.0;
	int axis = 1;
	if (kind == 0) {
		axis = shape.x > shape.y && shape.x >= shape.z ? 0 : (shape.z > shape.y ? 2 : 1);
	}
	vec3 q = turn(lp, axis);
	vec3 n = normalize(turn(ln, axis));
	vec3 hs = turn(shape.xyz, axis);
	vec3 T;
	vec3 B = vec3(0.0, 1.0, 0.0);
	vec2 uv;
	vec2 gx;
	vec2 gy;
	float edge = 1.0;
	vec3 lean = vec3(0.0);
	bool cut = kind < 2 && abs(n.y) > 0.75;
	float across = 0.0;
	if (kind == 0) {
		bool front = abs(n.z) > abs(n.x);
		across = front ? q.x : q.z;
		float ha = front ? hs.x : hs.z;
		T = front ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
		// rounded, worn edges
		float wob = texture(noise, vec2(q.y * 0.9, across * 0.9) + seed).r - 0.45;
		vec3 room = hs - abs(q);
		vec3 an = abs(n);
		float bev = min(0.028, 0.3 * min(hs.x, hs.z));
		vec3 near = (1.0 - smoothstep(vec3(0.0), vec3(bev), room + wob * bev * 1.2)) * step(an, vec3(0.5));
		lean = near * sign(q) * 0.9;
		edge = 1.0 - max(near.x, max(near.y, near.z));
		uv = vec2(across / tile + hash(seed) + (front ? 0.0 : 0.37), -q.y / tile + hash(seed + 5.0));
		gx = dFdx(uv); gy = dFdy(uv);
	} else if (kind == 1) {
		float turns = max(1.0, round(6.2832 * hs.x / tile));
		float u = atan(q.x, q.z) / 6.2832;
		float u2 = fract(u + 1.0);
		uv = vec2(u * turns + hash(seed), -q.y / tile + hash(seed + 5.0));
		gx = vec2(abs(dFdx(u)) < abs(dFdx(u2)) ? dFdx(u) : dFdx(u2), dFdx(-q.y) / tile / turns) * turns;
		gy = vec2(abs(dFdy(u)) < abs(dFdy(u2)) ? dFdy(u) : dFdy(u2), dFdy(-q.y) / tile / turns) * turns;
		T = normalize(vec3(n.z, 0.0, -n.x) + vec3(0.0001, 0.0, 0.0));
	} else {
		uv = vec2(branch.x + hash(seed), -branch.y / tile + hash(seed + 5.0));
		gx = dFdx(uv); gy = dFdy(uv);
		T = normalize(cross(B, n));
		B = cross(n, T);
	}
	float shade = 1.0;
	if (plank > 0.0 && !cut) {
		float id = floor(across / plank + 0.5);
		float off = abs(across / plank - id) * plank;         // distance from the middle of the board
		float gap = smoothstep(plank * 0.5 - 0.016, plank * 0.5 - 0.004, off);
		uv += vec2(hash(id + seed), hash(id * 3.0 + seed));
		shade = mix(0.72, 1.15, hash(id * 7.0 + seed)) * (1.0 - 0.9 * gap);
		lean += T * sign(across / plank - id) * gap * 0.8;
	}

	vec3 col;
	vec3 nn;
	float rough;
	if (cut) {
		// the cut end: year rings round an off-centre heart, with cracks from the middle
		vec3 mid = textureLod(pic, uv, 9.0).rgb;
		vec2 c = q.xz - (vec2(hash(seed + 1.0), hash(seed + 2.0)) - 0.5) * min(hs.x, hs.z) * 0.7;
		float wav = texture(noise, c * 1.1 + seed).r - 0.5;
		float small = texture(noise, c * 5.0 + seed * 1.7).r - 0.5;
		float far = min(hs.x, hs.z);
		float r = length(c) * (1.0 + wav * 0.30) + wav * 0.02 + small * 0.006;
		float gap = clamp(far * 0.17, 0.008, 0.03);
		float ph = r / gap + texture(noise, vec2(r * 3.0, seed)).r * 2.0;
		// pale early wood runs slowly into a dark line, then jumps back
		float ring = pow(fract(ph), 2.0) * (1.0 - smoothstep(0.86, 1.0, fract(ph)));
		ring = mix(ring, 0.25, smoothstep(0.3, 0.9, fwidth(r / gap)));
		// a few splits: widest near the heart, thin and crooked towards the bark
		float a = atan(c.y, c.x) + wav * 1.1 + small * 0.25;
		float k = a * 0.95493 + seed;
		float reach = far * mix(0.7, 1.7, hash(floor(k) * 5.0 + seed));
		float wide = 0.0055 * (1.0 - smoothstep(0.0, reach, r)) + 0.0002;
		float ray = abs(fract(k) - 0.5) * r * 1.047;
		float split = (1.0 - smoothstep(wide * 0.4, wide + 0.0012, ray)) * step(0.55, hash(floor(k) + seed)) * (1.0 - smoothstep(reach * 0.85, reach, r));
		// fine rays and saw marks, dark heart, weathered grey rim
		float rays = texture(noise, vec2(a * 2.6, r * 0.7)).r;
		float saw = texture(noise, vec2(q.x * 0.6 + seed, q.z * 14.0)).r;
		vec3 red = mid * vec3(0.92, 0.74, 0.62);
		col = mix(mid * 1.05, red, 1.0 - smoothstep(far * 0.15, far * 1.0, r));
		col *= mix(1.22, 0.42, ring) * mix(0.8, 1.2, rays) * mix(0.84, 1.14, saw);
		col *= mix(0.8, 1.12, smoothstep(0.3, 0.7, texture(noise, c * 1.7 + 0.4).r));
		col *= 1.0 - 0.8 * split;
		nn = n;
		rough = 0.85;
	} else {
		col = textureGrad(pic, uv, gx, gy).rgb;
		vec3 m = textureGrad(nr, uv, gx, gy).rgb;
		vec2 b = (m.xy * 2.0 - 1.0) * bump;
		nn = normalize(n + T * b.x + B * b.y);
		rough = m.z;
		// old dirt gathers in the hollows, long stains run with the grain
		float stain = texture(noise, vec2(uv.x * 0.35, uv.y * 0.12)).r;
		col *= mix(0.72, 1.18, smoothstep(0.3, 0.7, stain));
	}
	col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, sat) * tint * shade;
	// edges are rubbed paler
	float rub = (1.0 - edge) * worn;
	col = mix(col, col * 1.5 + vec3(0.02, 0.014, 0.008), rub * 0.55);
	nn = normalize(nn + lean);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, rough * 0.45, gloss), 0.08, 1.0);
	SPECULAR = mix(0.25, 0.5, gloss);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(turn(nn, axis) / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz)), 0.0)).xyz);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
