extends Node3D
## Night-light mood: wet mirroring floor, beams of light, strings of coloured lanterns, a glowing sign, dark corners.
## All numbers per round are in LOOKS at the top of view3d.gd: dim, beam, beam_e, wet, neon.

const L_MIRROR := 2       # things only the main camera sees (the mirroring floor)
const L_FLOOR := 4        # the solid floor: hidden from the camera below it
const L_FRONT := 8        # lantern strings: hidden from the small side picture, so the aim dots stay clear
const RED := Color("ff3a22")
const JADE := Color("2fe0b8")
const GOLD := Color("ffb04a")

var view: Node3D
var mirror := SubViewport.new()
var mirror_cam := Camera3D.new()
var floor_mat := ShaderMaterial.new()
var beams: Array = []
var strings: Array = []          # [{node, phase}]
var rope_parts: Array = []
var silks: Array = []            # [silk material, glow material, colour number]
var lights: Array = []           # [[light, energy, phase]]
var front := Node3D.new()
var sign_labels: Array = []
var sign_light := OmniLight3D.new()
var wet_floor: MeshInstance3D
var frame := 0
var here := 0                    # which place is shown
var level := 2                   # 2 = full light, 1 = slower mirror, 0 = dry floor
var slow_t := 1.0 / 60.0         # average time of one picture
var calm := 0.0
var slow_for := 0.0
var slow_at := 40.0
var sign_halo: MeshInstance3D
var brush := SystemFont.new()

func setup(v: Node3D) -> void:
	view = v
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz > 0.0:
		slow_at = minf(40.0, hz * 0.7)      # a 30 Hz projector is not a slow computer
	mirror.size = Vector2i(800, 450)
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror.positional_shadow_atlas_size = 0
	add_child(mirror)
	mirror.add_child(mirror_cam)
	mirror_cam.cull_mask = 0xFFFFF & ~(L_MIRROR | L_FLOOR)
	mirror_cam.near = 0.05
	mirror_cam.far = 90.0
	view.side_cam.cull_mask = 0xFFFFF & ~(L_MIRROR | L_FRONT)

	floor_mat.shader = load("res://wet_floor.gdshader")
	floor_mat.set_shader_parameter("stone", load("res://tex/stone.png"))
	floor_mat.set_shader_parameter("stone_n", load("res://tex/stone_n.png"))
	floor_mat.set_shader_parameter("noise", view.noise_tex)
	floor_mat.set_shader_parameter("mirror", mirror.get_texture())
	var p := PlaneMesh.new()
	p.size = Vector2(21.0, 13.0)
	var f: MeshInstance3D = view._mesh(self, p, floor_mat, Vector3(5.5, 0.004, 2.8))
	f.layers = L_MIRROR
	wet_floor = f
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for i in 6:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaft.gdshader")
		m.set_shader_parameter("noise", view.noise_tex)
		m.set_shader_parameter("seed", i * 0.37)
		m.render_priority = 5
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		q.subdivide_depth = 8
		var b: MeshInstance3D = view._mesh(self, q, m)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(70, 40, 60))
		beams.append(m)

	add_child(front)
	_string(self, Vector3(-4.6, 3.3, -3.3), Vector3(2.4, 3.3, -3.3), 6, 8)
	_string(self, Vector3(2.4, 3.3, -3.3), Vector3(9.6, 3.3, -3.3), 6, 8)
	_string(front, Vector3(1.5, 3.3, 4.6), Vector3(8.4, 3.3, 4.6), 6, 8)
	_string(front, Vector3(8.4, 3.3, 4.6), Vector3(15.4, 3.3, 4.6), 6, 8)
	_lamp(self, Vector3(-0.6, 1.9, -2.5), RED, 2.0, 5.5)
	_lamp(self, Vector3(5.0, 1.9, -2.5), JADE, 1.5, 5.5)
	_lamp(front, Vector3(6.4, 1.9, 3.9), RED, 1.8, 6.0)

	brush.font_names = PackedStringArray(["STXingkai", "华文行楷", "KaiTi", "STKaiti", "SimSun"])
	for i in 4:
		var l := Label3D.new()
		l.text = "器语无声"[i]
		l.font = brush
		l.font_size = 160
		l.pixel_size = 0.0052
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.rotation.y = -PI / 2
		add_child(l)
		sign_labels.append(l)
	sign_light.omni_range = 4.2
	sign_halo = _halo(self, Vector3.ZERO, Vector2(2.6, 5.4), RED, 0.5, false)
	sign_halo.rotation.y = -PI / 2
	add_child(sign_light)

func _lamp(parent: Node3D, p: Vector3, col: Color, e: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = e
	l.omni_range = rng
	parent.add_child(l)
	lights.append([l, e, lights.size() * 2.1])

## Silk lanterns on a rope between two poles.
func _string(parent: Node3D, a: Vector3, b: Vector3, n: int, layer: int) -> void:
	var made: Array = []
	for p in [a, b]:
		made.append(view._cyl(parent, 0.035, 0.05, p.y, view.M["dark"], Vector3(p.x, p.y * 0.5, p.z)))
		made.append(view._ball(parent, 0.07, view.M["bronze"], p + Vector3(0, 0.03, 0)))
	var pts := []
	for i in 13:
		var t := i / 12.0
		pts.append(a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.42, 0))
	for i in 12:
		made.append(view._rod(parent, pts[i], pts[i + 1], 0.012, view.M["cord"]))
	for i in n:
		var t := (i + 0.5) / n
		var col: Color = [RED, GOLD, JADE][i % 3]
		var hang := Node3D.new()
		hang.position = a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.42, 0)
		parent.add_child(hang)
		var silk := ShaderMaterial.new()
		silk.shader = load("res://silk.gdshader")
		silk.set_shader_parameter("light", col)
		silk.set_shader_parameter("phase", i * 1.7 + a.x)
		var body: MeshInstance3D = view._ball(hang, 0.15, silk, Vector3(0, -0.3, 0))
		body.scale = Vector3(1, 1.12, 1)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(body)
		var halo := _halo(hang, Vector3(0, -0.3, 0), Vector2(1.1, 1.1), col, 0.34, true)
		made.append(halo)
		silks.append([silk, halo.material_override, i % 3])
		made.append(view._cyl(hang, 0.065, 0.065, 0.04, view.M["gold"], Vector3(0, -0.13, 0)))
		made.append(view._cyl(hang, 0.065, 0.065, 0.04, view.M["gold"], Vector3(0, -0.47, 0)))
		made.append(view._rod(hang, Vector3(0, 0, 0), Vector3(0, -0.13, 0), 0.008, view.M["cord"]))
		made.append(view._rod(hang, Vector3(0, -0.48, 0), Vector3(0, -0.68, 0), 0.014, view.M["cord"]))
		strings.append({"node": hang, "phase": i * 0.9 + a.x})
	for m in made:
		if m.get_parent() == parent:
			rope_parts.append(m)
		m.layers = layer
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # tiny parts: saves a lot of work

func _halo(parent: Node3D, p: Vector3, size: Vector2, col: Color, power: float, turn: bool) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://halo.gdshader")
	m.set_shader_parameter("light", col)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("turn", turn)
	var q := QuadMesh.new()
	q.size = size
	var h: MeshInstance3D = view._mesh(parent, q, m, p)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return h

func begin(look: Dictionary, wall_top: float, idx: int, bare: bool) -> void:
	here = idx
	floor_mat.set_shader_parameter("wet", look["wet"])
	wet_floor.visible = level > 0 and idx in [1, 4]
	for s in strings:
		s["node"].visible = idx == 4
	for m in rope_parts:
		m.visible = idx == 4
	floor_mat.set_shader_parameter("rain", 1.0 if idx == 2 else (0.5 if idx == 4 else 0.0))
	var dir: Vector3 = -view.sun.global_transform.basis.z
	for i in beams.size():
		var ground := Vector3([-1.5, 2.2, 5.2, 8.6, 11.5, 14.5][i], 0.0, [-2.6, -1.4, -3.0, -2.0, -3.2, -1.2][i])
		beams[i].set_shader_parameter("b", ground)
		beams[i].set_shader_parameter("a", ground - dir * 17.0)
		beams[i].set_shader_parameter("wide", [1.6, 1.1, 2.2, 1.3, 2.0, 1.4][i])
		beams[i].set_shader_parameter("light", look["beam"])
		beams[i].set_shader_parameter("power", look["beam_e"])
	# lantern colours follow the painting of this round
	for s in silks:
		var col: Color = look["silk"][s[2]]
		s[0].set_shader_parameter("light", col)
		s[1].set_shader_parameter("light", col)
		s[1].set_shader_parameter("power", 0.34 * float(look["silk_e"]))
	for i in lights.size():
		lights[i][0].light_color = look["silk"][[0, 2, 1][i]]
		lights[i][1] = [2.0, 1.5, 1.8][i] * float(look["silk_e"])
	var neon: Color = look["neon"]
	var top := minf(5.3, wall_top - 0.55)
	for i in 4:
		sign_labels[i].position = Vector3(12.76, top - i * 0.86, -2.45)
		sign_labels[i].visible = not bare and idx == 4       # the home page has its own big title
		sign_labels[i].modulate = neon.lightened(0.35)
	sign_halo.position = Vector3(12.72, top - 1.3, -2.45)
	(sign_halo.material_override as ShaderMaterial).set_shader_parameter("light", neon)
	sign_light.position = Vector3(12.0, top - 1.3, -2.4)
	sign_light.light_color = neon
	sign_halo.visible = not bare and idx == 4
	sign_light.visible = not bare and idx == 4

## Keeps the game smooth: the mirror and the small side picture take turns, one per frame.
## On a slow computer the mirror is drawn less often, then the mirror floor is switched off.
func _save_power(delta: float) -> void:
	frame += 1
	slow_t += (minf(delta, 0.1) - slow_t) * 0.02
	calm += delta
	slow_for = slow_for + delta if slow_t > 1.0 / slow_at else 0.0     # a short hiccup while loading does not count
	if calm > 10.0 and slow_for > 5.0 and level > 0:
		level -= 1
		calm = 0.0
		slow_for = 0.0
		wet_floor.visible = level > 0 and here in [1, 4]
		view.env.ssil_enabled = false
		view.env.ssao_enabled = level > 0
		view.env.volumetric_fog_enabled = level > 0
		print("Slow computer: light level %d of 2" % level)
	var every := 2 if level == 2 else 4
	if wet_floor.visible and frame % every == 0:
		mirror.render_target_update_mode = SubViewport.UPDATE_ONCE

func update(clock: float, delta: float) -> void:
	_save_power(delta)
	# the mirror camera stands below the floor and looks up
	var t: Transform3D = view.cam.global_transform
	var flip := Vector3(1, -1, 1)
	mirror_cam.global_transform = Transform3D(Basis(t.basis.x * flip, -(t.basis.y * flip), t.basis.z * flip), t.origin * flip)
	mirror_cam.fov = view.cam.fov
	front.visible = view.cam_pos.z < 4.0
	var gust: float = clampf(view.game.wind * 0.0016, -0.25, 0.25)
	for s in strings:
		s["node"].rotation.z = gust + sin(clock * 1.5 + s["phase"]) * (0.05 + absf(gust) * 0.4)
		s["node"].rotation.x = sin(clock * 1.1 + s["phase"] * 1.7) * 0.05
	for l in lights:
		l[0].visible = here == 4
		l[0].light_energy = l[1] * (1.0 + 0.10 * sin(clock * 3.1 + l[2]) + 0.06 * sin(clock * 7.7 + l[2] * 2.0))
	# while playing the sign is quiet: the wind chime is the star
	sign_light.light_energy = (2.2 + 0.15 * sin(clock * 2.3)) * (1.0 - 0.6 * view.calm)
	for l in sign_labels:
		l.modulate.a = 1.0 - 0.6 * view.calm
	(sign_halo.material_override as ShaderMaterial).set_shader_parameter("power", 0.5 * (1.0 - 0.75 * view.calm))
