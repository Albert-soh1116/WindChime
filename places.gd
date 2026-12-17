extends RefCounted
## Builds the five places. Every act stands somewhere else:
## 0 mountain gate, 1 stone cave, 2 cliff path, 3 snow temple, 4 old street.
## Models and photo textures: Poly Haven (polyhaven.com), licence CC0.

const PATH := "res://models/%s/%s.gltf"
const ROCK := {"sat": 0.25, "tint": Color(0.62, 0.66, 0.68)}
var v: Node3D                 # view3d.gd
var root: Node3D
var mats := {}
var flickers: Array = []      # [light, energy, phase, strength]
var ribbons: CPUParticles3D   # streaks of wind
var snow: CPUParticles3D
var last_dir := 0.0
var blow := 0.0

func _init(view: Node3D) -> void:
	v = view

# ------------------------------------------------------------------ materials and models

func surf(tex: String, scale: float, o := {}) -> ShaderMaterial:
	var key := tex + str(scale) + str(o)
	if not mats.has(key):
		var m := _base(o)
		m.set_shader_parameter("tri", true)
		m.set_shader_parameter("scale", scale)
		m.set_shader_parameter("tex_d", load("res://surf/%s_d.jpg" % tex))
		m.set_shader_parameter("tex_n", load("res://surf/%s_n.jpg" % tex))
		m.set_shader_parameter("tex_r", load("res://surf/%s_r.jpg" % tex))
		mats[key] = m
	return mats[key]

func _base(o: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://surf.gdshader")
	m.set_shader_parameter("noise", v.noise_tex)
	for k in o:
		var x: Variant = o[k]
		m.set_shader_parameter(k, Vector3(x.r, x.g, x.b) if x is Color else x)
	return m

func _mix(a: Dictionary, b: Dictionary) -> Dictionary:
	var c := a.duplicate()
	c.merge(b, true)
	return c

## Puts a model into the place. o = look (tint, sat, top, top_col, wet ...), only = use one part of a set.
func prop(name: String, p: Vector3, turn := 0.0, size := 1.0, o := {}, only := "", shadow := true) -> Node3D:
	var n: Node3D = (load(PATH % [name, name]) as PackedScene).instantiate()
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		if only != "" and not String(mi.name).contains(only):
			mi.visible = false
			continue
		if only != "":
			mi.position = Vector3.ZERO
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var key := name + str(i) + src.resource_name + str(o)
			if not mats.has(key):
				var m := _base(o)
				m.set_shader_parameter("tex_d", src.albedo_texture)
				m.set_shader_parameter("tex_n", src.normal_texture)
				if src.roughness_texture != null:
					m.set_shader_parameter("tex_r", src.roughness_texture)
				m.set_shader_parameter("metal", 1.0 if src.metallic > 0.0 else 0.0)
				if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					m.set_shader_parameter("cut", 0.35)
				mats[key] = m
			mi.set_surface_override_material(i, mats[key])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	n.position = p
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	return n

func lamp(p: Vector3, col: Color, e: float, reach: float, flick := 0.15) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = e
	l.omni_range = reach
	l.omni_attenuation = 1.3
	root.add_child(l)
	flickers.append([l, e, p.x * 2.3 + p.z, flick])
	return l

func spot(p: Vector3, to: Vector3, col: Color, e: float, angle: float, reach: float, haze := 1.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	root.add_child(l)
	l.look_at_from_position(p, to, Vector3.UP)
	l.light_color = col
	l.light_energy = e
	l.spot_angle = angle
	l.spot_range = reach
	l.spot_attenuation = 0.6
	l.light_volumetric_fog_energy = haze
	l.shadow_enabled = true
	return l

func flame(p: Vector3, size: float, power := 1.6) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 1.0)
	q.center_offset = Vector3(0, 0.45, 0)
	var key := "flame%.1f" % power
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://flame.gdshader")
		m.set_shader_parameter("noise", v.noise_tex)
		m.set_shader_parameter("power", power)
		mats[key] = m
	var f: MeshInstance3D = v._mesh(root, q, mats[key], p)
	f.scale = Vector3.ONE * size
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Candles of different height around a point, with one shared light.
func candles(p: Vector3, count: int, wide: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(p.x * 91.0 + p.z * 37.0)
	for i in count:
		var h := r.randf_range(0.08, 0.34)
		var at := p + Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * wide
		var w := r.randf_range(0.028, 0.05)
		v._cyl(root, w, w * 1.15, h, v.M["wax"], at + Vector3(0, h * 0.5, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame(at + Vector3(0, h + 0.005, 0), r.randf_range(0.11, 0.16))
	lamp(p + Vector3(0, 0.6, 0), Color("ff9a45"), 1.6, 4.2, 0.2)
	v.mood._halo(root, p + Vector3(0, 0.25, 0), Vector2(1.8, 1.8), Color("ff8a30"), 0.28, true)

func embers(p: Vector3, count: int, wide: float) -> void:
	var e := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.012
	m.height = 0.024
	m.radial_segments = 5
	m.rings = 2
	e.mesh = m
	e.material_override = v._glow(Color("ff7a28"), 4.0)
	e.amount = count
	e.lifetime = 4.0
	e.preprocess = 4.0
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = wide
	e.direction = Vector3.UP
	e.spread = 25.0
	e.initial_velocity_min = 0.4
	e.initial_velocity_max = 1.2
	e.gravity = Vector3(0.12, 0.15, 0)
	e.scale_amount_min = 0.4
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.position = p
	root.add_child(e)

## Bowl of fire on an iron stand.
func brazier(p: Vector3, size := 1.0) -> void:
	for a in 3:
		var d := Vector3(cos(a * TAU / 3), 0, sin(a * TAU / 3))
		v._rod(root, p + d * 0.34 * size, p + d * 0.2 * size + Vector3(0, 0.85 * size, 0), 0.03 * size, v.M["iron"])
	v._mesh(root, v._lathe([Vector2(0.0, 0.0), Vector2(0.2, 0.03), Vector2(0.34, 0.14), Vector2(0.4, 0.28), Vector2(0.43, 0.3), Vector2(0.36, 0.26), Vector2(0.0, 0.2)]), v.M["iron"], p + Vector3(0, 0.78 * size, 0)).scale = Vector3.ONE * size
	for i in 4:
		flame(p + Vector3(cos(i * 1.7) * 0.14, 0.98, sin(i * 1.7) * 0.14) * size, (0.75 - i * 0.1) * size, 1.3)
	lamp(p + Vector3(0, 1.6 * size, 0), Color("ff8a3a"), 3.2, 6.5, 0.3)
	v.mood._halo(root, p + Vector3(0, 1.25 * size, 0), Vector2(3.0, 3.0) * size, Color("ff7a28"), 0.35, true)
	embers(p + Vector3(0, 1.1 * size, 0), 16, 0.16)

func ground(tex: String, scale: float, r: Rect2, bumps: float, o := {}) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(r.size.x / 0.35)
	var nz := int(r.size.y / 0.35)
	var fn := FastNoiseLite.new()
	fn.frequency = 0.22
	for i in nx + 1:
		for j in nz + 1:
			var x := r.position.x + r.size.x * i / nx
			var z := r.position.y + r.size.y * j / nz
			var away := smoothstep(0.9, 2.6, absf(z)) if x < 13.0 else 1.0       # flat where the bead lands
			st.add_vertex(Vector3(x, (fn.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.28) * bumps * away, z))
	for i in nx:
		for j in nz:
			var q := i * (nz + 1) + j
			for k in [q, q + nz + 1, q + 1, q + 1, q + nz + 1, q + nz + 2]:
				st.add_index(k)
	st.generate_normals()
	return v._mesh(root, st.commit(), surf(tex, scale, o))

## A low wall of stone with square posts.
func parapet(a: Vector3, b: Vector3, n: int, m: Material) -> void:
	var keep: Material = v.M["stone_lit"]
	v.M["stone_lit"] = m
	v._railing(a, b, n, root)
	v.M["stone_lit"] = keep

## Cloth strips on a rope: they blow with the wind of the game.
func banner_rope(a: Vector3, b: Vector3, n: int, sag: float, cols: Array, size := 0.5) -> void:
	var last := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, sin(PI * t) * sag, 0)
		v._rod(root, last, p, 0.014, v.M["rope"])
		last = p
		if i < n:
			strip(p, size * (0.8 + 0.4 * fposmod(i * 0.618, 1.0)), size * 0.42, cols[i % cols.size()])

func strip(p: Vector3, long: float, wide: float, col: Color) -> void:
	var key := "cloth" + str(col)
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://cloth.gdshader")
		m.set_shader_parameter("noise", v.noise_tex)
		m.set_shader_parameter("col", col)
		mats[key] = m
	var q := PlaneMesh.new()
	q.orientation = PlaneMesh.FACE_Z
	q.size = Vector2(wide, long)
	q.center_offset = Vector3(0, -long * 0.5, 0)
	q.subdivide_depth = 12
	q.subdivide_width = 2
	var n: MeshInstance3D = v._mesh(root, q, mats[key], p)
	n.custom_aabb = AABB(Vector3(-long, -long, -long), Vector3.ONE * long * 2.0)
	n.rotation.y = 0.5 * sin(p.x * 3.0)

# ------------------------------------------------------------------ the five places

func build(idx: int, parent: Node3D) -> void:
	root = parent
	flickers.clear()
	snow = null
	last_dir = 99.0
	match idx:
		0: _gate()
		1: _cave()
		2: _cliff()
		3: _snow()
		4: _street()
	_wind_streaks()

func _gate() -> void:
	var moss_col := Color(0.085, 0.10, 0.045)
	var moss := _mix(ROCK, {"top": 0.62, "top_col": moss_col, "wet": 0.35})
	ground("mossy_cobblestone", 0.42, Rect2(-9, -9, 24, 20), 0.35, {"tint": Color(0.62, 0.66, 0.66), "sat": 0.7, "wet": 0.75})
	var slab := surf("castle_wall_slates", 0.4, {"sat": 0.35, "tint": Color(0.6, 0.62, 0.62), "top": 0.4, "top_col": moss_col, "wet": 0.3})
	parapet(Vector3(-6, 0, -3.6), Vector3(12.6, 0, -3.6), 8, slab)
	# the closed gate at the end of the path: a photo with real depth
	var tall := 8.3
	facade("gate", Vector3(13.25, -0.05, -facade_width("gate", tall) * 0.5), tall, 1.1, -PI / 2, {"base": 0.62, "warm": 0.0, "lit": 0.42, "wet": 0.15, "bump": 0.8})
	# an old beam comes out of the gate and carries the wind chime
	for z in [-0.3, 0.3]:
		v._box(root, Vector3(3.3, 0.2, 0.15), v.M["plank"], Vector3(11.5, 6.44, z))
	for x in [10.1, 10.75, 12.0]:
		v._box(root, Vector3(0.14, 0.16, 0.95), v.M["plank"], Vector3(x, 6.36, 0))
		v._box(root, Vector3(0.16, 0.05, 0.99), v.M["iron"], Vector3(x, 6.46, 0))
	for z in [-0.3, 0.3]:
		v._rod(root, Vector3(10.3, 6.5, z), Vector3(12.5, 7.5, z), 0.022, v.M["iron"])
	for s in [-1.0, 1.0]:
		v._box(root, Vector3(0.95, 0.95, 0.95), slab, Vector3(10.9, 0.47, s * 2.9))
		v._box(root, Vector3(1.1, 0.14, 1.1), slab, Vector3(10.9, 1.0, s * 2.9))
		prop("lion_head", Vector3(10.9, 1.07, s * 2.9), -PI / 2 - s * 0.25, 2.5, {"tint": Color(1.5, 1.3, 0.95), "top": 0.25, "top_col": Color(0.10, 0.16, 0.09)})
	brazier(Vector3(8.2, 0, -2.3), 1.0)
	brazier(Vector3(8.2, 0, 2.6), 1.0)
	for d in [[-5.2, -5.2, 1.6, 2], [1.6, -6.4, 2.4, 1], [7.4, -6.2, 2.0, 4], [14.5, -7.2, 3.0, 1], [-6.5, 6.0, 1.8, 3], [13.8, 7.4, 2.4, 2]]:
		prop("namaqualand_boulder_0%d" % (3 + int(d[3]) % 2), Vector3(d[0], -0.7, d[1]), d[3], d[2], moss)
	for d in [[-3.2, -5.0, 5.2, "_a"], [4.4, -5.6, 6.4, "_b"], [9.6, -5.2, 5.6, "_a"], [10.6, 5.4, 5.5, "_c"], [-6.6, 3.4, 5.0, "_b"], [2.8, -8.2, 7.5, "_a"]]:
		prop("pine_sapling_small", Vector3(d[0], -0.2, d[1]), d[0], d[2], {"tint": Color(0.62, 0.72, 0.62), "sat": 0.75}, d[3])
	for i in 9:
		prop("fern_02", Vector3(-4.0 + i * 1.95, 0.02, -3.1 + 0.3 * sin(i * 2.1)), i * 1.3, 1.2, {"tint": Color(0.6, 0.75, 0.55)}, ["_a", "_b", "_c", "_d"][i % 4], false)
	prop("rock_moss_set_02", Vector3(3.2, 0.0, -2.9), 0.6, 0.6, moss, "rock10")
	prop("rock_moss_set_02", Vector3(-2.4, 0.0, -2.7), 2.0, 0.7, moss, "rock12")
	banner_rope(Vector3(-3.0, 5.2, -3.7), Vector3(8.4, 5.6, -3.7), 18, 1.1, [Color("7c2018"), Color("b08a4c"), Color("26405a")])
	for px in [-3.0, 8.4]:
		v._rod(root, Vector3(px, 0, -3.7), Vector3(px, 5.7, -3.7), 0.07, v.M["dark"])

func _street() -> void:
	_floor_box(v.M["stone"])
	# two photos of old shops, pressed into real depth, stand along the back of the street
	facade("street_a", Vector3(-10.0, -0.02, -4.7), 6.7, 1.7, 0.0, {"edge": 0.0})
	facade("street_b", Vector3(-10.0 + facade_width("street_a", 6.7) - 0.05, -0.02, -4.7), 6.7, 1.7, 0.0, {"edge": 0.0})
	for x in [-5.0, -0.5, 4.2, 8.6]:
		lamp(Vector3(x, 1.9, -2.2), Color("ff9a48"), 1.5, 4.4, 0.08)
	var dark := {"tint": Color(0.75, 0.7, 0.68), "wet": 0.5}
	for d in [[-0.9, -2.7, 0.2], [-0.2, -3.0, 1.0], [9.5, -2.8, 2.0], [10.2, -2.95, 0.4]]:
		prop("wine_barrel_01", Vector3(d[0], 0, d[1]), d[2], 1.05, dark)
	prop("wine_barrel_01", Vector3(-0.55, 0.9, -2.85), 0.9, 1.0, dark)
	prop("chinese_tea_table", Vector3(3.0, 0, -2.6), 0.3, 1.15, dark)
	for d in [[2.2, -2.5, 0.2], [3.8, -2.8, 0.5]]:
		prop("chinese_stool", Vector3(d[0], 0, d[1]), d[2], 0.75, dark)
	prop("ceramic_vase_01", Vector3(3.0, 0.575, -2.6), 0.0, 0.8)
	prop("antique_ceramic_vase_01", Vector3(6.0, 0.0, -3.0), 0.0, 1.7)
	prop("antique_ceramic_vase_01", Vector3(6.6, 0.0, -3.15), 1.0, 1.35)
	prop("wooden_crate_01", Vector3(7.6, 0, -2.9), 0.2, 1.2, dark)
	prop("wooden_crate_01", Vector3(7.5, 0.4, -2.95), -0.2, 1.0, dark)
	prop("wooden_bucket_01", Vector3(10.9, 0, -2.5), 0.0, 1.3, dark)
	prop("chinese_armchair", Vector3(1.0, 0, -2.75), 0.35, 1.0, dark)
	for p in [Vector3(11.2, 4.6, 1.9), Vector3(11.2, 4.6, -1.9)]:
		v._rod(root, p, p + Vector3(0, 1.6, 0), 0.015, v.M["iron"])
		prop("chinese_chandelier", p, 0.3, 1.25, {"glow": Color(1.6, 0.8, 0.32)})
		lamp(p + Vector3(0, -0.4, 0), Color("ffab55"), 1.8, 4.5)
	lamp(Vector3(4.0, 2.4, 3.4), Color("ff8a40"), 1.2, 7.0)

## A photo with a height map (art/<name>.jpg + art/<name>_h.png) as a wall with real depth.
## p = lower left corner at the wall, tall = height in metres, deep = how far the nearest part stands out.
func facade(name: String, p: Vector3, tall: float, deep: float, turn := 0.0, o := {}) -> MeshInstance3D:
	var wide := facade_width(name, tall)
	var m := PlaneMesh.new()
	m.orientation = PlaneMesh.FACE_Z
	m.size = Vector2(wide, tall)
	m.subdivide_width = 260
	m.subdivide_depth = int(260.0 * tall / wide)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://facade.gdshader")
	mat.set_shader_parameter("pic", load("res://art/%s.jpg" % name))
	mat.set_shader_parameter("relief", load("res://art/%s_h.png" % name))
	mat.set_shader_parameter("size", m.size)
	mat.set_shader_parameter("deep", deep)
	for k in o:
		mat.set_shader_parameter(k, o[k])
	var pivot := Node3D.new()
	pivot.position = p
	pivot.rotation.y = turn
	root.add_child(pivot)
	var mi: MeshInstance3D = v._mesh(pivot, m, mat, Vector3(wide * 0.5, tall * 0.5, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # its shadows are already in the photo
	mi.custom_aabb = AABB(Vector3(-wide * 0.5, -tall * 0.5, -0.1), Vector3(wide, tall, deep + 0.2))
	return mi

func facade_width(name: String, tall: float) -> float:
	var t: Texture2D = load("res://art/%s.jpg" % name)
	return tall * t.get_width() / t.get_height()

func _floor_box(m: Material) -> void:
	v._box(root, Vector3(26.0, 0.5, 16.0), m, Vector3(5.5, -0.25, 2.8)).layers = v.Mood.L_FLOOR

func _cliff() -> void:
	var rock := _mix(ROCK, {"wet": 0.85, "tint": Color(0.42, 0.46, 0.52), "top": 0.3, "top_col": Color(0.10, 0.12, 0.07)})
	# plank path over the abyss
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var x := -6.0
	while x < 13.2:
		var w := r.randf_range(0.26, 0.36)
		var long := 3.5 + r.randf_range(-0.35, 0.35)
		var b: MeshInstance3D = v._box(root, Vector3(w - 0.025, 0.09, long), v.M["plank"], Vector3(x + w * 0.5, -0.045 - r.randf() * 0.02, r.randf_range(-0.1, 0.1)))
		b.rotation = Vector3(r.randf_range(-0.004, 0.004), r.randf_range(-0.03, 0.03), 0)
		x += w
	for z in [-1.35, 1.35]:
		v._rod(root, Vector3(-6.5, -0.24, z), Vector3(13.5, -0.24, z), 0.13, v.M["dark"])
	for i in 8:
		var bx := -5.0 + i * 2.5
		v._rod(root, Vector3(bx, -0.4, 1.7), Vector3(bx + 0.1, -3.6, -2.6), 0.1, v.M["dark"])
		v._rod(root, Vector3(bx, -0.36, -2.8), Vector3(bx, -0.36, 1.9), 0.11, v.M["dark"])
		for z in [-1.62, 1.62]:
			v._rod(root, Vector3(bx, -0.3, z), Vector3(bx, 1.05, z), 0.05, v.M["iron"])
			v._ball(root, 0.07, v.M["bronze"], Vector3(bx, 1.08, z))
			if i < 7:
				chain(Vector3(bx, 0.95, z), Vector3(bx + 2.5, 0.95, z), 0.28)
	# rock around it: behind the player, at the end of the path, and below the drop
	prop("mountainside", Vector3(-6.4, -6.0, -3.4), 0.35, 1.5, rock)
	prop("mountainside", Vector3(17.4, -5.0, -3.6), -0.75, 1.6, rock)
	prop("mountainside", Vector3(19.0, -5.0, 5.5), -1.75, 1.7, rock)
	prop("namaqualand_cliff_02", Vector3(4.0, -8.2, -4.6), 0.0, 1.0, rock)
	prop("namaqualand_cliff_01", Vector3(-8.2, -5.6, 4.6), 1.3, 1.5, rock)
	prop("namaqualand_boulder_03", Vector3(13.9, -0.9, -2.1), 0.5, 1.5, rock)
	prop("namaqualand_boulder_04", Vector3(14.2, -0.8, 2.4), 2.1, 1.7, rock)
	for d in [[2.4, -3.5, 4.0, "_a"], [10.3, -3.7, 4.6, "_c"]]:
		prop("pine_sapling_small", Vector3(d[0], -1.4, d[1]), d[0], d[2], {"tint": Color(0.4, 0.5, 0.45), "sat": 0.6, "wet": 0.5}, d[3])
	banner_rope(Vector3(-4.0, 5.6, -2.1), Vector3(12.3, 5.4, -2.1), 22, 1.3, [Color("8a2418"), Color("d8c89c"), Color("8a2418"), Color("35506a")], 0.62)
	for px in [-4.0, 12.3]:
		v._rod(root, Vector3(px, -0.3, -2.1), Vector3(px, 5.8, -2.1), 0.08, v.M["dark"])
	for d in [[-1.6, -1.7], [5.6, -1.7], [11.6, 1.75]]:
		_stand_lantern(Vector3(d[0], 0, d[1]))
	spot(Vector3(2.0, 13.0, -9.0), Vector3(7.0, 1.5, 0), Color("a8c4ee"), 5.0, 34.0, 30.0, 2.0)

func chain(a: Vector3, b: Vector3, sag: float) -> void:
	var last := a
	for i in range(1, 13):
		var t := i / 12.0
		var p := a.lerp(b, t) - Vector3(0, sin(PI * t) * sag, 0)
		v._rod(root, last, p, 0.022, v.M["iron"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		last = p

func _stand_lantern(p: Vector3) -> void:
	v._rod(root, p, p + Vector3(0, 2.3, 0), 0.045, v.M["iron"])
	v._rod(root, p + Vector3(0, 2.25, 0), p + Vector3(0.4, 2.25, 0), 0.03, v.M["iron"])
	v._paper_lantern(p + Vector3(0.38, 2.28, 0), 0.0, root)
	lamp(p + Vector3(0.38, 1.7, 0.2), Color("ffa04a"), 2.4, 4.5, 0.25)

func _cave() -> void:
	_floor_box(v.M["stone"])
	_cave_shell()
	var rock := _mix(ROCK, {"wet": 0.55, "tint": Color(0.36, 0.33, 0.31), "sat": 0.2})
	prop("namaqualand_cliff_02", Vector3(3.5, -0.8, -7.6), 0.1, 1.05, rock)
	prop("mountainside", Vector3(-6.0, -1.2, -5.2), 0.7, 0.95, rock)
	prop("namaqualand_cliff_01", Vector3(14.6, -0.6, -5.4), -0.6, 1.3, rock)
	prop("namaqualand_cliff_01", Vector3(14.8, -0.6, 6.6), -2.2, 1.3, rock)
	for d in [[-3.4, -4.4, 1.2, 1], [0.8, -5.2, 1.0, 2], [8.8, -4.9, 1.1, 3], [11.6, -3.6, 0.8, 4], [12.4, 4.6, 1.1, 5], [-4.6, 5.0, 1.3, 2]]:
		prop("namaqualand_boulder_0%d" % (3 + int(d[3]) % 2), Vector3(d[0], -0.45, d[1]), d[3], d[2], rock)
	_guardian(Vector3(16.6, -0.3, 0), 10.6)
	for p in [Vector3(-1.8, 0, -3.9), Vector3(5.4, 0, -4.1), Vector3(12.3, 0, -3.5), Vector3(12.3, 0, 3.9)]:
		_dragon_pillar(p)
	for d in [[0.9, -2.7, 9, 0.4], [3.6, -3.1, 14, 0.7], [7.6, -2.9, 12, 0.55], [10.2, -2.6, 9, 0.4], [10.8, 3.0, 10, 0.5], [13.4, -1.6, 10, 0.35], [13.4, 1.6, 10, 0.35]]:
		candles(Vector3(d[0], 0, d[1]), d[2], d[3])
	for z in [-0.75, 0.75]:
		prop("brass_candleholders", Vector3(13.0, 0, z), 0.4 + z, 1.7, {}, "03")
		lamp(Vector3(12.7, 1.9, z), Color("ffa04a"), 1.4, 5.0, 0.2)
	# light falls through a hole in the roof
	spot(Vector3(9.5, 15.0, -5.0), Vector3(7.2, 0, -0.6), Color("a9cbe8"), 9.0, 17.0, 26.0, 5.0)
	spot(Vector3(10.0, 1.2, 2.4), Vector3(16.6, 5.6, 0), Color("ffb06a"), 7.0, 36.0, 18.0, 0.4).shadow_enabled = false
	spot(Vector3(12.6, 9.5, -4.5), Vector3(16.6, 6.5, 0), Color("88b4d8"), 4.0, 38.0, 16.0, 0.4).shadow_enabled = false
	lamp(Vector3(3.0, 4.5, -5.0), Color("5c86a8"), 1.6, 9.0, 0.0)
	lamp(Vector3(-2.0, 3.0, 4.0), Color("5c86a8"), 1.0, 9.0, 0.0)
	for q in [Vector3(-0.2, 2.2, -5.6), Vector3(5.0, 3.0, -6.0), Vector3(10.6, 2.6, -5.6)]:   # fire light on the back wall
		lamp(q, Color("ff9448"), 2.6, 8.0, 0.15)
	embers(Vector3(6.0, 1.0, -2.0), 40, 5.0)

## Rough tube of rock around the whole stage.
func _cave_shell() -> void:
	var fn := FastNoiseLite.new()
	fn.frequency = 0.13
	fn.fractal_octaves = 5
	fn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 70
	var na := 84
	for i in nx + 1:
		var x := -11.0 + 32.0 * i / nx
		var close := 1.0 - 0.86 * smoothstep(17.0, 21.0, x) - 0.86 * (1.0 - smoothstep(-11.0, -7.5, x))
		for k in na + 1:
			var a := TAU * (k % na) / na
			var d := Vector3(0, sin(a), cos(a))
			var p := Vector3(x, 3.0 + d.y * 8.6 * close, 2.6 + d.z * 11.8 * close)
			p -= d * (fn.get_noise_3d(x, d.y * 9.0, d.z * 11.0) * 0.5 + 0.5) * 2.2
			if d.y > 0.55:                                                  # dripstone
				p.y -= pow(maxf(0.0, fn.get_noise_2d(x * 4.5, p.z * 4.5)), 3.0) * 5.0 * smoothstep(0.55, 0.8, d.y) * smoothstep(1.5, 4.0, absf(p.z))
			p.y = maxf(p.y, -0.6)
			st.add_vertex(p)
	for i in nx:
		for k in na:
			var q := i * (na + 1) + k
			for e in [q, q + na + 1, q + 1, q + 1, q + na + 1, q + na + 2]:
				st.add_index(e)
	st.generate_normals()
	var m: MeshInstance3D = v._mesh(root, st.commit(), surf("dark_rock", 0.22, {"tint": Color(1.25, 1.12, 1.0), "wet": 0.6, "bump": 1.4}))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF          # the hole in the roof is where the light comes in

## The giant stone guardian: our own painting pressed into a relief.
func _guardian(p: Vector3, tall: float) -> void:
	var img: Image = (load("res://art/guard_h.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var wide := tall * w / h
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in h:
		for i in w:
			var u := float(i) / (w - 1)
			var t := float(j) / (h - 1)
			st.set_uv(Vector2(u, t))
			st.add_vertex(Vector3(-img.get_pixel(i, j).r * tall * 0.13, (1.0 - t) * tall, (u - 0.5) * wide))
	for j in h - 1:
		for i in w - 1:
			var q := j * w + i
			for e in [q, q + 1, q + w, q + 1, q + w + 1, q + w]:
				st.add_index(e)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/guard.png")
	m.albedo_color = Color(1.0, 0.95, 0.9)
	m.roughness = 0.75
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission_texture = load("res://art/guard.png")
	m.emission_energy_multiplier = 0.06
	v._mesh(root, st.commit(), m, p)

func _dragon_pillar(p: Vector3) -> void:
	var m := surf("rock_wall_10", 0.45, {"sat": 0.15, "tint": Color(0.75, 0.7, 0.66), "wet": 0.4})
	v._cyl(root, 0.55, 0.62, 9.5, m, p + Vector3(0, 4.75, 0))
	v._cyl(root, 0.8, 0.95, 0.5, m, p + Vector3(0, 0.25, 0))
	var pts := []
	for i in 40:
		var a := i * 0.55 + p.x
		pts.append(Vector4(p.x + cos(a) * 0.68, 0.6 + i * 0.2, p.z + sin(a) * 0.68, 0.13 * (1.0 - 0.6 * absf(i / 20.0 - 1.0))))
	v._branch(root, pts, v.M["bronze"], 0.1)
	for i in range(3, 37):                  # fins along the back, so the coil reads as a dragon
		var a := i * 0.55 + p.x
		var out := Vector3(cos(a), 0.55, sin(a)).normalized()
		var fin: MeshInstance3D = v._cyl(root, 0.0, 0.07, 0.24, v.M["bronze"], Vector3(p.x, 0.6 + i * 0.2, p.z) + Vector3(cos(a), 0, sin(a)) * 0.78 + out * 0.08)
		fin.quaternion = Quaternion(Vector3.UP, out)

func _snow() -> void:
	var white := Color(0.74, 0.80, 0.92)
	var rock := _mix(ROCK, {"top": 0.85, "top_col": white, "tint": Color(0.42, 0.46, 0.54)})
	ground("snow_02", 0.3, Rect2(-9, -10, 30, 22), 0.75, {"tint": Color(0.72, 0.79, 0.93), "bump": 1.6})
	var wall := surf("castle_wall_slates", 0.45, {"sat": 0.2, "tint": Color(0.5, 0.54, 0.62), "top": 0.95, "top_col": white})
	parapet(Vector3(-6.0, 0, -3.5), Vector3(12.4, 0, -3.5), 9, wall)
	for d in [[-4.6, -5.6, 1.7, 1], [3.0, -6.0, 2.2, 2], [9.2, -5.6, 1.8, 3], [15.0, -6.4, 3.0, 2], [13.8, 6.0, 2.4, 3], [-6.4, 5.4, 2.0, 2]]:
		prop("namaqualand_boulder_0%d" % (3 + int(d[3]) % 2), Vector3(d[0], -0.6, d[1]), d[3], d[2], rock)
	for d in [[-2.6, -5.0, 6.0, "_a"], [5.6, -5.4, 7.2, "_b"], [11.6, -5.0, 5.6, "_a"], [10.9, 5.0, 6.0, "_c"], [-5.8, 2.8, 5.5, "_a"]]:
		prop("pine_sapling_small", Vector3(d[0], -0.2, d[1]), d[0] * 2.0, d[2], {"tint": Color(0.42, 0.52, 0.55), "sat": 0.5, "top": 0.62, "top_col": white}, d[3])
	for x in [-0.8, 3.4, 8.0]:
		_snow_lantern(Vector3(x, 0, -2.5), wall)
	_snow_lantern(Vector3(10.9, 0, 2.6), wall)
	for s in [-1.0, 1.0]:
		v._box(root, Vector3(0.8, 0.8, 0.8), wall, Vector3(11.6, 0.4, s * 1.75))
		prop("lion_head", Vector3(11.6, 0.8, s * 1.75), -PI / 2 - s * 0.2, 2.1, {"tint": Color(1.3, 1.25, 1.15), "top": 0.6, "top_col": white})
	banner_rope(Vector3(-4.0, 5.4, -3.1), Vector3(7.8, 5.2, -3.1), 18, 1.2, [Color("8f2418"), Color("c9b98c"), Color("8f2418"), Color("2c4560")], 0.6)
	for px in [-4.0, 7.8]:
		v._rod(root, Vector3(px, 0, -3.1), Vector3(px, 5.6, -3.1), 0.08, v.M["dark"])
	snow = CPUParticles3D.new()
	var q := SphereMesh.new()
	q.radius = 0.018
	q.height = 0.036
	q.radial_segments = 5
	q.rings = 2
	snow.mesh = q
	var sm: StandardMaterial3D = v._plain(Color(0.92, 0.96, 1.0), 1.0)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow.material_override = sm
	snow.amount = 1100
	snow.lifetime = 6.0
	snow.preprocess = 6.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(17, 0.5, 9)
	snow.position = Vector3(6, 8.5, 0)
	snow.direction = Vector3.DOWN
	snow.spread = 12.0
	snow.initial_velocity_min = 0.9
	snow.initial_velocity_max = 1.8
	snow.gravity = Vector3.ZERO
	snow.scale_amount_min = 0.4
	snow.scale_amount_max = 1.3
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(snow)

func _snow_lantern(p: Vector3, m: Material) -> void:
	var keep: Material = v.M["stone_lit"]
	v.M["stone_lit"] = m
	v._stone_lantern(p, root)
	v.M["stone_lit"] = keep
	lamp(p + Vector3(0, 1.3, 0.5), Color("ffa048"), 2.6, 5.0, 0.12)
	v.mood._halo(root, p + Vector3(0, 1.2, 0.25), Vector2(2.0, 2.0), Color("ff9a3c"), 0.35, true)

# ------------------------------------------------------------------ wind you can see

func _wind_streaks() -> void:
	ribbons = CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.006, 0.9, 0.006)
	ribbons.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ribbons.material_override = mat
	ribbons.amount = 70
	ribbons.lifetime = 1.4
	ribbons.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ribbons.emission_box_extents = Vector3(8.0, 2.8, 2.6)
	ribbons.position = Vector3(6.2, 3.3, 0)
	ribbons.direction = Vector3.RIGHT
	ribbons.spread = 4.0
	ribbons.gravity = Vector3.ZERO
	ribbons.particle_flag_align_y = true
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.34))
	ribbons.color_ramp = g
	ribbons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbons.emitting = false
	root.add_child(ribbons)

func update(clock: float, wind: float, dt: float) -> void:
	if root == null or not is_instance_valid(root):
		return
	for f in flickers:
		if is_instance_valid(f[0]):
			f[0].light_energy = f[1] * (1.0 + f[3] * (0.6 * sin(clock * 7.1 + f[2]) + 0.4 * sin(clock * 17.3 + f[2] * 2.0)))
	blow = lerpf(blow, clampf(wind / 200.0, -1.2, 1.2), 1.0 - exp(-4.0 * dt))
	for k in mats:
		if (k as String).begins_with("cloth"):
			mats[k].set_shader_parameter("wind", blow)
	if is_instance_valid(ribbons):
		var dir := signf(wind) if absf(wind) > 20.0 else 0.0
		if dir != last_dir:
			last_dir = dir
			ribbons.emitting = dir != 0.0
			ribbons.direction = Vector3(dir if dir != 0.0 else 1.0, 0, 0)
			ribbons.initial_velocity_min = 4.0 + absf(wind) * 0.025
			ribbons.initial_velocity_max = 7.0 + absf(wind) * 0.04
	if snow != null and is_instance_valid(snow):
		snow.gravity = Vector3(blow * 2.6, 0, 0)
