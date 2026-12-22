extends Node
## The PT mascot: a small 3D rabbit in a lion-dance hat that hops in on the tip screen and "reads" the tip.
## Made in Blender (tools/mascot_blender.py -> models/mascot/mascot.glb, with the animations idle, talk, hop).
## It is drawn in its own little picture (a SubViewport), so it never cuts into walls,
## but it gets the colour of each act's light, so it looks like it stands in that place.

const MODEL := "res://models/mascot/mascot.glb"
const SIZE := Vector2i(360, 420)

## Light for each act (same order as LOOKS in view3d.gd): key, fill, rim from behind, ambient.
const LIGHTS := [
	{"key": Color("ffd09a"), "key_e": 1.1, "fill": Color("8d9a9f"), "fill_e": 0.3, "rim": Color("ffd9a0"), "rim_e": 1.4, "amb": Color("7d8a8f"), "amb_e": 0.4},
	{"key": Color("ffa860"), "key_e": 0.75, "fill": Color("33445a"), "fill_e": 0.2, "rim": Color("ff7a3a"), "rim_e": 1.5, "amb": Color("252c36"), "amb_e": 0.35},
	{"key": Color("b4c8e6"), "key_e": 0.7, "fill": Color("3a464f"), "fill_e": 0.3, "rim": Color("9fc4ff"), "rim_e": 1.5, "amb": Color("3a464f"), "amb_e": 0.4},
	{"key": Color("a9c2ff"), "key_e": 0.75, "fill": Color("1a2842"), "fill_e": 0.3, "rim": Color("ffb04a"), "rim_e": 1.2, "amb": Color("2a3a5a"), "amb_e": 0.4},
	{"key": Color("ffb070"), "key_e": 0.85, "fill": Color("3f4b4a"), "fill_e": 0.25, "rim": Color("ff8a2c"), "rim_e": 1.3, "amb": Color("3f4b4a"), "amb_e": 0.4},
]

var game: Node2D
var vp := SubViewport.new()
var env := Environment.new()
var key := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var model: Node3D
var anim: AnimationPlayer
var shown := false
var now := ""

func setup(g: Node2D) -> void:
	game = g
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.ssao_enabled = true
	env.ssao_radius = 0.06
	env.ssao_intensity = 1.6
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 0.47, 2.25)
	cam.near = 0.1
	cam.far = 10.0
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.44, 0))
	key.rotation_degrees = Vector3(-38, 35, 0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 4.0
	fill.rotation_degrees = Vector3(-15, -60, 0)
	rim.rotation_degrees = Vector3(-25, 160, 0)
	for l in [key, fill, rim]:
		vp.add_child(l)
	var scene: PackedScene = load(MODEL)
	model = scene.instantiate()
	model.rotation_degrees.y = -12.0        # turned a little towards the words in the middle
	vp.add_child(model)
	_dress(model)
	anim = _find_anim(model)
	if anim != null:
		for n in ["idle", "talk"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		anim.animation_finished.connect(func(_n: StringName) -> void: _play("idle", 0.25))

func texture() -> Texture2D:
	return vp.get_texture()

## Act idx: the light of that place.
func begin(idx: int) -> void:
	var L: Dictionary = LIGHTS[idx % LIGHTS.size()]
	var look: Dictionary = game.view.LOOKS[idx % game.view.LOOKS.size()] if game.view != null else {}
	key.light_color = L["key"]
	key.light_energy = L["key_e"]
	fill.light_color = L["fill"]
	fill.light_energy = L["fill_e"]
	rim.light_color = L["rim"]
	rim.light_energy = L["rim_e"]
	env.ambient_light_color = L["amb"]
	env.ambient_light_energy = L["amb_e"]
	env.tonemap_exposure = float(look.get("expo", 1.0))
	env.adjustment_enabled = true
	env.adjustment_saturation = float(look.get("sat", 1.0))

## a = how far it has come in (0..1), talking = it is speaking now.
func update(a: float, talking: bool) -> void:
	var want := a > 0.01
	if want != shown:
		shown = want
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if want else SubViewport.UPDATE_DISABLED
		if want:
			now = ""
			_play("hop", 0.0)
	if not shown or anim == null or now == "hop":
		return
	_play("talk" if talking else "idle", 0.3)

func _play(n: String, blend: float) -> void:
	if anim == null or n == now or not anim.has_animation(n):
		return
	now = n
	anim.play(n, blend)

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var a := _find_anim(c)
		if a != null:
			return a
	return null

# ------------------------------------------------------------------ materials (by the names given in Blender)

func _fur(root: Color, tip: Color, length: float, density: float) -> Material:
	var sh: Shader = load("res://fur.gdshader")
	var first: ShaderMaterial = null
	var last: ShaderMaterial = null
	for i in 4:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("root_col", root)
		m.set_shader_parameter("tip_col", tip)
		m.set_shader_parameter("layer", i / 3.0)
		m.set_shader_parameter("fur_len", length)
		m.set_shader_parameter("density", density)
		if first == null:
			first = m
		else:
			last.next_pass = m
		last = m
	return first

func _dress(n: Node) -> void:
	var fur := _fur(Color(0.72, 0.55, 0.33), Color(0.95, 0.82, 0.58), 0.005, 520.0)
	var trim := _fur(Color(0.66, 0.67, 0.7), Color(0.9, 0.9, 0.88), 0.008, 360.0)
	var scale_m: StandardMaterial3D = null
	var gold: Material = null
	if game.view != null:
		scale_m = game.view.M["enamel_blue"].duplicate()
		scale_m.uv1_scale = Vector3.ONE * 13.0
		scale_m.emission_energy_multiplier = 0.06
		gold = game.view.M["chime_gold"]
	var meshes: Array[MeshInstance3D] = []
	_walk(n, meshes)
	for mi in meshes:
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			var nm: String = m.resource_name if m != null else ""
			var use: Material = null
			if nm == "M_fur":
				use = fur
			elif nm == "M_trim":
				use = trim
			elif nm == "M_scale":
				use = scale_m
			elif nm == "M_gold":
				use = gold
			elif nm in ["M_eye", "M_iris", "M_pupil", "M_red", "M_lion_white", "M_lion_iris", "M_brush_red"] and m is StandardMaterial3D:
				var g := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				g.clearcoat_enabled = true
				g.clearcoat = 1.0
				g.clearcoat_roughness = 0.1
				use = g
			if use != null:
				mi.set_surface_override_material(s, use)

func _walk(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_walk(c, out)
