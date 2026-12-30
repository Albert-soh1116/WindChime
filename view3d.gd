extends Node3D
## The 3D picture of the game. The physics stays flat (2D, see main.gd); this file copies every
## bead, screen, box and the chime into a 3D courtyard, 100 physics pixels = 1 metre,
## and moves the camera: side view to aim, then a chase view that follows the bead.

const K := 0.01
const GROUND_Y := 700.0
const DEPTH := 0.9          # how deep walls and boxes are, front to back
const R_BEAD := 0.14
const BELL_RING := 0.34

## Look of each round: backdrop, sunlight, light from the sky, mist colour, lantern strength.
const LOOKS := [
	# 0 mountain gate, misty dawn
	{"bg": "res://art/bg1.jpg", "sun": Color("ffd09a"), "sun_e": 1.5, "dir": Vector3(-30, -58, 0), "amb": 0.5, "fog": Color("6f7f86"), "haze": Color("8d9a9f"), "lamp": 0.6, "cloud": 1.0, "wave": 0.8, "fog_bank": 0.2, "leaf": Color(1, 1, 1), "leaf_speed": 1.0, "dim": Color(0.7, 0.72, 0.78), "beam": Color("ffd9a0"), "beam_e": 0.1, "wet": 0.85, "neon": Color("ffb45c"), "silk": [Color("ffd9a0"), Color("ffb765"), Color("fff0d2")], "silk_e": 0.7, "vol": 0.013, "vcol": Color("a8b4b8"), "expo": 1.02, "sat": 1.02},
	# 1 stone cave under the mountain
	{"bg": "res://art/bg2.jpg", "sun": Color("8fb0d0"), "sun_e": 0.0, "dir": Vector3(-60, -40, 0), "amb": 0.32, "fog": Color("141a20"), "haze": Color("10161c"), "lamp": 1.0, "cloud": 0.0, "wave": 0.0, "fog_bank": 0.0, "leaf": Color(0, 0, 0, 0), "leaf_speed": 0.2, "dim": Color(0.1, 0.1, 0.12), "beam": Color("a9cbe8"), "beam_e": 0.0, "wet": 0.9, "neon": Color("ff5a2c"), "silk": [Color("ff3a22"), Color("ffa63c"), Color("ff6a26")], "silk_e": 1.0, "vol": 0.034, "vcol": Color("8496a4"), "expo": 1.4, "sat": 0.95},
	# 2 plank path on the cliff, thunderstorm
	{"bg": "res://art/bg3.jpg", "sun": Color("b4c8e6"), "sun_e": 0.8, "dir": Vector3(-44, -44, 0), "amb": 0.75, "fog": Color("2e383f"), "haze": Color("3a464f"), "lamp": 1.6, "cloud": 2.6, "wave": 1.7, "fog_bank": 0.36, "leaf": Color(0.8, 0.85, 0.8), "leaf_speed": 2.6, "dim": Color(0.95, 1.0, 1.12), "beam": Color("9fc4ff"), "beam_e": 0.10, "wet": 1.0, "neon": Color("2fe0c8"), "silk": [Color("2fd8c4"), Color("5aa8ff"), Color("ffa850")], "silk_e": 0.85, "vol": 0.02, "vcol": Color("7c90a4"), "expo": 1.14, "sat": 0.92},
	# 3 snow temple, full moon
	{"bg": "res://art/bg6.jpg", "sun": Color("a9c2ff"), "sun_e": 1.1, "dir": Vector3(-36, -50, 0), "amb": 0.42, "fog": Color("1d2a44"), "haze": Color("1a2842"), "lamp": 1.9, "cloud": 0.6, "wave": 0.6, "fog_bank": 0.24, "leaf": Color(0, 0, 0, 0), "leaf_speed": 0.6, "dim": Color(1.0, 1.04, 1.16), "beam": Color("8fb4ff"), "beam_e": 0.12, "wet": 1.0, "neon": Color("ff3560"), "silk": [Color("ff3a22"), Color("ffb04a"), Color("2fe0b8")], "silk_e": 1.0, "vol": 0.016, "vcol": Color("8aa4d8"), "expo": 1.0, "sat": 0.95},
	# 4 old street in the evening rain
	{"bg": "res://art/bg5.jpg", "sun": Color("8fa8b8"), "sun_e": 0.35, "dir": Vector3(-40, -30, 0), "amb": 0.34, "fog": Color("2c3638"), "haze": Color("3f4b4a"), "lamp": 1.7, "cloud": 1.2, "wave": 0.7, "fog_bank": 0.25, "leaf": Color(1.2, 0.7, 0.35), "leaf_speed": 0.8, "dim": Color(1.0, 0.98, 0.96), "beam": Color("ffc98a"), "beam_e": 0.0, "wet": 1.0, "neon": Color("ff8a2c"), "silk": [Color("ff5a2c"), Color("ffb04a"), Color("ffd9a0")], "silk_e": 1.1, "vol": 0.030, "vcol": Color("a08c78"), "expo": 1.0, "sat": 0.95},
]

## Colour grading of each round, like a film: what the darkest and brightest parts turn into,
## how strong the S-curve (contrast) is, and how thick the plain fog is. Same order as LOOKS.
const GRADES := [
	{"shade": Color(0.035, 0.05, 0.075), "light": Color(1.0, 0.95, 0.84), "curve": 0.05, "fog_d": 0.0035},   # gate: clear golden morning
	{"shade": Color(0.015, 0.03, 0.04), "light": Color(1.0, 0.97, 0.92), "curve": 0.0, "fog_d": 0.006},    # cave: teal rock, candle gold
	{"shade": Color(0.02, 0.05, 0.075), "light": Color(0.92, 0.97, 1.0), "curve": 0.05, "fog_d": 0.005},     # cliff: storm silver
	{"shade": Color(0.03, 0.045, 0.09), "light": Color(1.0, 0.97, 0.92), "curve": 0.04, "fog_d": 0.005},     # snow: blue night, warm lamps
	{},                                                                                                       # street: kept as it is
]
const BOX_WORDS := "器语无声却见人心风铃真相"

const Mood := preload("res://mood.gd")
var mood := Mood.new()
const Places := preload("res://places.gd")
var places: Places
var chimes: Array = []       # [{ch, node, bells, tassel, halo, off, lights, speed}]
var cast_cache := {}
var side_drawn := false
var bead_light: OmniLight3D
var bead_halo: MeshInstance3D
var rush := 0.0              # 1 right after the shot, then fades
var was_flying := false
var game: Node2D
var follow := true
var cam := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky_mat := PanoramaSkyMaterial.new()
var backdrop_mat := ShaderMaterial.new()
var haze_mat := ShaderMaterial.new()
var glow_plain: Array[float] = []    # the glow levels the old street keeps
var noise_tex: ImageTexture
var leaf_mat: StandardMaterial3D
var birds: Array = []       # [{node, wings, phase}]
var round_idx := 0
var bolt_in := 5.0          # seconds to the next lightning (round 3)
var bolt_t := 9.0
var sun_base := 1.0
var first_person := true    # V switches
var play_t := 0.0
var eye_mode := false        # true while the first-person view is on
var side_view: SubViewport  # small side picture while aiming in first person
var side_cam := Camera3D.new()
var level_root: Node3D
var M := {}
var label_font := SystemFont.new()

var movers: Array = []      # [{body, node}]
var blocks: Array = []
var coins: Array = []       # [{body, node, wob}]
var chime_node: Node3D
var chime_bells: Array = []
var tassel: Node3D
var charm: Node3D            # the PT UM keychain under the chime, swings on its ring
var bead: Node3D
var bead_spin := Basis.IDENTITY
var bands: Array = []
var pouch: Node3D
var grain_no := 0
var chime_halo: MeshInstance3D
var calm := 0.0              # 1 while playing: the painting steps back, the chime steps forward
var dots: Array = []
var trail: MeshInstance3D
var trail_mesh := ImmediateMesh.new()
var trail_pts: Array = []
var leaves: CPUParticles3D
var lamps: Array = []
var roof_rect := Rect2()

var lean := Vector2.ZERO      # mouse position from main.gd: the camera leans a little after it
var cam_pos := Vector3(6, 4, 11)
var cam_look := Vector3(6.4, 3.5, 0)
var cam_fov := 38.0
var facing := 1.0
var after_shot := 0.0
var clock := 0.0

# ------------------------------------------------------------------ small helpers

func p3(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x * K, (GROUND_Y - p.y) * K, z)

## Where a point of the flat game shows up on the screen (for rings and pop-up words).
func to_screen(p: Vector2) -> Vector2:
	return cam.unproject_position(p3(p))

func _tri(tex: String, scale_: float, rough := 0.85, normal := "", metal := 0.0, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://tex/%s.png" % tex)
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_
	if normal != "":
		m.normal_enabled = true
		m.normal_texture = load("res://tex/%s.png" % normal)
	return m

## Wood from a photo (wood.gdshader). tile = metres for one photo, plank > 0 draws separate boards.
func _wood(tex: String, tint: Color, tile: float, bump := 1.0, gloss := 0.0, plank := 0.0, sat := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://wood.gdshader")
	m.set_shader_parameter("pic", load("res://tex/%s.jpg" % tex))
	m.set_shader_parameter("nr", load("res://tex/%s_nr.jpg" % tex))
	m.set_shader_parameter("noise", noise_tex)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("bump", bump)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("plank", plank)
	m.set_shader_parameter("sat", sat)
	return m

## Tells the wood shader how big this piece is. kind: 0 box, 1 round stick, 2 bent branch.
func _shape(mi: MeshInstance3D, half: Vector3, kind: int) -> MeshInstance3D:
	if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader.resource_path.ends_with("wood.gdshader"):
		grain_no += 1
		# the size travels inside the mesh, so there is no limit on the number of pieces
		var src: Array = (mi.mesh as PrimitiveMesh).get_mesh_arrays() if mi.mesh is PrimitiveMesh else mi.mesh.surface_get_arrays(0)
		var one := PackedFloat32Array([half.x, half.y, half.z, kind + fposmod(grain_no * 0.618, 0.98) + 0.005])
		var all := PackedFloat32Array()
		for i in (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			all.append_array(one)
		src[Mesh.ARRAY_CUSTOM0] = all
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mi.mesh = am
	return mi

func _plain(col: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := _plain(col)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _shape(_mesh(parent, b, mat, pos), size * 0.5, 0)

func _ball(parent: Node3D, r: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 32
	s.rings = 16
	return _shape(_mesh(parent, s, mat, pos), Vector3(r, r, r), 1)

func _torus(parent: Node3D, inner: float, outer: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 32
	t.ring_segments = 10
	return _mesh(parent, t, mat, pos)

func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 20
	c.rings = 1
	return _shape(_mesh(parent, c, mat, pos), Vector3(r_bot, h * 0.5, r_bot), 1)

## A round stick from a to b. The mesh is 1 m long, so place_rod can stretch it every frame.
func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := _cyl(parent, r, r, 1.0, mat)
	_place_rod(mi, a, b)
	return mi

func _place_rod(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := maxf(d.length(), 0.001)
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) * 0.5)

func _label(parent: Node3D, text: String, size: float, col: Color, pos: Vector3, rot_y := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = label_font
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.rotation.y = rot_y
	parent.add_child(l)
	return l

## Turns a profile (radius, height) around the vertical axis: bells, domes, lantern caps.
func _lathe(profile: Array, seg := 36) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for i in n:
		for j in seg + 1:
			var a := TAU * j / seg
			var p: Vector2 = profile[i]
			st.set_uv(Vector2(float(j) / seg * 2.0, float(i) / n))
			st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	for i in n - 1:
		for j in seg:
			var q := i * (seg + 1) + j
			for v in [q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

# ------------------------------------------------------------------ setup (once)

func setup(g: Node2D) -> void:
	game = g
	label_font.font_names = PackedStringArray(["KaiTi", "STKaiti", "Kaiti SC", "SimSun", "Microsoft YaHei"])
	M = {
		"wood": _wood("wood_old", Color(1.02, 0.78, 0.58), 0.7, 1.2, 0.1),
		"wood_h": _wood("wood_pine", Color(0.8, 0.72, 0.72), 0.8, 1.0, 0.2, 0.0, 0.62),
		"dark": _wood("wood_old", Color(0.5, 0.36, 0.27), 0.6, 1.0, 0.2),
		"dark_h": _wood("wood_old", Color(0.5, 0.36, 0.27), 0.6, 1.0, 0.2),
		"red": _wood("wood_red", Color(0.82, 0.5, 0.45), 0.8, 1.2, 0.5, 0.0, 0.95),
		"sling": _wood("wood_pine", Color(0.62, 0.5, 0.48), 0.5, 1.2, 0.55, 0.0, 0.72),
		"ceiling": _wood("wood_old", Color(0.72, 0.5, 0.36), 0.8, 1.0, 0.1, 0.31),
		"iron": _plain(Color("2c2a2b"), 0.42, 0.85),
		"stone": _tri("stone", 0.45, 0.7, "stone_n", 0.0, Color(0.74, 0.74, 0.78)),
		"stone_lit": _tri("stone", 1.1, 0.85, "stone_n", 0.0, Color(0.95, 0.92, 0.86)),
		"plaster": _tri("plaster", 0.3, 0.95),
		"paper": _tri("paper", 1.2, 0.95),
		"cord": _plain(Color("5a2f28"), 0.9),
		"rubber": _plain(Color("33241c"), 0.6),
		"hide_edge": _plain(Color("2e1a10"), 0.55),
		"stitch": _plain(Color("d8b070"), 0.7),
		"gold": _plain(Color("e8c070"), 0.28, 0.9),
		"dot": _glow(Color("ffe3b0"), 1.6),
		"window": _glow(Color("ffc880"), 0.9),
		"tile": _plain(Color("3f495c"), 0.45),
		"tile_end": _plain(Color("5b667a"), 0.5),
	}
	M["tile"].cull_mode = BaseMaterial3D.CULL_DISABLED
	var br := _tri("bronze", 1.6, 1.0, "", 0.85)
	br.roughness_texture = load("res://tex/bronze_r.png")
	br.cull_mode = BaseMaterial3D.CULL_DISABLED
	M["bronze"] = br
	for part in [["cast_bell", "relief_bell", 1.0, 1.0], ["cast_top", "relief_top", 1.0, 1.0], ["cast_plate", "relief_bell", 0.6, 0.8]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://bronze.gdshader")
		m.set_shader_parameter("relief", load("res://tex/%s.png" % part[1]))
		m.set_shader_parameter("noise", noise_tex)
		m.set_shader_parameter("deep", part[2])
		m.set_shader_parameter("green", part[3])
		M[part[0]] = m
	var rope := ShaderMaterial.new()
	rope.shader = load("res://rope.gdshader")
	M["rope"] = rope
	M["silk"] = _plain(Color("6e1c14"), 0.55)
	M["jade"] = _plain(Color("3f9a78"), 0.18)
	var blue := StandardMaterial3D.new()                   # dragon body: blue enamel with fine scales
	blue.albedo_texture = _scale_tex()
	blue.roughness = 0.22
	blue.clearcoat_enabled = true
	blue.clearcoat = 0.6
	blue.emission_enabled = true
	blue.emission = Color("2f63d8")
	blue.emission_energy_multiplier = 0.12
	blue.uv1_triplanar = true
	blue.uv1_scale = Vector3.ONE * 9.0
	M["enamel_blue"] = blue
	var flame := _plain(Color("ea5f28"), 0.3)              # dragon mane: orange flame enamel
	flame.clearcoat_enabled = true
	flame.emission_enabled = true
	flame.emission = Color("ff6a2a")
	flame.emission_energy_multiplier = 0.18
	M["enamel_flame"] = flame
	var cg := _plain(Color("c99a4a"), 0.34, 0.9)
	cg.emission_enabled = true
	cg.emission = Color("ffb040")
	cg.emission_energy_multiplier = 0.12
	M["chime_gold"] = cg
	var lit_paper := _tri("paper", 1.2, 0.95)
	lit_paper.emission_enabled = true
	lit_paper.emission = Color("ffcf92")
	lit_paper.emission_energy_multiplier = 0.55
	M["lit_paper"] = lit_paper

	env.background_mode = Environment.BG_COLOR
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.6
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 34.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.0
	for lv in range(7):
		glow_plain.append(env.get_glow_level(lv))
	env.glow_hdr_threshold = 0.88
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 26.0
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.8
	add_child(sun)

	cam.near = 0.05
	cam.far = 90.0
	add_child(cam)
	cam.make_current()

	var fn := FastNoiseLite.new()
	fn.seed = 5
	fn.frequency = 0.018
	fn.fractal_octaves = 4
	var ni := fn.get_seamless_image(256, 256)
	ni.generate_mipmaps()
	noise_tex = ImageTexture.create_from_image(ni)
	side_view = SubViewport.new()
	side_view.size = Vector2i(832, 468)         # twice as fine as it is shown, so the small bells do not flicker
	side_view.msaa_3d = Viewport.MSAA_2X
	side_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(side_view)
	side_view.add_child(side_cam)
	side_cam.fov = 36.0
	side_cam.look_at_from_position(Vector3(4.6, 4.0, 11.7), Vector3(6.45, 3.45, 0), Vector3.UP)
	_make_backdrop()
	_make_haze()
	_make_sling()
	add_child(mood)
	mood.setup(self)
	places = Places.new(self)
	_more_materials()
	bead = _make_bead()
	bead_halo = mood._halo(self, Vector3.ZERO, Vector2(1.5, 1.5), Color("ff9a3c"), 0.5, true)
	add_child(bead)
	for i in 46:
		dots.append(_ball(self, maxf(0.02, 0.045 - i * 0.0012), M["dot"]))
		dots[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	trail = MeshInstance3D.new()
	trail.mesh = trail_mesh
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = tm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)

	leaves = CPUParticles3D.new()
	var lm := QuadMesh.new()
	lm.size = Vector2(0.2, 0.2)
	leaves.mesh = lm
	var leaf := StandardMaterial3D.new()
	leaf.albedo_texture = load("res://tex/leaf.png")
	leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	leaf.billboard_keep_scale = true
	leaf.roughness = 1.0
	leaves.material_override = leaf
	leaf_mat = leaf
	leaves.scale_amount_min = 0.5
	leaves.scale_amount_max = 1.1
	leaves.amount = 46
	leaves.lifetime = 9.0
	leaves.preprocess = 9.0
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(11, 3.0, 4.5)
	leaves.position = Vector3(6.4, 6.0, -2.4)
	leaves.direction = Vector3(1, 0, 0)
	leaves.spread = 60.0
	leaves.initial_velocity_min = 0.2
	leaves.initial_velocity_max = 0.7
	leaves.angular_velocity_min = -160.0
	leaves.angular_velocity_max = 160.0
	leaves.angle_max = 360.0
	leaves.gravity = Vector3(0, -0.18, 0)
	add_child(leaves)

## The painting wraps around the whole terrace, mirrored so the edges meet without a seam.
## Below it, a mirror image looks like a reflection in the water. Above it, a stretched mirror of the painting's top edge fills the rest of the sky.
func _make_backdrop() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 22.0
	var seg := 96
	for i in seg:
		for band in [[-40.0, 0.45, -5.0, 0.998, r], [-5.0, 0.998, 15.0, 0.002, r], [15.0, 0.002, 42.0, 0.1, r * 0.5]]:
			for c in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var t: float = float(i + c[0]) / seg * 4.0      # 4 copies around
				var a := (t - 0.5) * PI * 0.5                  # 0 = straight behind the stage
				var copy := i * 4 / seg
				var u := t - copy
				if copy % 2 == 1:
					u = 1.0 - u
				var top: bool = c[1] == 1
				var rr: float = band[4] if top else r
				st.set_uv(Vector2(clampf(u, 0.002, 0.998), band[3] if top else band[1]))
				st.set_color(Color(1.0 if band[0] < -10.0 else 0.0, float(copy % 2), 0.0))
				st.add_vertex(Vector3(sin(a) * rr, band[2] if top else band[0], -cos(a) * rr))
	backdrop_mat.shader = load("res://backdrop.gdshader")
	backdrop_mat.set_shader_parameter("noise", noise_tex)
	var b := _mesh(self, st.commit(), backdrop_mat, Vector3(6.4, 0, 0))
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Mist in front of the painting: hides the top edge and softens the mirror seams.
func _make_haze() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[-40.0, 21.6, 0.0], [-8.0, 21.6, 0.0], [-3.0, 21.6, 0.0], [4.0, 21.6, 0.0], [12.0, 21.6, 0.0], [15.0, 21.5, 0.92], [17.0, 20.6, 1.0], [42.0, 10.4, 1.0]]
	var seg := 144
	for i in seg:
		for k in rows.size() - 1:
			for c in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var t: float = float(i + c[0]) / seg * 4.0
				var a := (t - 0.5) * PI * 0.5
				var near_seam := absf(t - roundf(t))             # 0 at a seam between two copies
				var mist := 0.62 * (1.0 - smoothstep(0.0, 0.17, near_seam))
				var row: Array = rows[k + c[1]]
				st.set_color(Color(1, 1, 1, maxf(row[2], mist)))
				st.set_uv(Vector2(t, row[0]))
				st.add_vertex(Vector3(sin(a) * row[1], row[0], -cos(a) * row[1]))
	haze_mat.shader = load("res://haze.gdshader")
	haze_mat.set_shader_parameter("noise", noise_tex)
	haze_mat.render_priority = -10
	var h := _mesh(self, st.commit(), haze_mat, Vector3(6.4, 0, 0))
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Materials of the five places.
func _more_materials() -> void:
	var wax := _plain(Color("d8b888"), 0.6)
	wax.emission_enabled = true
	wax.emission = Color("ff8a40")
	wax.emission_energy_multiplier = 0.35
	M["wax"] = wax
	var paper := ShaderMaterial.new()
	paper.shader = load("res://lantern.gdshader")
	paper.set_shader_parameter("noise", noise_tex)
	M["paper"] = paper
	M["door"] = _wood("wood_red", Color(0.62, 0.22, 0.16), 1.1, 1.3, 0.35, 0.21, 0.9)
	M["plaque"] = _wood("wood_old", Color(0.16, 0.12, 0.10), 0.8, 0.8, 0.4)
	M["shopwall"] = _wood("wood_old", Color(0.36, 0.25, 0.18), 0.9, 1.2, 0.25, 0.3)
	M["plank"] = _wood("wood_old", Color(0.36, 0.33, 0.32), 0.9, 1.5, 0.55, 0.0, 0.45)
	M["shoplight"] = _glow(Color("ff9d48"), 1.5)
	M["shopdark"] = _plain(Color("120d0a"), 0.6)
	M["dot_fwd"] = _glow(Color("ffc24a"), 2.2)
	M["dot_back"] = _glow(Color("5ab4ff"), 2.2)
	M["dot"] = _glow(Color("f4f2ea"), 1.8)
	M["dot_weak"] = _glow(Color("b9bcc0"), 0.7)

func _make_courtyard() -> void:
	# a stone terrace above the water, with a railing around it
	_box(self, Vector3(21.0, 0.5, 13.0), M["stone"], Vector3(5.5, -0.25, 2.8)).layers = Mood.L_FLOOR
	_box(self, Vector3(21.3, 0.16, 13.3), M["stone_lit"], Vector3(5.5, -0.1, 2.8)).layers = Mood.L_FLOOR
	_railing(Vector3(-4.8, 0, -3.5), Vector3(15.8, 0, -3.5), 10)
	_railing(Vector3(15.8, 0, -3.5), Vector3(15.8, 0, 9.1), 6)
	_railing(Vector3(-4.8, 0, -3.5), Vector3(-4.8, 0, 9.1), 6)
	_railing(Vector3(-4.8, 0, 9.1), Vector3(15.8, 0, 9.1), 10)
	# two stone lanterns with a warm light
	for x in [0.2, 7.6]:
		_stone_lantern(Vector3(x, 0, -2.5))

func _railing(a: Vector3, b: Vector3, n: int, parent: Node3D = self) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	var l := a.distance_to(b)
	root.position = a
	root.rotation.y = atan2(-(b.z - a.z), b.x - a.x)
	_box(root, Vector3(l, 0.14, 0.34), M["stone_lit"], Vector3(l * 0.5, 0.07, 0))
	_box(root, Vector3(l, 0.1, 0.2), M["stone_lit"], Vector3(l * 0.5, 0.78, 0))
	for i in n + 1:
		var x := l * i / n
		_box(root, Vector3(0.24, 0.98, 0.24), M["stone_lit"], Vector3(x, 0.49, 0))
		_ball(root, 0.14, M["stone_lit"], Vector3(x, 1.1, 0))
		if i < n:
			_box(root, Vector3(l / n - 0.5, 0.4, 0.07), M["stone_lit"], Vector3(x + l / n * 0.5, 0.42, 0))

func _stone_lantern(p: Vector3, parent: Node3D = self) -> void:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	_cyl(n, 0.26, 0.34, 0.16, M["stone_lit"], Vector3(0, 0.08, 0))
	_cyl(n, 0.1, 0.13, 0.75, M["stone_lit"], Vector3(0, 0.53, 0))
	_cyl(n, 0.3, 0.16, 0.14, M["stone_lit"], Vector3(0, 0.97, 0))
	_box(n, Vector3(0.28, 0.3, 0.28), M["window"], Vector3(0, 1.19, 0))
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_box(n, Vector3(0.06, 0.32, 0.06), M["stone_lit"], Vector3(c.x * 0.15, 1.19, c.y * 0.15))
	_mesh(n, _lathe([Vector2(0.0, 0.34), Vector2(0.07, 0.3), Vector2(0.12, 0.17), Vector2(0.26, 0.07), Vector2(0.42, 0.03), Vector2(0.42, -0.02), Vector2(0.0, -0.02)], 6), M["stone_lit"], Vector3(0, 1.36, 0))
	if parent != self:
		return
	var l := OmniLight3D.new()
	l.light_color = Color("ffb870")
	l.omni_range = 4.5
	l.position = Vector3(0, 1.25, 0.45)
	n.add_child(l)
	lamps.append(l)

## A bent branch: a smooth tube through the points. Each point: Vector4(x, y, z, thickness).
func _branch(parent: Node3D, pts: Array, mat: Material, wild := 0.05) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	var steps := 10
	var long := 0.0
	var last := Vector3.INF
	for i in pts.size() - 1:
		for k in steps + (1 if i == pts.size() - 2 else 0):
			var t := float(k) / steps
			var a: Vector4 = pts[maxi(i - 1, 0)]
			var d: Vector4 = pts[mini(i + 2, pts.size() - 1)]
			var v: Vector4 = (pts[i] as Vector4).cubic_interpolate(pts[i + 1], a, d, t)
			var c := Vector3(v.x, v.y, v.z)
			if last != Vector3.INF:
				long += c.distance_to(last)
			last = c
			rows.append([c, v.w, long])
	var seg := 20
	for i in rows.size():
		var dir: Vector3 = (rows[mini(i + 1, rows.size() - 1)][0] - rows[maxi(i - 1, 0)][0]).normalized()
		var x := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
		var z := x.cross(dir)
		for q in seg + 1:
			var a := TAU * q / seg
			var lump: float = 1.0 + wild * (sin(a * 2.0 + rows[i][2] * 9.0) * 0.6 + sin(a * 3.0 - rows[i][2] * 17.0 + 1.0) * 0.4)
			var out := x * cos(a) + z * sin(a)
			st.set_normal(out)
			st.set_uv(Vector2(float(q) / seg, rows[i][2]))
			st.add_vertex(rows[i][0] + out * rows[i][1] * lump)
	for i in rows.size() - 1:
		for q in seg:
			var a := i * (seg + 1) + q
			for n in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]:
				st.add_index(n)
	var mi := _mesh(parent, st.commit(), mat)
	return _shape(mi, Vector3.ONE, 2)

func _make_sling() -> void:
	# a forked branch, oiled by many hands
	var s := p3(game.SLING)
	var joint := s + Vector3(0, -0.5, 0)
	_branch(self, [Vector4(s.x, 0.0, 0, 0.088), Vector4(s.x + 0.012, joint.y * 0.35, 0.01, 0.072), Vector4(s.x - 0.008, joint.y * 0.75, -0.008, 0.076),
		Vector4(joint.x, joint.y - 0.02, 0, 0.09), Vector4(joint.x, joint.y + 0.07, 0, 0.05)], M["sling"])
	_cyl(self, 0.16, 0.3, 0.14, M["stone_lit"], Vector3(s.x, 0.07, 0))
	for k in 5:                                               # cord wound round the handle
		_torus(self, 0.062, 0.094, M["cord"], joint + Vector3(0, -0.13 - k * 0.03, 0))
	for k in 2:
		_torus(self, 0.066, 0.09, M["gold"], joint + Vector3(0, -0.103 - k * 0.174, 0))
	for side in [-1.0, 1.0]:
		var tip := s + Vector3(-0.2 * side, 0.16, 0.32 * side)
		var mid := s + Vector3(-0.15 * side, -0.24, 0.27 * side)
		_branch(self, [Vector4(joint.x, joint.y - 0.06, 0, 0.066), Vector4(joint.x - 0.05 * side, joint.y + 0.07, 0.1 * side, 0.07),
			Vector4(mid.x, mid.y, mid.z, 0.058), Vector4(tip.x + 0.01 * side, tip.y - 0.2, tip.z, 0.049), Vector4(tip.x, tip.y, tip.z, 0.053)], M["sling"])
		var cap := _cyl(self, 0.05, 0.062, 0.055, M["bronze"], tip + Vector3(0, 0.015, 0))
		cap.rotation = Vector3(0.1 * side, 0, 0)
		_ball(self, 0.05, M["bronze"], tip + Vector3(0, 0.045, 0))
		for k in 3:                                           # the band is tied on here
			_torus(self, 0.04, 0.066, M["cord"], tip + Vector3(0, -0.035 - k * 0.022, 0))
		bands.append(_rod(self, tip, s, 0.02, M["rubber"]))
	pouch = _make_pouch()
	add_child(pouch)

const POUCH_END := 0.23       # where the bands are tied to the leather, left and right of the bead

## Leather cup that holds the bead from behind. Local +x points to the player, the bead sits at 0.
func _make_pouch() -> Node3D:
	var n := Node3D.new()
	var R := R_BEAD + 0.014
	var at := func(t: float, v: float, out: float) -> Vector3:
		# t: -1 left tie, 1 right tie. v: -1 bottom, 1 top edge
		var a := clampf(absf(t) / 0.62, 0.0, 1.0)
		var w := smoothstep(0.62, 1.0, absf(t))
		var ang := a * 1.25
		var h := lerpf(0.118, 0.085, a * a) * (1.0 - w) + 0.03 * w
		var y := v * h
		var round_ := sqrt(maxf(0.0, (R + out) * (R + out) - y * y * 0.85))      # follows the ball up and down too
		var p := Vector3(cos(ang) * round_, y, sin(ang) * round_)
		p = p.lerp(Vector3(-0.045 + out, y, POUCH_END), w)
		p.z *= signf(t) if t != 0.0 else 0.0
		return p
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 40
	var rows := 8
	for i in cols + 1:
		for k in rows + 1:
			st.set_uv(Vector2(float(i) / cols, float(k) / rows))
			st.add_vertex(at.call(i * 2.0 / cols - 1.0, k * 2.0 / rows - 1.0, 0.0))
	for i in cols:
		for k in rows:
			var a := i * (rows + 1) + k
			for v in [a, a + rows + 1, a + 1, a + 1, a + rows + 1, a + rows + 2]:
				st.add_index(v)
	st.generate_normals()
	var hide := ShaderMaterial.new()
	hide.shader = load("res://leather.gdshader")
	hide.set_shader_parameter("noise", noise_tex)
	_mesh(n, st.commit(), hide)
	# rolled edge and a row of stitches
	for e in [-1.0, 1.0]:
		var rim := []
		for i in 21:
			var p: Vector3 = at.call(i * 0.1 - 1.0, e, 0.0)
			rim.append(Vector4(p.x, p.y, p.z, 0.0085))
		_branch(n, rim, M["hide_edge"], 0.0)
		for i in 23:
			var t := (i - 11) / 12.2
			_rod(n, at.call(t - 0.022, e * 0.8, 0.004), at.call(t + 0.022, e * 0.8, 0.004), 0.0035, M["stitch"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:                                  # the bands go through a bronze ring
		var ring := _torus(n, 0.018, 0.034, M["bronze"], Vector3(-0.045, 0, side * POUCH_END))
		ring.rotation.z = PI / 2
	var mark := _label(n, "铃", 0.1, Color("e0b060"), Vector3(R + 0.006, 0, 0), PI / 2)
	mark.shaded = true
	return n

func _make_bead() -> Node3D:
	var n := Node3D.new()
	_ball(n, R_BEAD, M["bronze"])
	for rot in [Vector3.ZERO, Vector3(PI / 2, 0, 0)]:
		var t := _torus(n, R_BEAD - 0.012, R_BEAD + 0.008, M["gold"])
		t.rotation = rot
	var l := OmniLight3D.new()           # a warm shimmer on everything the bead passes
	l.light_color = Color("ffcf8a")
	l.light_energy = 0.7
	l.omni_range = 1.8
	n.add_child(l)
	bead_light = l
	return n

# ------------------------------------------------------------------ build one round

func begin_level(L: Dictionary, idx: int, bare := false) -> void:
	if level_root != null:
		level_root.queue_free()
	level_root = Node3D.new()
	add_child(level_root)
	movers.clear()
	blocks.clear()
	coins.clear()
	drums.clear()
	trail_pts.clear()
	chimes.clear()
	after_shot = 0.0
	var look: Dictionary = LOOKS[idx % LOOKS.size()]
	var tex := _my_background(idx)
	var shown := Vector2(0.0, 1.0)                # which part of the picture is used, top to bottom
	if tex == null:
		tex = load(look["bg"])
	else:
		# the stage shows 1.73 : 1, so a taller picture loses a little at the top and bottom
		var part := minf(1.0, float(tex.get_width()) / tex.get_height() / 1.73)
		shown = Vector2((1.0 - part) * 0.5, (1.0 + part) * 0.5)
	var own: bool = not tex.resource_path.begins_with("res://")
	var mask_path := "res://art/mask%d.png" % (idx + 1)
	var masked: bool = not own and ResourceLoader.exists(mask_path)
	backdrop_mat.set_shader_parameter("pic", tex)
	backdrop_mat.set_shader_parameter("shown", shown)
	backdrop_mat.set_shader_parameter("has_mask", masked)
	if masked:
		backdrop_mat.set_shader_parameter("mask", load(mask_path))
	backdrop_mat.set_shader_parameter("cloud_speed", look["cloud"])
	backdrop_mat.set_shader_parameter("wave", look["wave"])
	backdrop_mat.set_shader_parameter("fire", 1.0 if idx == 2 else 0.0)
	backdrop_mat.set_shader_parameter("flash", 0.0)
	backdrop_mat.set_shader_parameter("dim", Vector3(look["dim"].r, look["dim"].g, look["dim"].b))
	haze_mat.set_shader_parameter("haze", look["haze"] * look["dim"])
	haze_mat.set_shader_parameter("drift", look["cloud"])
	haze_mat.set_shader_parameter("thick", look["fog_bank"])
	leaf_mat.albedo_color = look["leaf"]
	leaves.speed_scale = look["leaf_speed"]
	round_idx = idx
	bolt_in = 3.0
	bolt_t = 9.0
	sun_base = look["sun_e"]
	birds.clear()
	_weather(idx)
	sky_mat.panorama = tex
	env.ambient_light_energy = look["amb"]
	env.volumetric_fog_density = look["vol"]
	env.volumetric_fog_albedo = look["vcol"]
	env.tonemap_exposure = look["expo"]
	env.adjustment_saturation = look["sat"]
	_grade(GRADES[idx % GRADES.size()])
	sun.visible = look["sun_e"] > 0.0
	leaves.visible = look["leaf"].a > 0.0
	env.fog_light_color = look["fog"]
	env.background_color = look["fog"]
	sun.light_color = look["sun"]
	sun.light_energy = look["sun_e"]
	sun.rotation_degrees = look["dir"]
	roof_rect = L["roof"]
	var roof_look := {"tint": Color(0.5, 0.56, 0.66), "wet": 0.7}
	if idx == 3:
		roof_look = {"tint": Color(0.5, 0.56, 0.66), "top": 1.15, "top_col": Color(0.74, 0.80, 0.92)}
	elif idx == 0:
		roof_look = {"tint": Color(0.5, 0.56, 0.6), "top": 0.5, "top_col": Color(0.13, 0.17, 0.06), "wet": 0.3}
	M["tile"] = places.surf("dark_rock", 0.9, roof_look)
	places.build(idx, level_root)
	var plain: Environment = env.duplicate()        # the small side picture goes without the costly light
	plain.volumetric_fog_enabled = false
	plain.ssil_enabled = false
	plain.ssao_enabled = false
	side_cam.environment = plain
	if idx not in [0, 1]:
		_roof(L["roof"], float(look["lamp"]))
	if idx == 4:
		_end_wall((GROUND_Y - (L["roof"] as Rect2).end.y) * K)
	mood.begin(look, (GROUND_Y - (L["roof"] as Rect2).end.y) * K, idx, bare)
	for r in L["walls"]:
		_wall(r)

## Film-like colour: a curve for each colour channel, from the tint of the shadows to the tint of the light.
func _grade(g: Dictionary) -> void:
	for lv in range(7):                            # wide, soft halos around lamps: more of the bigger glow levels
		env.set_glow_level(lv, glow_plain[lv] if g.is_empty() else [0.0, 0.6, 0.8, 1.0, 0.9, 0.6, 0.3][lv])
	env.glow_bloom = 0.0 if g.is_empty() else 0.012
	if g.is_empty():
		env.adjustment_color_correction = null
		env.fog_density = 0.006
		return
	var sh: Color = g["shade"]
	var li: Color = g["light"]
	var c: float = g["curve"]
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	var mid := sh.lerp(li, 0.5)
	gr.colors = PackedColorArray([sh, sh.lerp(li, 0.25) - Color(c, c, c, 0), mid, sh.lerp(li, 0.75) + Color(c, c, c, 0), li])
	var t := GradientTexture1D.new()
	t.gradient = gr
	t.width = 256
	t.use_hdr = false
	env.adjustment_color_correction = t
	env.fog_density = g["fog_d"]

## One model for every wind chime of the game. Called by main.gd right after begin_level.
func add_chime(ch: Node2D) -> void:
	_hanger(ch)
	_chime(ch.cord, ch.position)
	if ch.travel != Vector2.ZERO:                 # the little wheel that runs on the rail
		var wheel := _torus(chime_node, 0.05, 0.1, M["chime_gold"], Vector3(0, 0.02, 0))
		wheel.rotation.z = PI / 2
	var ls := []
	for n in chime_node.get_children():
		if n is OmniLight3D:
			ls.append(n)
	chimes.append({"ch": ch, "node": chime_node, "bells": chime_bells, "tassel": tassel, "charm": charm, "halo": chime_halo, "off": chime_halo.position - chime_node.position, "lights": ls, "speed": 0.0})

## Middle of the bells as they are drawn right now, for the gold ring.
func bell_spot(ch: Node2D) -> Vector3:
	for c in chimes:
		if c["ch"] == ch:
			return (c["node"] as Node3D).to_global(Vector3(0, -(ch.cord + 40.0) * K, 0))
	return p3(ch.bell_center())

## What the chime hangs from when there is no roof above it.
func _hanger(ch: Node2D) -> void:
	var h := p3(ch.position)
	var reach: float = absf(ch.travel.x) * K
	if reach > 0.0:                               # this chime slides along a bronze rail
		_rod(level_root, h + Vector3(-reach - 0.35, 0.02, 0), h + Vector3(reach + 0.35, 0.02, 0), 0.045, M["bronze"])
		for s in [-1.0, 1.0]:
			var e := h + Vector3(s * (reach + 0.35), 0.02, 0)
			_ball(level_root, 0.1, M["chime_gold"], e)
			places.chain(e, e + Vector3(0, 11.0 - h.y, 0), 0.0)
	elif round_idx == 1:
		places.chain(h, h + Vector3(0, 11.0 - h.y, 0), 0.0)
	elif ch.position.x < roof_rect.position.x:
		var back := -0.85
		_rod(level_root, Vector3(h.x, -0.3, back), Vector3(h.x, h.y + 0.35, back), 0.085, M["dark"])
		_rod(level_root, Vector3(h.x, h.y + 0.04, back - 0.15), Vector3(h.x, h.y + 0.04, 0.45), 0.055, M["dark"])
		_rod(level_root, Vector3(h.x, h.y - 0.5, back), Vector3(h.x, h.y, -0.35), 0.035, M["dark"])
		_ball(level_root, 0.08, M["bronze"], Vector3(h.x, h.y + 0.04, 0.47))
		_ball(level_root, 0.1, M["bronze"], Vector3(h.x, h.y + 0.39, back))
		_cyl(level_root, 0.2, 0.3, 0.18, M["stone_lit"], Vector3(h.x, 0.09, back))

## Rain drop: two crossed strips, so it looks the same from the front and from the side.
func _cross_quad(w: float, l: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax in [Vector3(w * 0.5, 0, 0), Vector3(0, 0, w * 0.5)]:
		var up := Vector3(0, l * 0.5, 0)
		var q := [[-ax - up, Vector2(0, 1)], [ax - up, Vector2(1, 1)], [ax + up, Vector2(1, 0)], [-ax + up, Vector2(0, 0)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(0, 0, 1) if ax.x > 0.0 else Vector3(1, 0, 0))
			st.set_uv(q[i][1])
			st.add_vertex(q[i][0])
	return st.commit()

## A falling drop seen by a camera: a thin soft line, faint at the top, brightest near the bottom.
func _streak_tex() -> ImageTexture:
	var img := Image.create(8, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var v := float(y) / 63.0
		var along := smoothstep(0.0, 0.85, v) * (1.0 - smoothstep(0.9, 1.0, v))
		for x in 8:
			var d := (x - 3.5) / 3.5
			img.set_pixel(x, y, Color(1, 1, 1, along * exp(-d * d * 3.0)))
	return ImageTexture.create_from_image(img)

## The ring a drop makes on wet stone or planks.
func _ring_tex() -> ImageTexture:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 23.5
			var a := exp(-pow((d - 0.78) / 0.1, 2.0)) * (1.0 - smoothstep(0.95, 1.0, d))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _rain_mat(tex: Texture2D, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = Color(0.78, 0.86, 0.96, alpha)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA    # no giant drops right before the eye
	m.distance_fade_min_distance = 1.2
	m.distance_fade_max_distance = 3.5
	return m

## Each particle gets its own strength between a and b (or fades from a to b over its life).
func _fade_ramp(a: float, b: float) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, a))
	g.set_color(1, Color(1, 1, 1, b))
	return g

## Things that move in the distance: cranes, rain, sky lanterns.
func _weather(idx: int) -> void:
	if idx == 0:
		var white := _plain(Color("f4efe4"), 0.9)
		white.cull_mode = BaseMaterial3D.CULL_DISABLED
		for i in 7:
			var n := Node3D.new()
			level_root.add_child(n)
			_box(n, Vector3(0.5, 0.06, 0.06), white)
			var wings := []
			for side in [-1.0, 1.0]:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for v in [Vector3(0.16, 0, 0), Vector3(-0.14, 0, 0), Vector3(-0.1, 0, 0.62 * side)]:
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
				wings.append(_mesh(n, st.commit(), white))
			birds.append({"node": n, "wings": wings, "phase": i * 0.7, "slot": Vector3(-absf(i - 3.0) * 0.95, sin(i * 2.0) * 0.25, (i - 3.0) * 0.8)})
	elif idx == 2 or idx == 4:            # storm, or a soft evening drizzle
		var storm := idx == 2
		var slant := Vector3(-0.32 if storm else 0.06, -1, 0)
		# fine dense rain far and near, plus a few long streaks: thin, soft ends, each drop a little brighter or fainter
		for layer in [[1500 if storm else 650, 0.011, 0.55, 0.6, 1.25, 0.30 if storm else 0.2],
				[110 if storm else 45, 0.018, 1.0, 0.8, 1.4, 0.2 if storm else 0.13]]:
			var rain := CPUParticles3D.new()
			rain.mesh = _cross_quad(layer[1], layer[2])
			rain.material_override = _rain_mat(_streak_tex(), layer[5])
			rain.amount = layer[0]
			rain.lifetime = 0.85
			rain.preprocess = 1.0
			rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			rain.emission_box_extents = Vector3(14, 0.5, 7)
			rain.position = Vector3(9.0, 11.5, -1.5)
			rain.direction = slant
			rain.spread = 3.0
			rain.initial_velocity_min = 13.0
			rain.initial_velocity_max = 17.0
			rain.gravity = Vector3.ZERO
			rain.particle_flag_align_y = true
			rain.scale_amount_min = layer[3]
			rain.scale_amount_max = layer[4]
			rain.color_initial_ramp = _fade_ramp(0.25, 1.0)
			rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			level_root.add_child(rain)
		# little rings where the drops land on the floor
		var splash := CPUParticles3D.new()
		var flat := PlaneMesh.new()
		flat.size = Vector2(0.16, 0.16)
		splash.mesh = flat
		splash.material_override = _rain_mat(_ring_tex(), 0.5 if storm else 0.35)
		splash.amount = 320 if storm else 140
		splash.lifetime = 0.28
		splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		splash.emission_box_extents = Vector3(9.0, 0.0, 1.5 if storm else 2.6)
		splash.position = Vector3(4.0, 0.012, 0.0 if storm else 0.4)
		splash.gravity = Vector3.ZERO
		splash.initial_velocity_min = 0.0
		splash.initial_velocity_max = 0.0
		splash.scale_amount_min = 0.5
		splash.scale_amount_max = 1.3
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.25))
		grow.add_point(Vector2(1.0, 1.0))
		splash.scale_amount_curve = grow
		splash.color_ramp = _fade_ramp(1.0, 0.0)
		splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level_root.add_child(splash)
	elif idx == 3:
		var up := CPUParticles3D.new()
		var lantern := CylinderMesh.new()
		lantern.top_radius = 0.17
		lantern.bottom_radius = 0.12
		lantern.height = 0.4
		lantern.radial_segments = 8
		up.mesh = lantern
		var lm := _glow(Color("ffa648"), 1.3)
		lm.disable_fog = true
		up.material_override = lm
		up.amount = 26
		up.lifetime = 30.0
		up.preprocess = 30.0
		up.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		up.emission_box_extents = Vector3(13, 0.5, 3.5)
		up.position = Vector3(5.0, -2.0, -12.5)
		up.direction = Vector3(0.18, 1, 0)
		up.spread = 8.0
		up.initial_velocity_min = 0.3
		up.initial_velocity_max = 0.55
		up.gravity = Vector3.ZERO
		up.scale_amount_min = 0.6
		up.scale_amount_max = 1.1
		up.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level_root.add_child(up)

func _move_weather(dt: float) -> void:
	for b in birds:
		var w := fposmod(clock * 1.5, 46.0)
		var n: Node3D = b["node"]
		n.position = Vector3(-15.0 + w, 8.2 + sin(clock * 0.4) * 0.5, -13.0) + b["slot"]
		var flap: float = sin(clock * 5.0 + b["phase"]) * 0.55 * (0.45 + 0.55 * sin(clock * 0.9 + b["phase"] * 0.3)) + 0.12
		b["wings"][0].rotation.x = flap
		b["wings"][1].rotation.x = -flap
	if round_idx != 2:
		return
	bolt_in -= dt
	bolt_t += dt
	if bolt_in <= 0.0:
		bolt_in = randf_range(6.0, 12.0)
		bolt_t = 0.0
		if game.state == game.S.PLAY or game.state == game.S.INTRO:
			game.thunder()
	# two quick flickers, then a fading glow
	var f := exp(-bolt_t * 9.0) + 0.8 * exp(-absf(bolt_t - 0.22) * 16.0) if bolt_t < 1.5 else 0.0
	backdrop_mat.set_shader_parameter("flash", f * 0.8)
	sun.light_energy = sun_base + f * 1.6

## Own pictures: my_backgrounds/bg1.png ... bg4.png (or .jpg, .webp) replace the built-in ones.
func _my_background(idx: int) -> Texture2D:
	for dir in [ProjectSettings.globalize_path("res://"), OS.get_executable_path().get_base_dir()]:
		if dir == "":
			continue
		for ext in ["png", "jpg", "jpeg", "webp"]:
			var path: String = dir.path_join("my_backgrounds/bg%d.%s" % [idx + 1, ext])
			if FileAccess.file_exists(path):
				var img := Image.load_from_file(path)
				if img != null and not img.is_empty():
					img.generate_mipmaps()
					return ImageTexture.create_from_image(img)
	return null

func _wall(r: Rect2) -> void:
	var c := p3(r.get_center())
	var s := Vector3(r.size.x * K, r.size.y * K, DEPTH)
	if round_idx == 1:                            # carved stone tablet in the cave
		var rock: Material = places.surf("castle_wall_slates", 0.5, {"sat": 0.25, "tint": Color(0.8, 0.76, 0.72), "wet": 0.3})
		_box(level_root, s, rock, c)
		_box(level_root, Vector3(s.x + 0.3, 0.22, s.z + 0.3), rock, Vector3(c.x, 0.11, 0))
		_box(level_root, Vector3(s.x + 0.1, 0.12, s.z + 0.1), rock, c + Vector3(0, s.y * 0.5 - 0.05, 0))
		for side in [0.0, -PI / 2]:
			var at := c + (Vector3(0, 0, s.z * 0.5 + 0.02) if side == 0.0 else Vector3(-s.x * 0.5 - 0.02, 0, 0))
			for k in 2:
				var l: Label3D = _label(level_root, ["听", "心"][k], 0.5, Color("d8a24e"), at + Vector3(0, 0.45 - k * 0.75, 0), side)
				l.font = mood.brush
		return
	if round_idx == 0:                            # mountain gate: old carved stone, like the path wall and the lions
		_gate_stone(c, s)
		return
	var rnd := RandomNumberGenerator.new()
	rnd.seed = int(r.position.x)
	var old: Material = places.surf("weathered_planks", 0.7, {"tint": Color(0.46, 0.36, 0.28), "wet": 0.35, "bump": 1.3})
	if s.y > s.x * 1.5:
		# standing wall: old timbers side by side, held by iron straps. The cut tops show the year rings
		var n := 3
		var w := s.z / n
		for k in n:
			var top := rnd.randf_range(0.0, 0.035) if k != 1 else 0.0
			_box(level_root, Vector3(s.x - rnd.randf_range(0.0, 0.03), s.y - top, w - 0.012), old, Vector3(c.x, (s.y - top) * 0.5 + c.y - s.y * 0.5, (k - 1) * w))
		_box(level_root, Vector3(s.x - 0.07, s.y - 0.08, s.z - 0.05), M["iron"], c + Vector3(0, -0.03, 0))     # dark gaps
		_box(level_root, Vector3(s.x + 0.12, 0.2, s.z + 0.12), M["dark_h"], Vector3(c.x, 0.1, 0))
		for h in [0.2, 0.8]:
			var y: float = c.y + s.y * (h - 0.5)
			_box(level_root, Vector3(s.x + 0.018, 0.1, s.z + 0.018), M["iron"], Vector3(c.x, y, 0))
			for k in 6:
				_ball(level_root, 0.018, M["bronze"], Vector3(c.x - s.x * 0.5 - 0.01, y, (k - 2.5) * w * 0.5))
			for k in [-0.3, 0.3]:
				_ball(level_root, 0.018, M["bronze"], Vector3(c.x + s.x * k, y, s.z * 0.5 + 0.01))
	else:
		# chest of thick boards; at the corners the boards reach through each other, so the cut ends show
		var rows := maxi(2, roundi(s.y / 0.2))
		var h := s.y / rows
		var th := 0.07
		_box(level_root, s - Vector3(0.08, 0.04, 0.08), M["iron"], c)
		for k in rows:
			var y := c.y - s.y * 0.5 + h * (k + 0.5)
			var long := k % 2 == 0
			for e in [-1.0, 1.0]:
				var tiny := rnd.randf_range(0.0, 0.008)
				_box(level_root, Vector3(s.x - (0.0 if long else th * 2.0), h - 0.012, th), old, Vector3(c.x, y, e * (s.z * 0.5 - th * 0.5 - tiny)))
				_box(level_root, Vector3(th, h - 0.012, s.z - (th * 2.0 if long else 0.0)), old, Vector3(c.x + e * (s.x * 0.5 - th * 0.5 - tiny), y, 0))
		for k in 3:                                           # lid
			_box(level_root, Vector3(s.x + 0.05, 0.05, (s.z + 0.05) / 3.0 - 0.008), old, Vector3(c.x, c.y + s.y * 0.5 - 0.02, (k - 1) * (s.z + 0.05) / 3.0))
		for sx in [-1.0, 1.0]:                                # iron straps over the lid and down the front
			_box(level_root, Vector3(0.07, s.y * 0.75, 0.012), M["iron"], c + Vector3(sx * s.x * 0.3, s.y * 0.12, s.z * 0.5 + 0.03))
			_box(level_root, Vector3(0.07, 0.012, s.z + 0.07), M["iron"], c + Vector3(sx * s.x * 0.3, s.y * 0.5 + 0.008, 0))
			for k in 3:
				_ball(level_root, 0.016, M["bronze"], c + Vector3(sx * s.x * 0.3, s.y * (0.4 - k * 0.28), s.z * 0.5 + 0.036))
		var lock := _cyl(level_root, 0.11, 0.11, 0.03, M["bronze"], c + Vector3(0, s.y * 0.2, s.z * 0.5 + 0.02))
		lock.rotation.x = PI / 2
		_box(level_root, Vector3(0.07, 0.14, 0.05), M["gold"], c + Vector3(0, s.y * 0.13, s.z * 0.5 + 0.04))

## Mountain gate: a tall one becomes a carved stone pillar, a low one a stone offering altar. Moss on top, like the path.
func _gate_stone(c: Vector3, s: Vector3) -> void:
	var moss := Color(0.085, 0.10, 0.045)
	var rough: Material = places.surf("worn_mossy_plasterwall", 0.9, {"sat": 0.55, "tint": Color(0.66, 0.66, 0.62), "top": 0.5, "top_col": moss, "wet": 0.3, "bump": 1.4})
	var cut: Material = places.surf("worn_mossy_plasterwall", 0.6, {"sat": 0.45, "tint": Color(0.52, 0.52, 0.5), "top": 0.4, "top_col": moss, "wet": 0.25, "bump": 1.2})
	var deep: Material = places.surf("worn_mossy_plasterwall", 0.6, {"sat": 0.3, "tint": Color(0.3, 0.3, 0.29), "wet": 0.2})
	var gold := Color("d8a24e")
	var low := c.y - s.y * 0.5
	if s.y > s.x * 1.5:
		# pillar: two square steps, an eight-sided shaft with carved rings, a lotus top, gold words on two sides
		_box(level_root, Vector3(0.8, 0.2, 0.8), cut, Vector3(c.x, low + 0.1, 0))
		_box(level_root, Vector3(0.62, 0.2, 0.62), rough, Vector3(c.x, low + 0.3, 0))
		var top := 0.5
		var h := s.y - 0.4 - top
		var shaft := _cyl(level_root, 0.2, 0.23, h, rough, Vector3(c.x, low + 0.4 + h * 0.5, 0))
		(shaft.mesh as CylinderMesh).radial_segments = 8
		for y in [low + 0.52, low + 0.4 + h - 0.12, low + 0.4 + h * 0.62]:
			var ring := _cyl(level_root, 0.25, 0.25, 0.08, cut, Vector3(c.x, y, 0))
			(ring.mesh as CylinderMesh).radial_segments = 8
		var y0 := low + 0.4 + h
		_box(level_root, Vector3(0.54, 0.09, 0.54), cut, Vector3(c.x, y0 + 0.045, 0))
		var lotus := [Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.28, 0.05), Vector2(0.25, 0.12), Vector2(0.16, 0.17),
				Vector2(0.19, 0.23), Vector2(0.14, 0.31), Vector2(0.07, 0.36), Vector2(0.025, 0.41), Vector2(0.0, 0.43)]
		_mesh(level_root, _lathe(lotus, 16), rough, Vector3(c.x, y0 + 0.08, 0))
		# carved panel with the words 听风, on the side the camera sees and on the side the slingshot sees
		var ph := minf(1.3, h * 0.45)
		var py := low + 0.4 + h * 0.36
		for side in [0.0, -PI / 2]:
			var out := Vector3(0, 0, 1) if side == 0.0 else Vector3(-1, 0, 0)
			var panel := _box(level_root, Vector3(0.22, ph, 0.02), deep, Vector3(c.x, py, 0) + out * 0.2)
			panel.rotation.y = side
			for k in 2:
				var l: Label3D = _label(level_root, ["听", "风"][k], 0.26, gold, Vector3(c.x, py + ph * (0.22 - k * 0.44), 0) + out * 0.215, side)
				l.font = mood.brush
		return
	# altar: a plinth, a body with a sunken carved panel, a thick mossy top, an incense burner at the back
	_box(level_root, Vector3(s.x + 0.12, 0.14, s.z + 0.12), cut, Vector3(c.x, low + 0.07, 0))
	_box(level_root, Vector3(s.x - 0.14, s.y - 0.28, s.z - 0.14), rough, Vector3(c.x, low + 0.14 + (s.y - 0.28) * 0.5, 0))
	for e in [-1.0, 1.0]:                                  # corner posts
		for z in [-1.0, 1.0]:
			_box(level_root, Vector3(0.12, s.y - 0.28, 0.12), cut, Vector3(c.x + e * (s.x * 0.5 - 0.1), low + 0.14 + (s.y - 0.28) * 0.5, z * (s.z * 0.5 - 0.1)))
	_box(level_root, Vector3(s.x - 0.5, s.y - 0.5, 0.03), deep, Vector3(c.x, c.y - 0.01, s.z * 0.5 - 0.075))
	var w: Label3D = _label(level_root, "风止心明", 0.22, gold, Vector3(c.x, c.y - 0.01, s.z * 0.5 - 0.05), 0.0)
	w.font = mood.brush
	_box(level_root, Vector3(s.x + 0.08, 0.14, s.z + 0.08), cut, Vector3(c.x, c.y + s.y * 0.5 - 0.07, 0))
	var bowl := [Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.15, 0.05), Vector2(0.17, 0.12), Vector2(0.15, 0.16), Vector2(0.13, 0.15), Vector2(0.0, 0.13)]
	var at := Vector3(c.x + s.x * 0.18, c.y + s.y * 0.5, -s.z * 0.3)
	_mesh(level_root, _lathe(bowl, 24), M["bronze"], at)
	for k in 3:                                           # three incense sticks with glowing tips
		var p := at + Vector3((k - 1) * 0.04, 0.13, (k % 2) * 0.03)
		_rod(level_root, p, p + Vector3(0.0, 0.26, 0.0), 0.005, M["dark"])
		_ball(level_root, 0.009, M["dot"], p + Vector3(0.0, 0.26, 0.0))

## Tiled roof that swings up at the corner. One wavy surface makes all the tile rows.
func _roof(r: Rect2, lamp: float) -> void:
	var x0 := r.position.x * K
	var x1 := 13.6
	var yb := (GROUND_Y - r.end.y) * K
	var yt := 7.4
	var zf := 1.55
	# the flat underside is what the bead can hit
	_box(level_root, Vector3(x1 - x0, 0.1, zf * 2.0), M["ceiling"], Vector3((x0 + x1) * 0.5, yb + 0.05, 0))
	for z in [-zf + 0.05, zf - 0.05]:
		_box(level_root, Vector3(x1 - x0, 0.22, 0.1), M["red"], Vector3((x0 + x1) * 0.5, yb + 0.11, z))
	_box(level_root, Vector3(0.1, 0.22, zf * 2.0), M["red"], Vector3(x0 + 0.05, yb + 0.11, 0))
	var x := x0 + 0.5
	while x < x1:
		_box(level_root, Vector3(0.07, 0.06, zf * 2.0 - 0.2), M["dark"], Vector3(x, yb - 0.0, 0))
		x += 0.5
	if yt - yb < 2.5:
		_tiles(x0, x1, yb + 0.2, yt, zf + 0.25)
		# gable end
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(x0 + 0.04, yb + 0.2, -zf), Vector3(x0 + 0.04, yt - 0.05, 0), Vector3(x0 + 0.04, yb + 0.2, zf)]:
			st.set_normal(Vector3.LEFT)
			st.add_vertex(v)
		_mesh(level_root, st.commit(), places.surf("weathered_planks", 0.55, {"tint": Color(0.42, 0.33, 0.27), "wet": 0.3}))
		for s in [-1.0, 1.0]:                      # old boards along the edge of the roof, and a king post
			_rod(level_root, Vector3(x0 - 0.02, yb + 0.24, s * zf), Vector3(x0 - 0.02, yt - 0.06, 0), 0.07, M["dark"])
		_box(level_root, Vector3(0.1, yt - yb - 0.3, 0.16), M["dark"], Vector3(x0, (yt + yb) * 0.5, 0))
	else:
		# tall: a two-storey pavilion with lit lattice windows
		_tiles(x0, x1, yb + 0.2, yb + 0.75, zf + 0.25)
		var bx0 := x0 + 0.12
		var h := yt - yb
		_box(level_root, Vector3(x1 - bx0, h, 2.3), M["plaster"], Vector3((bx0 + x1) * 0.5, yb + h * 0.5 + 0.1, 0))
		var wy := yb + 1.75
		var wx := bx0 + 0.85
		while wx < 12.9:
			_window(Vector3(wx, wy, 1.16), 0.0)
			_window(Vector3(wx, wy + 1.75, 1.16), 0.0)
			_box(level_root, Vector3(0.12, h, 0.1), M["red"], Vector3(wx - 0.7, yb + h * 0.5 + 0.1, 1.17))
			wx += 1.4
		for k in 2:
			_window(Vector3(bx0 - 0.01, wy + k * 1.75, 0), -PI / 2)
		var glow := OmniLight3D.new()
		glow.light_color = Color("ffbf7a")
		glow.light_energy = lamp * 0.7
		glow.omni_range = 5.0
		glow.position = Vector3(x0 - 0.9, yb + 1.2, 2.0)
		level_root.add_child(glow)
	# pillars at the far right carry the roof, out of the bead's way
	for z in [-1.35, 1.35]:
		_cyl(level_root, 0.12, 0.13, yb, places.surf("weathered_planks", 0.8, {"tint": Color(0.75, 0.20, 0.14), "wet": 0.35}), Vector3(12.62, yb * 0.5, z))
		_cyl(level_root, 0.17, 0.22, 0.2, M["stone_lit"], Vector3(12.62, 0.1, z))
	# paper lantern near the pillar, away from the bead's path
	_paper_lantern(Vector3(12.2, yb, 1.2), lamp)

func _window(p: Vector3, rot: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = rot
	level_root.add_child(n)
	_box(n, Vector3(1.0, 1.3, 0.03), M["window"])
	for k in 5:
		_box(n, Vector3(0.035, 1.3, 0.05), M["dark"], Vector3(-0.4 + k * 0.2, 0, 0.01))
	for k in 6:
		_box(n, Vector3(1.0, 0.035, 0.05), M["dark_h"], Vector3(0, -0.55 + k * 0.22, 0.01))
	for s in [-1.0, 1.0]:
		_box(n, Vector3(0.09, 1.42, 0.09), M["red"], Vector3(s * 0.52, 0, 0.02))
		_box(n, Vector3(1.12, 0.09, 0.09), M["red"], Vector3(0, s * 0.67, 0.02))

func _tiles(x0: float, x1: float, y0: float, y1: float, zf: float, parent: Node3D = null, zc := 0.0) -> void:
	if parent == null:
		parent = level_root
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out := 0.42       # how far the corner swings out past the wall
	var pitch := 0.2
	var nx := int((x1 - x0 + out) / pitch * 8.0)
	var nz := 12
	for side in [1.0, -1.0]:
		var base := 0 if side > 0.0 else (nx + 1) * (nz + 1)
		for i in nx + 1:
			var x := x0 - out + (x1 - x0 + out) * i / nx
			var wave := absf(sin(x / pitch * PI))
			var lift := pow(clampf(1.0 - (x - x0 + out) / 1.5, 0.0, 1.0), 2.2) * 0.42
			for j in nz + 1:
				var t := float(j) / nz                    # 0 = eave, 1 = ridge
				var y := y0 + (y1 - y0) * pow(t, 1.35) + lift * (1.0 - t * 0.6) + wave * 0.055
				st.set_smooth_group(0)
				st.add_vertex(Vector3(x, y, side * zf * (1.0 - t)))
		for i in nx:
			for j in nz:
				var q := base + i * (nz + 1) + j
				var order := [q, q + 1, q + nz + 1, q + 1, q + nz + 2, q + nz + 1]
				if side > 0.0:
					order.reverse()
				for v in order:
					st.add_index(v)
	st.generate_normals()
	_mesh(parent, st.commit(), M["tile"], Vector3(0, 0, zc))
	# round tile ends along the front eave, and the ridge beam
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var disc := CylinderMesh.new()
	disc.top_radius = 0.075
	disc.bottom_radius = 0.075
	disc.height = 0.04
	disc.radial_segments = 14
	mm.mesh = disc
	var cnt := int((x1 - x0 + out) / pitch)
	mm.instance_count = cnt
	for i in cnt:
		var x := (ceilf((x0 - out) / pitch) + i + 0.5) * pitch
		var lift := pow(clampf(1.0 - (x - x0 + out) / 1.5, 0.0, 1.0), 2.2) * 0.42
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y0 + lift + 0.015, zf + 0.01)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = M["tile_end"]
	mi.position.z = zc
	parent.add_child(mi)
	if y1 - y0 > 0.8:
		_box(parent, Vector3(x1 - x0 + 0.1, 0.2, 0.2), M["tile_end"], Vector3((x0 + x1) * 0.5, y1 + 0.08, zc))

func _paper_lantern(p: Vector3, lamp: float, parent: Node3D = null) -> void:
	var n := Node3D.new()
	n.position = p
	(parent if parent != null else level_root).add_child(n)
	_rod(n, Vector3.ZERO, Vector3(0, -0.35, 0), 0.012, M["cord"])
	var body := _ball(n, 0.24, M["paper"], Vector3(0, -0.58, 0))
	body.scale = Vector3(1, 0.95, 1)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(n, 0.1, 0.1, 0.05, M["dark"], Vector3(0, -0.35, 0))
	_cyl(n, 0.1, 0.1, 0.05, M["dark"], Vector3(0, -0.81, 0))
	_rod(n, Vector3(0, -0.83, 0), Vector3(0, -1.1, 0), 0.02, M["cord"])
	if lamp <= 0.0:
		return
	var l := OmniLight3D.new()
	l.light_color = Color("ffb468")
	l.light_energy = lamp
	l.omni_range = 4.0
	l.position = Vector3(0, -0.6, 0.35)
	n.add_child(l)

## The right edge of the stage: a garden wall with a round moon window.
func _end_wall(top: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2(0.0, minf(3.1, top - 1.5))     # window centre (z, y)
	var rad := 1.25
	var lo := Vector2(-3.3, 0.0)
	var hi := Vector2(1.5, minf(6.0, top))
	var seg := 64
	for i in seg:
		var q := []
		for k in 2:
			var a := TAU * (i + k) / seg
			var d := Vector2(cos(a), sin(a))
			var tx := ((hi.x - c.x) if d.x > 0 else (c.x - lo.x)) / maxf(absf(d.x), 0.0001)
			var ty := ((hi.y - c.y) if d.y > 0 else (c.y - lo.y)) / maxf(absf(d.y), 0.0001)
			q.append([c + d * rad, c + d * minf(tx, ty)])
		for v in [q[0][0], q[0][1], q[1][0], q[1][0], q[0][1], q[1][1]]:
			st.set_normal(Vector3.LEFT)
			st.add_vertex(Vector3(12.8, v.y, v.x))
	var m: Material = places.surf("worn_mossy_plasterwall", 0.32, {"tint": Color(0.85, 0.78, 0.70), "sat": 0.8, "wet": 0.35, "glow": Color(0.10, 0.09, 0.08)})
	_mesh(level_root, st.commit(), m)
	var ring := _torus(level_root, rad - 0.05, rad + 0.09, M["dark"], Vector3(12.8, c.y, c.x))
	ring.rotation.z = PI / 2
	for k in [-0.5, 0.0, 0.5]:
		var half := sqrt(rad * rad - k * k)
		_rod(level_root, Vector3(12.8, c.y - half, k), Vector3(12.8, c.y + half, k), 0.025, M["dark"])
		_rod(level_root, Vector3(12.8, c.y + k, -half), Vector3(12.8, c.y + k, half), 0.025, M["dark"])
	_box(level_root, Vector3(0.24, 0.5, 4.9), M["stone_lit"], Vector3(12.92, 0.25, -0.9))

func add_coin(body: Node2D, r: float) -> void:
	var n := Node3D.new()
	n.position = p3(body.position)
	level_root.add_child(n)
	var R := r * K
	var h := R * 0.3
	var th := 0.16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 48
	for i in seg:
		var o := []
		var s := []
		for k in 2:
			var a := TAU * (i + k) / seg
			var d := Vector2(cos(a), sin(a))
			o.append(d * R)
			s.append(d * h / maxf(absf(d.x), absf(d.y)))
		for side in [1.0, -1.0]:
			for v in [s[0], o[1], o[0], s[0], s[1], o[1]]:
				st.set_normal(Vector3(0, 0, side))
				st.add_vertex(Vector3(v.x, v.y, side * th * 0.5))
		for e in [[o, 1.0], [s, -1.0]]:
			var nn: Vector2 = (e[0][0] + e[0][1]).normalized() * e[1]
			for v in [[0, 1], [1, 1], [0, -1], [1, 1], [1, -1], [0, -1]]:
				st.set_normal(Vector3(nn.x, nn.y, 0))
				st.add_vertex(Vector3(e[0][v[0]].x, e[0][v[0]].y, v[1] * th * 0.5))
	_mesh(n, st.commit(), M["bronze"])
	var rim := _torus(n, R - 0.045, R + 0.004, M["gold"])
	rim.rotation.x = PI / 2
	rim.scale = Vector3(1, 4.2, 1)
	for a in 4:
		var bar := _box(n, Vector3(h * 2.0 + 0.04, 0.035, th + 0.05), M["gold"])
		bar.position = Vector3(0, h, 0).rotated(Vector3.BACK, a * PI / 2)
		bar.rotation.z = a * PI / 2
	var words := ["器", "语", "无", "声"]
	var at := [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]
	for k in 4:
		_label(n, words[k], R * 0.42, Color("fff0cc"), Vector3(at[k].x * R * 0.6, at[k].y * R * 0.6, th * 0.5 + 0.01))
	_rod(level_root, Vector3(n.position.x, 0, -0.16), n.position + Vector3(0, -R * 0.4, -0.16), 0.022, M["dark"])
	coins.append({"body": body, "node": n, "wob": 0.0})

func coin_hit(body: Node) -> void:
	for c in coins:
		if c["body"] == body:
			c["wob"] = 1.0

func add_mover(body: Node2D, size: Vector2, travel: Vector2) -> void:
	var n := Node3D.new()
	level_root.add_child(n)
	var s := Vector3(size.x * K, size.y * K, DEPTH + 0.2)
	if s.x > s.y:
		# sliding shelf
		_box(n, s, M["wood_h"])
		_box(n, Vector3(s.x + 0.04, s.y * 0.5, s.z + 0.06), M["dark_h"])
		var y := p3(body.position).y
		_rod(level_root, Vector3(p3(body.position - travel).x - s.x * 0.5, y, -0.7), Vector3(p3(body.position + travel).x + s.x * 0.5, y, -0.7), 0.03, M["bronze"])
	else:
		# paper screen: glowing paper in a lattice frame
		_box(n, Vector3(s.x * 0.45, s.y - 0.06, s.z - 0.06), M["lit_paper"])
		for e in [-1.0, 1.0]:
			_box(n, Vector3(s.x, s.y, 0.07), M["dark"], Vector3(0, 0, e * (s.z * 0.5 - 0.035)))
			_box(n, Vector3(s.x, 0.07, s.z), M["dark_h"], Vector3(0, e * (s.y * 0.5 - 0.035), 0))
		for k in range(1, 4):
			_box(n, Vector3(s.x * 0.6, s.y - 0.05, 0.028), M["dark"], Vector3(0, 0, -s.z * 0.5 + s.z * k / 4.0))
		var rows := maxi(3, int(s.y / 0.28))
		for k in range(1, rows):
			_box(n, Vector3(s.x * 0.6, 0.028, s.z - 0.05), M["dark_h"], Vector3(0, -s.y * 0.5 + s.y * k / rows, 0))
		var c := p3(body.position)
		var reach := absf(travel.y) * K + s.y * 0.5
		_rod(level_root, Vector3(c.x, c.y - reach, -s.z * 0.5 - 0.06), Vector3(c.x, c.y + reach, -s.z * 0.5 - 0.06), 0.028, M["bronze"])
	movers.append({"body": body, "node": n})

## Windmill: red wooden arms with paper sails on a post that stands behind the bead's path.
func add_spinner(body: Node2D, r: float) -> void:
	var n := Node3D.new()
	level_root.add_child(n)
	var R := r * K
	for a in 4:
		var arm := Node3D.new()
		arm.rotation.z = a * PI / 2
		n.add_child(arm)
		_box(arm, Vector3(R, 0.18, 0.16), M["red"], Vector3(R * 0.5, 0, 0))
		# the sail is as thin as the arm in the bead's plane, but deep front to back
		_box(arm, Vector3(R * 0.68, 0.05, DEPTH), M["lit_paper"], Vector3(R * 0.62, 0, 0))
		for z in [-1.0, 1.0]:
			_box(arm, Vector3(R * 0.7, 0.16, 0.05), M["dark_h"], Vector3(R * 0.62, 0, z * DEPTH * 0.5))
		for k in 4:
			_box(arm, Vector3(0.04, 0.15, DEPTH), M["dark"], Vector3(R * (0.3 + k * 0.223), 0, 0))
	for z in [-1.0, 1.0]:
		var cap := _cyl(n, 0.17, 0.2, 0.1, M["bronze"], Vector3(0, 0, z * 0.14))
		cap.rotation.x = PI / 2
	_ball(n, 0.1, M["gold"], Vector3(0, 0, 0.2))
	var c := p3(body.position)
	_rod(level_root, Vector3(c.x, c.y, -0.75), c, 0.07, M["bronze"])
	_rod(level_root, Vector3(c.x, 0, -0.75), Vector3(c.x, c.y + 0.25, -0.75), 0.09, M["dark"])
	for side in [-1.0, 1.0]:
		_rod(level_root, Vector3(c.x + side * 0.7, 0, -0.95), Vector3(c.x, c.y * 0.62, -0.78), 0.055, M["dark"])
	_cyl(level_root, 0.24, 0.34, 0.18, M["stone_lit"], Vector3(c.x, 0.09, -0.75))
	movers.append({"body": body, "node": n})

## Shop sign on two ropes. It hangs from an arm on a post that stands behind the bead's path.
func add_sign(body: Node2D, rope: float, size: Vector2, word: String) -> void:
	var n := Node3D.new()
	level_root.add_child(n)
	var top := -rope * K
	var s := Vector3(size.x * K, size.y * K, DEPTH)
	var mid := Vector3(0, top - s.y * 0.5, 0)
	_box(n, Vector3(s.x * 0.6, s.y - 0.08, s.z - 0.08), M["dark"], mid)
	for e in [-1.0, 1.0]:
		_box(n, Vector3(s.x, s.y, 0.08), M["red"], mid + Vector3(0, 0, e * (s.z * 0.5 - 0.04)))
		_box(n, Vector3(s.x, 0.09, s.z), M["red"], mid + Vector3(0, e * (s.y * 0.5 - 0.045), 0))
		_rod(n, Vector3(0, 0, e * 0.34), Vector3(0, top, e * 0.34), 0.014, M["rope"])
		_torus(n, 0.02, 0.04, M["bronze"], Vector3(0, top + 0.02, e * 0.34)).rotation.x = PI / 2
		for c in [-1.0, 1.0]:
			_ball(n, 0.035, M["gold"], mid + Vector3(-s.x * 0.5, c * (s.y * 0.5 - 0.045), e * (s.z * 0.5 - 0.045)))
		_label(n, word, 0.66, Color("ffd98c"), mid + Vector3(e * (s.x * 0.3 + 0.008), 0, 0), e * PI / 2).shaded = false
	var c3 := p3(body.position)
	var l := OmniLight3D.new()                   # lamp light on the front of the board
	l.light_color = Color("ffc27a")
	l.light_energy = 1.0
	l.omni_range = 2.4
	l.position = c3 + Vector3(-1.1, -1.0, 0.5)
	level_root.add_child(l)
	var back := -0.85
	_rod(level_root, Vector3(c3.x, 0, back), Vector3(c3.x, c3.y + 0.3, back), 0.085, M["dark"])
	_rod(level_root, Vector3(c3.x, c3.y, back - 0.1), Vector3(c3.x, c3.y, 0.5), 0.055, M["dark"])
	_rod(level_root, Vector3(c3.x, c3.y - 0.55, back), Vector3(c3.x, c3.y, -0.4), 0.035, M["dark"])
	_ball(level_root, 0.075, M["bronze"], Vector3(c3.x, c3.y, 0.52))
	_ball(level_root, 0.1, M["bronze"], Vector3(c3.x, c3.y + 0.34, back))
	_cyl(level_root, 0.2, 0.3, 0.18, M["stone_lit"], Vector3(c3.x, 0.09, back))
	movers.append({"body": body, "node": n})

var drums: Array = []       # [{body, node, hit}]

## Big red drum, standing on a stone foot, the skin looks up.
func add_drum(body: Node2D, r: Rect2) -> void:
	var n := Node3D.new()
	n.position = Vector3(r.get_center().x * K, 0, 0)
	level_root.add_child(n)
	var R := r.size.x * K * 0.5
	var h := r.size.y * K
	_cyl(n, R * 1.02, R * 1.1, 0.13, M["stone_lit"], Vector3(0, 0.065, 0))
	var lack := _plain(Color("7a1c14"), 0.38)
	var prof := []
	for i in 13:
		var t := i / 12.0
		prof.append(Vector2(R * (0.93 + 0.07 * sin(t * PI)), h - 0.02 - (h - 0.12) * t))
	_mesh(n, _lathe(prof, 48), lack)
	var skin := Node3D.new()
	skin.position.y = h
	n.add_child(skin)
	var hide := _plain(Color("b89a68"), 0.85)
	_cyl(skin, R * 0.94, R * 0.95, 0.07, hide, Vector3(0, -0.035, 0))
	for q in [[0.42, 0.45], [0.78, 0.8]]:
		_torus(skin, R * q[0], R * q[1], _plain(Color("a8321f"), 0.7), Vector3(0, -0.003, 0)).scale.y = 0.25
	var sign_ := _label(skin, "声", R * 0.62, Color("8e2117"), Vector3(0, 0.006, 0))
	sign_.rotation = Vector3(-PI / 2, -PI / 2, 0)       # reads upright for the player
	for y in [h - 0.13, 0.2]:
		for k in 28:
			var a := TAU * k / 28
			_ball(n, 0.022, M["gold"], Vector3(cos(a) * R * 0.955, y, sin(a) * R * 0.955)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for a in [0.0, PI / 2, PI, PI * 1.5]:            # rings to carry it
		var ring := _torus(n, 0.06, 0.085, M["bronze"], Vector3(cos(a) * (R + 0.02), h * 0.55, sin(a) * (R + 0.02)))
		ring.rotation = Vector3(0, -a, PI / 2)
	var l := OmniLight3D.new()
	l.light_color = Color("ffc890")
	l.light_energy = 0.5
	l.omni_range = 2.6
	l.position = Vector3(-0.9, h + 0.8, 0.7)
	n.add_child(l)
	drums.append({"body": body, "node": skin, "hit": 0.0})

func drum_hit(body: Node) -> void:
	for d in drums:
		if d["body"] == body:
			d["hit"] = 1.0

func add_block(body: Node2D, size: Vector2) -> void:
	var n := Node3D.new()
	level_root.add_child(n)
	var s := Vector3(size.x * K - 0.008, size.y * K - 0.008, DEPTH - 0.1)
	_box(n, s, M["paper"])
	for e in [-1.0, 1.0]:
		_box(n, Vector3(s.x + 0.004, 0.07, s.z + 0.02), M["red"], Vector3(0, e * (s.y * 0.5 - 0.085), 0))
	# boxes are listed bottom to top; words read top to bottom, column by column
	var i := blocks.size()
	var word := BOX_WORDS[(i / 4 * 4 + 3 - i % 4) % BOX_WORDS.length()]
	var ink := Color("3a2a22")
	_box(n, Vector3(0.2, 0.36, 0.012), M["window"], Vector3(0, 0, s.z * 0.5))
	_label(n, word, 0.2, ink, Vector3(0, 0, s.z * 0.5 + 0.015))
	_label(n, word, 0.36, ink, Vector3(-s.x * 0.5 - 0.012, 0, 0), -PI / 2)
	blocks.append({"body": body, "node": n})

# ------------------------------------------------------------------ the wind chime

## Cast bronze shape. Points: Vector3(radius, height, v): v 0 to 1 runs down the outside, above 1 is the inside.
## The lip can be wavy, like old temple bells.
func _cast(points: Array, mat: Material, seg := 64, waves := 0, wave_h := 0.0) -> MeshInstance3D:
	var key := str(points) + str(seg)
	if cast_cache.has(key):
		var old := MeshInstance3D.new()
		old.mesh = cast_cache[key]
		old.material_override = mat
		return old
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	for i in n:
		var p: Vector3 = points[i]
		var lip := smoothstep(0.72, 1.0, p.z) * (1.0 - smoothstep(1.02, 1.3, p.z))
		for k in seg + 1:
			var a := TAU * k / seg
			var dip := (0.5 + 0.5 * cos(a * waves)) * wave_h * lip if waves > 0 else 0.0
			st.set_uv(Vector2(float(k) / seg, p.z))
			st.add_vertex(Vector3(cos(a) * p.x, p.y + dip, sin(a) * p.x))
	for i in n - 1:
		for k in seg:
			var q := i * (seg + 1) + k
			for v in [q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1]:
				st.add_index(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	cast_cache[key] = mi.mesh
	mi.material_override = mat
	return mi

func _bell(scale_: float) -> Node3D:
	var n := Node3D.new()
	var body := _cast([Vector3(0.001, 0.0, 0.0), Vector3(0.022, -0.001, 0.03), Vector3(0.042, -0.006, 0.07), Vector3(0.057, -0.017, 0.11),
		Vector3(0.067, -0.034, 0.18), Vector3(0.073, -0.058, 0.28), Vector3(0.077, -0.085, 0.39), Vector3(0.081, -0.113, 0.51), Vector3(0.086, -0.14, 0.62),
		Vector3(0.093, -0.165, 0.73), Vector3(0.102, -0.188, 0.83), Vector3(0.113, -0.208, 0.92), Vector3(0.121, -0.22, 0.97), Vector3(0.1225, -0.226, 0.999),
		Vector3(0.118, -0.228, 1.01), Vector3(0.110, -0.222, 1.05), Vector3(0.094, -0.19, 1.4), Vector3(0.076, -0.12, 1.6), Vector3(0.06, -0.045, 1.8), Vector3(0.001, -0.02, 2.0)],
		M["cast_bell"], 64, 8, 0.02)
	n.add_child(body)
	# loop on top, and the clapper that really hangs inside
	_torus(n, 0.012, 0.024, M["chime_gold"], Vector3(0, 0.014, 0)).rotation.x = PI / 2
	var loop2 := _torus(n, 0.011, 0.021, M["chime_gold"], Vector3(0, 0.012, 0))
	loop2.rotation = Vector3(PI / 2, PI / 2, 0)
	_cyl(n, 0.03, 0.036, 0.012, M["chime_gold"], Vector3(0, -0.002, 0))
	var rib := _torus(n, 0.106, 0.113, M["chime_gold"], Vector3(0, -0.196, 0))
	(rib.mesh as TorusMesh).rings = 64
	for g in [loop2, rib]:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tongue := Node3D.new()
	tongue.position = Vector3(0, -0.03, 0)
	n.add_child(tongue)
	_cyl(tongue, 0.005, 0.005, 0.18, M["iron"], Vector3(0, -0.09, 0))
	_ball(tongue, 0.023, M["enamel_blue"], Vector3(0, -0.195, 0)).scale = Vector3(1, 1.2, 1)
	n.set_meta("tongue", tongue)
	n.scale = Vector3.ONE * scale_
	return n

## Dragon scales for the blue enamel: rows of overlapping half circles, light in the middle, darker to the edge.
func _scale_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var light := Color("8fb2f0")
	var deep := Color("1f4fc4")
	for y in 64:
		for x in 64:
			var col := deep
			for r: int in [y / 8 + 1, y / 8, y / 8 - 1]:
				var cx: float = (floorf((x + (r % 2) * 8) / 16.0) + 0.5) * 16.0 - (r % 2) * 8
				var d: float = Vector2(x - cx, y - r * 8.0).length() / 8.0
				if d <= 1.0:
					col = light.lerp(deep, smoothstep(0.1, 0.95, d))
					if d > 0.86:
						col = Color("c9dafc")              # thin light edge of each scale
					break
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## The keychain: glossy printed acrylic on the faces, clear blue-white on the cut edge.
func _dress_keychain(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var nm: String = m.resource_name if m != null else ""
			if nm == "M_acrylic_face" and m is StandardMaterial3D:
				var f := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				f.alpha_scissor_threshold = 0.5
				f.albedo_color = Color(0.62, 0.62, 0.62)       # the chime's own lamps are very close: keep the print from burning out
				f.roughness = 0.3
				f.metallic_specular = 0.35
				f.clearcoat_enabled = true
				f.clearcoat = 0.6
				f.clearcoat_roughness = 0.08
				f.cull_mode = BaseMaterial3D.CULL_BACK
				mi.set_surface_override_material(i, f)
			elif nm == "M_acrylic_edge":
				var e := StandardMaterial3D.new()
				e.albedo_color = Color(0.7, 0.8, 0.9, 0.5)
				e.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				e.roughness = 0.04
				e.metallic_specular = 0.9
				e.rim_enabled = true
				e.rim = 0.6
				e.emission_enabled = true
				e.emission = Color(0.7, 0.85, 1.0)
				e.emission_energy_multiplier = 0.04
				mi.set_surface_override_material(i, e)
	for k in n.get_children():
		_dress_keychain(k)

## Silk threads in one mesh: they fall from a knot and spread a little.
func _threads(parent: Node3D, count: int, long: float, wide: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 7
	for i in count:
		var a := rnd.randf() * TAU
		var out := sqrt(rnd.randf())
		var l := long * rnd.randf_range(0.9, 1.04)
		var tone := rnd.randf_range(0.55, 1.25)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.0034
		var last := []
		for k in 5:
			var t := k / 4.0
			var r := out * lerpf(0.02, wide, pow(t, 0.7)) + 0.006 * sin(t * 5.0 + i)
			var c := d * r + Vector3(0, -l * t, 0)
			var row := [c - side, c + side]
			if k > 0:
				for v in [last[0], last[1], row[0], row[0], last[1], row[1]]:
					st.set_color(Color(0.86, 0.3, 0.12).lerp(Color(1.0, 0.62, 0.42), (v.y / -l) * 0.8) * tone)
					st.set_normal((d + Vector3(0, 0.2, 0)).normalized())
					st.add_vertex(v)
			last = row
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.5
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.8
	_mesh(parent, st.commit(), m)

func _chime(cord: float, hook: Vector2) -> void:
	chime_bells = []
	chime_node = Node3D.new()
	chime_node.position = p3(hook)
	level_root.add_child(chime_node)
	var c := cord * K
	var ring := _torus(chime_node, 0.05, 0.078, M["iron"], Vector3(0, -0.07, 0))
	ring.rotation.x = PI / 2
	_rod(chime_node, Vector3(0, -0.14, 0), Vector3(0, -c + 0.1, 0), 0.016, M["rope"])
	for a in 4:                                              # the knot
		var lp := _torus(chime_node, 0.026, 0.05, M["enamel_flame"], Vector3(0, -c * 0.5, 0) + Vector3(0.05, 0, 0).rotated(Vector3.BACK, a * PI / 2 + PI / 4))
		lp.rotation.x = PI / 2
	_ball(chime_node, 0.034, M["enamel_blue"], Vector3(0, -c * 0.5, 0))
	var small := chime_node.get_child_count()
	# canopy: a cast bronze roof with lotus petals and a wavy rim
	var top := _cast([Vector3(0.001, 0.1, 0.0), Vector3(0.022, 0.096, 0.02), Vector3(0.038, 0.08, 0.04), Vector3(0.044, 0.062, 0.06), Vector3(0.036, 0.044, 0.08),
		Vector3(0.034, 0.034, 0.1), Vector3(0.06, 0.022, 0.14), Vector3(0.11, 0.008, 0.2), Vector3(0.17, -0.014, 0.3), Vector3(0.23, -0.039, 0.41), Vector3(0.29, -0.069, 0.52),
		Vector3(0.35, -0.103, 0.64), Vector3(0.40, -0.135, 0.75), Vector3(0.445, -0.163, 0.86), Vector3(0.48, -0.181, 0.95), Vector3(0.492, -0.188, 0.985), Vector3(0.494, -0.199, 0.999),
		Vector3(0.484, -0.204, 1.02), Vector3(0.42, -0.182, 1.4), Vector3(0.3, -0.112, 1.6), Vector3(0.0, -0.03, 2.0)], M["cast_top"], 96, 12, 0.026)
	top.position = Vector3(0, -c, 0)
	chime_node.add_child(top)
	_mesh(chime_node, _lathe([Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.062, 0.025), Vector2(0.05, 0.06), Vector2(0.026, 0.085), Vector2(0.0, 0.1)], 24), M["cast_top"], Vector3(0, -c + 0.085, 0))
	var curl := Vector3(0, -c + 0.27, 0)
	var last := Vector3(0, -c + 0.17, 0)
	for k in 22:
		var t := k / 21.0
		var a := -PI / 2 + t * TAU * 1.15
		var rr := lerpf(0.075, 0.022, t)
		var p := curl + Vector3(cos(a) * rr, sin(a) * rr, 0)
		_rod(chime_node, last, p, lerpf(0.016, 0.006, t), M["enamel_blue"])
		_ball(chime_node, lerpf(0.016, 0.006, t), M["enamel_blue"], p)
		last = p
	for k in 3:                                            # flame tip
		var tip := _cyl(chime_node, 0.0, 0.014 - k * 0.003, 0.06 - k * 0.012, M["enamel_flame"], last + Vector3(0.012 * (k - 1), 0.03, 0))
		tip.rotation.z = (k - 1) * 0.5
	for k in 12:
		var a := (k + 0.5) * TAU / 12.0
		var at := Vector3(cos(a) * 0.486, -c - 0.212, sin(a) * 0.486)
		_torus(chime_node, 0.004, 0.009, M["chime_gold"], at).rotation.x = PI / 2
		_rod(chime_node, at + Vector3(0, -0.006, 0), at + Vector3(0, -0.045, 0), 0.0025, M["chime_gold"])
		var drop := _ball(chime_node, 0.013, M["enamel_blue"] if k % 2 == 0 else M["enamel_flame"], at + Vector3(0, -0.058, 0))
		drop.scale = Vector3(1, 1.45, 1)
	for n in chime_node.get_children().slice(chime_node.get_child_count() - 48):      # too small to need shadows
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# one big bell in the middle, six around it, each on a little chain
	for i in 7:
		var off := Vector3.ZERO if i == 0 else Vector3(BELL_RING, 0, 0).rotated(Vector3.UP, (i - 1) * TAU / 6 + 0.3)
		var drop := 0.12 if i == 0 else (0.16 if i % 2 == 0 else 0.26)
		var pivot := Node3D.new()
		pivot.position = Vector3(off.x, -c - 0.15, off.z)
		chime_node.add_child(pivot)
		var links := roundi((drop + 0.01) / 0.034)
		for k in links:
			var link := _torus(pivot, 0.0085, 0.0165, M["iron"], Vector3(0, -(k + 0.5) * (drop + 0.01) / links, 0))
			link.rotation = Vector3(PI / 2, 0, 0) if k % 2 == 0 else Vector3(0, 0, PI / 2)
			link.scale = Vector3(1, 1, 1.25) if k % 2 == 0 else Vector3(1.25, 1, 1)
		var b := _bell(1.75 if i == 0 else 1.0)
		b.position.y = -drop - 0.02
		b.rotation.y = i * 1.3
		pivot.add_child(b)
		chime_bells.append({"n": pivot, "tongue": b.get_meta("tongue"), "x": off.x, "a": 0.0, "v": 0.0, "bx": 0.0, "bv": 0.0, "w": 24.0 + i * 2.3 - (6.0 if i == 0 else 0.0)})
	# plaque and tassel
	var py := -c - 0.85
	_rod(chime_node, Vector3(0, -c - 0.6, 0), Vector3(0, py + 0.02, 0), 0.009, M["rope"])
	_torus(chime_node, 0.012, 0.024, M["chime_gold"], Vector3(0, py + 0.012, 0)).rotation.x = PI / 2
	# PT UM keychain: the logo cut from acrylic (made in Blender: tools/keychain_blender.py), on a gold jump ring
	charm = Node3D.new()
	charm.position = Vector3(0, py - 0.012, 0)
	chime_node.add_child(charm)
	_torus(charm, 0.017, 0.023, M["chime_gold"], Vector3.ZERO).rotation.z = PI / 2
	var key: Node3D = load("res://models/keychain/pt_keychain.glb").instantiate()
	key.position = Vector3(0, -0.017, 0)
	charm.add_child(key)
	_dress_keychain(key)
	tassel = Node3D.new()
	tassel.position = Vector3(-0.016, -0.017 - 0.168, 0)          # under the lowest middle point of the charm
	charm.add_child(tassel)
	_rod(tassel, Vector3.ZERO, Vector3(0, -0.04, 0), 0.008, M["rope"])
	_ball(tassel, 0.027, M["enamel_blue"], Vector3(0, -0.05, 0))
	_cyl(tassel, 0.017, 0.026, 0.045, M["enamel_flame"], Vector3(0, -0.095, 0))
	_torus(tassel, 0.02, 0.029, M["chime_gold"], Vector3(0, -0.105, 0))
	var silk := Node3D.new()
	silk.position.y = -0.1
	tassel.add_child(silk)
	_threads(silk, 110, 0.34, 0.052)

	# 25 % bigger round its middle: as big as the zone that counts as a hit
	var big := Node3D.new()
	var mid := Vector3(0, -c - 0.4, 0)
	big.scale = Vector3.ONE * 1.25
	big.position = -0.25 * mid
	for n in chime_node.get_children().slice(small):
		n.reparent(big, false)
	chime_node.add_child(big)
	# its own warm light
	for p in [Vector3(-1.3, 0.2, 1.1), Vector3(-0.2, -1.0, 0.5)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffdfa0")
		l.light_energy = 1.1
		l.omni_range = 2.2
		l.position = mid + p
		chime_node.add_child(l)
	chime_halo = mood._halo(level_root, p3(hook) + mid + Vector3(0.5, 0, -0.5), Vector2(4.2, 4.2), Color("ffb04a"), 0.5, true)

# ------------------------------------------------------------------ sparks

func burst(p: Vector2, amount: int, speed: float, col := Color("ffd890")) -> void:
	var b := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.016
	m.height = 0.032
	m.radial_segments = 6
	m.rings = 3
	b.mesh = m
	b.material_override = _glow(col, 2.0)
	b.amount = amount
	b.lifetime = 1.1
	b.one_shot = true
	b.explosiveness = 0.96
	b.spread = 180.0
	b.initial_velocity_min = speed * 0.3
	b.initial_velocity_max = speed
	b.gravity = Vector3(0, -3.0, 0)
	b.damping_min = 0.8
	b.damping_max = 1.6
	b.scale_amount_min = 0.5
	b.scale_amount_max = 1.5
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = p3(p)
	level_root.add_child(b)
	b.emitting = true
	b.finished.connect(b.queue_free)

# ------------------------------------------------------------------ every frame

func _sync(n: Node3D, body: Node2D) -> void:
	n.position = p3(body.position)
	n.rotation.z = -body.rotation

## Every bell is a small pendulum of its own: it lags behind the swing, knocks, and settles.
func _swing_bells(c: Dictionary, delta: float) -> void:
	var ch: Node2D = c["ch"]
	var list: Array = c["bells"]
	var roof: float = -ch.angle                # 3D: positive = swings to the right
	var speed: float = -ch.ang_vel
	var dt := clampf(delta, 0.0, 0.05) / 4.0
	if dt <= 0.0:
		return
	var push: float = ch.struck
	ch.struck = 0.0
	var jerk: float = clampf((speed - float(c["speed"])) / (dt * 4.0), -30.0, 30.0) if push == 0.0 else 0.0
	var pull_: float = lerpf(c.get("pull", 0.0), jerk, 1.0 - exp(-14.0 * delta))     # smooth: uneven pictures must not shake the bells
	c["pull"] = pull_
	c["speed"] = speed
	for i in list.size():
		var b: Dictionary = list[i]
		if push != 0.0:
			# the bells on the side that was hit jump first, always in the direction of the shot
			var near := clampf(0.55 - b["x"] * signf(push) / BELL_RING * 0.45, 0.1, 1.0)
			b["v"] += push * 4.2 * near
			b["bv"] += randf_range(-2.2, 2.2) * absf(push)
		for k in 4:
			b["v"] += (-b["w"] * sin(b["a"]) - 1.5 * b["v"] - pull_ * 0.35 + sin(clock * 1.7 + i) * 0.25) * dt
			b["a"] = clampf(b["a"] + b["v"] * dt, -0.95, 0.95)
			b["bv"] += (-b["w"] * sin(b["bx"]) - 1.6 * b["bv"]) * dt
			b["bx"] = clampf(b["bx"] + b["bv"] * dt, -0.6, 0.6)
		b["n"].rotation = Vector3(b["bx"], 0, b["a"] - roof)
		b["tongue"].rotation = Vector3(clampf(-b["bv"] * 0.07, -0.3, 0.3), 0, clampf(-b["v"] * 0.09, -0.32, 0.32))
	c["tassel"].rotation.z = clampf(-roof * 0.8 - speed * 0.22, -1.0, 1.0) + sin(clock * 1.9) * 0.05
	if c.get("charm") != null:          # the keychain lags behind a little and turns slowly on its ring
		var ch3: Node3D = c["charm"]
		ch3.rotation.z = clampf(-roof * 0.35 - speed * 0.1, -0.6, 0.6) + sin(clock * 1.6 + 0.8) * 0.04
		ch3.rotation.y = sin(clock * 0.7) * 0.35 + clampf(speed * 0.05, -0.4, 0.4)

func _process(delta: float) -> void:
	if level_root == null:
		return
	var real := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	clock += real
	calm = move_toward(calm, 1.0 if game.state in [game.S.PLAY, game.S.RESULT] else 0.0, real * 0.9)
	backdrop_mat.set_shader_parameter("calm", calm)
	for part in ["cast_bell", "cast_top", "cast_plate"]:
		M[part].set_shader_parameter("glow", calm)
	for m in movers:
		_sync(m["node"], m["body"])
	for b in blocks:
		_sync(b["node"], b["body"])
	for c in coins:
		c["wob"] = maxf(0.0, c["wob"] - delta * 1.2)
		c["node"].rotation.y = sin(clock * 22.0) * 0.5 * c["wob"] + sin(clock * 0.8) * 0.1

	for d in drums:                             # the skin shivers after a hit
		d["hit"] = maxf(0.0, d["hit"] - delta * 1.8)
		d["node"].scale = Vector3.ONE + Vector3(0.03, 0.0, 0.03) * d["hit"] * sin(clock * 46.0)

	for c in chimes:
		var ch: Node2D = c["ch"]
		if not is_instance_valid(ch):
			continue
		# The rail bell slides on its own even clock. The physics clock jumps in uneven steps from picture to picture,
		# which looked like shivering, so the even clock only follows it gently.
		var at: Vector2 = ch.position
		var lean := 0.0
		if ch.travel != Vector2.ZERO:
			var t: float = c.get("rail_t", game.level_t) + delta
			var late: float = game.level_t - t
			t = game.level_t if absf(late) > 0.15 else t + late * (1.0 - exp(-1.5 * delta))
			c["rail_t"] = t
			at = ch.home_pos + ch.travel * sin(t * TAU / ch.period)
			lean = 0.06 * sin(t * TAU / ch.period - 0.35)      # hangs back a little and swings out at both ends, like a real weight
		c["node"].position = p3(at)
		c["halo"].position = c["node"].position + c["off"]
		c["node"].rotation.z = -ch.angle + lean
		c["node"].rotation.x = sin(clock * 1.3 + ch.home_pos.x) * 0.02      # home_pos, not position: a moving phase made the rail bell shiver
		_swing_bells(c, delta)
		# the one to hit shines, the next ones wait in the dark, a rung one keeps a soft light
		var want: float = 1.0 if ch.lit else (0.45 if ch.done else 0.1)
		var now: float = lerpf(c.get("shine", 0.0), want, 1.0 - exp(-4.0 * real))
		c["shine"] = now
		for l in c["lights"]:
			l.light_energy = 1.5 * now
		(c["halo"].material_override as ShaderMaterial).set_shader_parameter("power", (0.12 + 0.3 * calm) * now * (1.0 + 0.2 * sin(clock * 2.6)))

	_move_weather(real)
	_update_bead(delta)
	var w: float = game.wind
	leaves.gravity = Vector3(clampf(w * 0.004, -0.7, 0.4) + 0.05, -0.18, 0)
	_update_camera(real)
	mood.update(clock, real)
	places.update(clock, 0.0 if round_idx == 1 else (game.wind if game.state != game.S.TITLE else 70.0 * sin(clock * 0.5)), real)
	side_drawn = eye_mode

var bead_from := Vector3.ZERO
var bead_home := 0.0
var shown_pull := Vector2.ZERO

func _update_bead(delta: float) -> void:
	var flying: bool = is_instance_valid(game.ball)
	var ready_: bool = game.state == game.S.PLAY and game.ball == null and game.balls_left > 0 and not game.won
	# the bead glides when it is put back, instead of jumping
	shown_pull = shown_pull.lerp(game.pull, 1.0 - exp(-28.0 * delta))
	var pocket := p3(game.SLING - shown_pull * (0.4 if eye_mode else 1.0))
	bead.visible = flying or ready_
	if flying:
		var v: Vector2 = game.ball.linear_velocity
		# physics runs in steps; look a little ahead so the follow view stays smooth
		var frac := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
		bead.position = p3(game.ball.position + v * frac)
		bead_spin = Basis(Vector3.BACK, -v.x * K * delta / R_BEAD * 0.35) * bead_spin
		bead.basis = bead_spin.orthonormalized()
		bead_from = bead.position
		bead_home = 0.35 if bead_from.distance_to(p3(game.SLING)) < 2.5 else 0.0
		trail_pts.push_front(bead.position)
		if trail_pts.size() > 34:
			trail_pts.pop_back()
	else:
		# a bead that came back hops onto the slingshot again
		bead_home = maxf(0.0, bead_home - delta)
		bead.position = bead_from.lerp(pocket, smoothstep(0.0, 1.0, 1.0 - bead_home / 0.35))
		if trail_pts.size() > 0:
			trail_pts.pop_back()
	var s := p3(game.SLING)
	var hold := pocket if ready_ else s + Vector3(0.0, 0.02, 0)
	var back: Vector3 = -p3_dir(shown_pull)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_place_rod(bands[i], s + Vector3(-0.2 * side, 0.14, 0.32 * side), hold - back * 0.045 + Vector3(0, 0, POUCH_END * side))
	pouch.position = hold
	var up := Vector3(back.y, -back.x, 0)          # keeps the word on the leather upright
	pouch.basis = Basis(back, up, back.cross(up))
	_draw_trail()
	# the short aim line
	var k := 0
	if game.aiming and game.pull.length() >= game.FIRE_PULL:
		var weak: bool = not game.strong()        # camera, not pulled far enough yet: a faint line
		var pts: Array = game.aim_points()
		for i in pts.size():
			var p: Vector2 = pts[i]
			if k >= dots.size():
				break
			if eye_mode and p.x < game.SLING.x + 12.0:      # not on top of the pouch
				continue
			dots[k].position = p3(p)
			dots[k].visible = true
			var w2: float = game.aim_winds[i]
			dots[k].material_override = M["dot"] if absf(w2) < 15.0 else (M["dot_fwd"] if w2 > 0.0 else M["dot_back"])
			dots[k].scale = Vector3.ONE * (0.4 if dots[k].position.distance_to(p3(game.chime.bell_center())) < 0.85 else 1.0)     # do not cover the bells
			if weak:
				dots[k].material_override = M["dot_weak"]
				dots[k].scale *= 0.6
			k += 1
	for i in range(k, dots.size()):
		dots[i].visible = false

var snap := false

## The camera jumps to its next place instead of gliding there.
func snap_camera() -> void:
	snap = true

func p3_dir(v: Vector2) -> Vector3:
	return Vector3(v.x, -v.y, 0).normalized() if v.length() > 1.0 else Vector3.RIGHT

func _draw_trail() -> void:
	trail_mesh.clear_surfaces()
	var n := trail_pts.size()
	if n < 3:
		return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var p: Vector3 = trail_pts[i]
		var d: Vector3 = (trail_pts[maxi(i - 1, 0)] - trail_pts[mini(i + 1, n - 1)])
		var side := d.cross(cam.global_position - p)
		side = side.normalized() if side.length() > 0.00001 else Vector3.UP
		var t := 1.0 - float(i) / (n - 1)
		for e in [-1.0, 1.0]:
			trail_mesh.surface_set_color(Color(1.0, 0.78, 0.42, t * t * 0.3))
			trail_mesh.surface_add_vertex(p + side * e * R_BEAD * 0.6 * t)
	trail_mesh.surface_end()

# ------------------------------------------------------------------ camera

var hold_cam := false     # tests (--closeup) place the camera themselves

func _update_camera(dt: float) -> void:
	if hold_cam:
		return
	var S_ = game.S
	var bell := p3(game.chime.bell_center())
	var pos := Vector3(3.7, 4.1, 11.5)          # side view for aiming
	var look := Vector3(6.35, 3.5, 0)
	var fov := 38.0
	var rate := 3.2
	var flying: bool = is_instance_valid(game.ball)
	after_shot = maxf(0.0, after_shot - dt)
	if flying and not was_flying:
		rush = 1.0
	was_flying = flying
	rush = maxf(0.0, rush - dt * 0.9) if flying else maxf(0.0, rush - dt * 4.0)
	bead_light.light_energy = 0.7 + 1.8 * rush
	bead_light.omni_range = 1.8 + 1.8 * rush
	bead_halo.visible = flying
	bead_halo.position = bead.position
	(bead_halo.material_override as ShaderMaterial).set_shader_parameter("power", 0.18 + 0.45 * rush)
	if game.corner_mat != null:
		game.corner_mat.set_shader_parameter("rush", smoothstep(0.1, 0.8, rush))
	play_t = play_t + dt if game.state == S_.PLAY else 0.0
	# every round opens with the side view for a moment, then steps behind the slingshot
	var ready_: bool = game.state == S_.PLAY and not flying and not game.won and game.balls_left > 0
	eye_mode = first_person and ready_ and after_shot <= 0.0 and (play_t > 2.2 or game.aiming)
	side_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if eye_mode and (mood.level > 0 or mood.frame % 2 == 1 or not side_drawn) else SubViewport.UPDATE_DISABLED   # every picture: at half speed the moving bell looked shaky
	if game.state == S_.TITLE:
		# home page: the chime hangs on the right, open scenery on the left behind the title
		var a := sin(clock * 0.2) * 0.35
		pos = bell + Vector3(-1.5 + a, -0.55, 4.7)
		look = bell + Vector3(-1.75 + a * 0.2, 0.12, 0)
		fov = 46.0
		rate = 1.6
	elif game.state == S_.END:
		var a := sin(clock * 0.16) * 0.55 - 0.35
		pos = bell + Vector3(sin(a) * 4.2, -0.5, cos(a) * 4.2)
		look = bell + Vector3(cos(a) * 2.2, 0.25, -sin(a) * 2.2)   # chime on the left, text in the middle
		fov = 46.0
		rate = 1.6
	elif game.state == S_.INTRO:
		var a: float = -0.75 + game.shown_t * 0.05
		pos = bell + Vector3(sin(a) * 5.5, -0.7, cos(a) * 5.5)
		look = bell + Vector3(cos(a) * 2.6, 0, -sin(a) * 2.6)
		fov = 50.0
		rate = 2.0
		# first picture of the act: a slow walk towards the place itself
		var shot: Array = [
			[Vector3(5.4, 0.8, 3.0), Vector3(12.6, 4.0, -1.9), 58.0],
			[Vector3(4.4, 0.9, 1.6), Vector3(16.6, 5.0, -3.6), 56.0],
			[Vector3(3.2, 1.5, 7.6), Vector3(-1.6, 5.4, -8.0), 58.0],
			[],
			[Vector3(11.4, 1.0, 3.0), Vector3(2.0, 3.0, 0.4), 60.0]][round_idx]
		if not shot.is_empty():
			var ahead: Vector3 = (shot[1] - shot[0]).normalized()
			pos = shot[0] + ahead * minf(game.shown_t * 0.12, 1.2)
			look = shot[1]
			fov = shot[2]
			snap = snap or game.shown_t < 0.1
	elif game.won or (game.state == S_.RESULT and game.result_win):
		# the chime rings: glide around it
		var a := 0.1 + sin(clock * 0.35) * 0.3
		pos = bell + Vector3(sin(a) * 2.9, -0.35, cos(a) * 2.9)
		var aside := 1.5 if game.state == S_.RESULT else 0.0    # make room for the text
		look = bell + Vector3(cos(a) * aside, 0.05, -sin(a) * aside)
		fov = 48.0
		rate = 2.4
	elif flying and follow:
		var b := bead.position
		var to := bell - b
		facing = lerpf(facing, clampf(to.x / 1.6, -1.0, 1.0), 1.0 - exp(-2.2 * dt))
		var v: Vector2 = game.ball.linear_velocity * K
		var side := 1.35 + (1.0 - absf(facing)) * 2.0
		pos = b + Vector3(-facing * 2.3, 0.62 + clampf(v.y * 0.05, -0.35, 0.5), side)
		pos.y = maxf(pos.y, 0.5)
		pos += Vector3(v.x, -v.y, 0) * 0.1           # lead a little, so the fast bead is not lost
		pos.y = maxf(pos.y, 0.5)
		# stay out of the roof
		var yb := (GROUND_Y - roof_rect.end.y) * K
		if pos.x > roof_rect.position.x * K - 0.6 and b.y < yb:
			pos.y = minf(pos.y, yb - 0.4)
		look = b + Vector3(v.x, -v.y, 0) * 0.07 + to.limit_length(5.0) * 0.2
		fov = 60.0 + clampf(v.length() * 0.7, 0.0, 12.0)
		rate = 6.5
		after_shot = 0.35
	elif after_shot > 0.0:
		return                                   # hold a moment where the bead stopped
	elif eye_mode:
		# first person: the eye is right behind the pouch and follows the aim
		facing = 1.0
		var s := p3(game.SLING)
		var stretch: float = game.pull.length() / game.MAX_PULL if game.aiming else 0.0
		var d := Vector3(0.94, 0.34, 0).lerp(p3_dir(game.pull), smoothstep(0.08, 0.35, stretch)) if stretch > 0.0 else Vector3(0.94, 0.34, 0)
		var el := clampf(atan2(d.y, maxf(d.x, 0.05)), -0.3, 1.25)
		var steep := maxf(0.0, sin(el)) * stretch
		# straight behind it, so the slingshot stands in the middle of the screen
		pos = s + Vector3(-1.95 - 0.35 * stretch, 0.5 - 0.4 * steep, 0.0)
		look = pos + Vector3(6.0, -0.5 + el * 1.2, 0.0)
		fov = 68.0 - 6.0 * stretch
		rate = 4.5
		if stretch > 0.8:                        # slow breathing at full pull
			look += Vector3(0, sin(clock * 1.9), cos(clock * 1.3)) * 0.03 * (stretch - 0.8) * 5.0
	else:
		facing = 1.0
	# the picture follows the mouse a little, like looking around (main.gd keeps lean at 0 while aiming and flying)
	var side_ := cam.global_transform.basis.x
	pos += side_ * lean.x * 0.42 + Vector3.UP * -lean.y * 0.24
	look += side_ * lean.x * 0.12 + Vector3.UP * -lean.y * 0.08
	if round_idx == 4:                           # the old street ends in a wall: the camera stays in front of it
		pos.x = minf(pos.x, 12.3)
	var k := 1.0 - exp(-rate * dt)
	if snap:
		snap = false
		k = 1.0
		cam_look = look
	cam_pos = cam_pos.lerp(pos, k)
	cam_look = cam_look.lerp(look, 1.0 - exp(-rate * 1.4 * dt))
	cam_fov = lerpf(cam_fov, fov, k)
	var sh: float = game.shake
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * sh * 0.07
	cam.fov = cam_fov + 13.0 * rush * rush       # the view stretches for a moment, like a car with nitro
	cam.look_at_from_position(cam_pos + jolt, cam_look + jolt, Vector3.UP)
