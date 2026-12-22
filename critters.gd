extends Node
## Little surprises in each act, only for fun (no stars won or lost, the bead flies straight through them):
##   crow   on a post or stone, flies away cawing when the bead comes close, comes back later
##   cat    asleep on the drum or the wall, jumps up hissing with its fur on end, looks around, falls asleep again
##   rabbit the PT mascot sits on the ground; hit it and it rocks back: "哎哟！不可以射我啦！"
## The crow and the cat are real-looking photo cut-outs (models/critters/*.png, made with tools/critters_photos.py),
## shown upright in the 3D scene and always turned to the camera, lit by the act's own lights.
## The rabbit is the Blender model of tools/mascot_blender.py.

## Where they sit, per act (same order as LEVELS in main.gd), in the flat game's pixels (ground = 700).
const SPOTS := [
	[["crow", Vector2(817, 350)], ["rabbit", Vector2(470, 700)]],     # 雾隐山门: crow on the stone pillar
	[["cat", Vector2(822, 570)], ["rabbit", Vector2(600, 700)]],      # 暮雨老街: cat asleep on the drum
	[["crow", Vector2(700, 700)], ["rabbit", Vector2(560, 700)]],     # 悬崖栈道: crow on the plank path
	[["cat", Vector2(730, 470)], ["rabbit", Vector2(580, 700)]],      # 地宫石窟: cat on the stone wall
	[["crow", Vector2(967, 550)], ["rabbit", Vector2(600, 700)]],     # 雪顶古寺: crow on the stones
]
## height in pixels (for the hit test) and how close the bead must come
const KINDS := {
	"crow": {"h": 34.0, "r": 30.0},
	"cat": {"h": 24.0, "r": 34.0},
	"rabbit": {"h": 44.0, "r": 30.0},
}
const RABBIT := "res://models/mascot/mascot.glb"
## The pictures: size in the 3D world (1 = 100 px of the flat game), as height "h" or width "w",
## and where the feet are (0 = bottom, 0.5 = middle). A picture that is missing is replaced by a near one.
const PICS := {
	"crow_stand": {"h": 0.34, "foot": 0.0},
	"crow_fly": {"h": 0.5, "foot": 0.34},          # wings up (the three flying pictures share one frame)
	"crow_fly_mid": {"h": 0.5, "foot": 0.34},      # wings out
	"crow_fly_down": {"h": 0.5, "foot": 0.34},     # wings down
	"cat_sleep": {"h": 0.24, "foot": 0.0},
	"cat_awake": {"h": 0.29, "foot": 0.0},
	"cat_puff": {"w": 0.6, "foot": 0.0},           # arched back, fur on end, tail up
}
## one wing beat: up, out, down, out (about four beats a second, like a crow taking off)
const FLAP := ["crow_fly", "crow_fly_mid", "crow_fly_down", "crow_fly_mid"]
const FLAP_FPS := 15.0
const PUFF_TIME := 1.7         # how long the cat stays bristling before it lies down and looks about
const SHADED := true          # lit by the scene's lights like everything else

var game: Node2D
var list: Array = []          # one Dictionary per animal, see _spawn
var snd := {}
var tex := {}                 # picture name -> Texture2D

func setup(g: Node2D) -> void:
	game = g
	for n in ["crow", "flap", "hiss"]:
		snd[n] = load("res://audio/%s.wav" % n)
	snd["ouch"] = load("res://audio/voice/ouch.mp3")
	for p in PICS:
		var path := "res://models/critters/%s.png" % p
		if ResourceLoader.exists(path):
			tex[p] = load(path)

## A new act: put the animals of act i into the 3D scene (they go away with the scene).
func begin(i: int, bare: bool) -> void:
	list.clear()
	if game.view == null or bare or i < 0 or i >= SPOTS.size():
		return
	for s in SPOTS[i]:
		_spawn(s[0], s[1])

func _spawn(kind: String, at: Vector2) -> void:
	var c := {"kind": kind, "at": at, "busy": 0.0, "label": null, "t": randf() * 10.0, "anim": null,
		"perch": null, "looked": false, "gone": false,
		"spr": null, "shadow": null, "mode": "", "mode_t": 0.0, "pic": "", "face": 1.0, "look_t": randf_range(2.0, 5.0), "vel": Vector3.ZERO}
	var n: Node3D
	if kind == "rabbit":
		n = (load(RABBIT) as PackedScene).instantiate()
		n.scale = Vector3.ONE * 0.55
		n.position = game.view.p3(at, -0.35)       # a step aside, not in the line of the aim
		n.rotation_degrees.y = -60.0 + randf_range(-15, 15)
		game.view.level_root.add_child(n)
		if game.mascot3d != null:
			game.mascot3d._dress(n)
		var a := _find_anim(n)
		c["anim"] = a
		if a != null:
			for nm in ["idle", "talk"]:
				if a.has_animation(nm):
					a.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
			a.play("idle")
			a.seek(randf() * 1.5, true)
	else:
		n = Node3D.new()
		n.position = game.view.p3(at, 0.0)
		game.view.level_root.add_child(n)
		var spr := Sprite3D.new()
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.shaded = SHADED
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "crow":
			spr.modulate = Color(0.48, 0.5, 0.58)      # stays black under the warm torch light, not brown
		n.add_child(spr)
		c["spr"] = spr
		c["shadow"] = _shadow(n.position, 0.42 if kind == "cat" else 0.26)
		c["face"] = -1.0 if randf() < 0.5 else 1.0
		_mode(c, "stand" if kind == "crow" else "sleep")
	c["node"] = n
	c["home"] = n.position
	list.append(c)

func update(dt: float) -> void:
	var bead: Variant = game.ball if is_instance_valid(game.ball) else null
	for c in list:
		if not is_instance_valid(c["node"]):
			continue
		c["t"] += dt
		if c["spr"] != null:
			_animate(c, dt)
		if not c["looked"]:
			_find_perch(c)
		if _perch_moved(c) and not c["gone"]:
			c["gone"] = true             # the box under it moved or fell: it flies off and does not come back
			if c["busy"] <= 0.0:
				_react(c, Vector2(1, 0))
			continue
		if c["gone"]:
			continue
		if c["busy"] > 0.0:
			c["busy"] -= dt
			if c["busy"] <= 0.0:
				_calm(c)
			continue
		if bead == null:
			continue
		var k: Dictionary = KINDS[c["kind"]]
		var mid: Vector2 = c["at"] - Vector2(0, float(k["h"]) * 0.5)
		if (bead as Node2D).position.distance_to(mid) < float(k["r"]) + 12.0:
			_react(c, (bead as RigidBody2D).linear_velocity)
	for c in list:
		var l: Label3D = c["label"]
		if l != null and is_instance_valid(l):
			l.modulate.a = clampf(c["busy"] - 0.6, 0.0, 1.0)
			l.position.y = 0.95 + (2.2 - c["busy"]) * 0.08

## Small life for the pictures: breathing, the crow looks about now and then, wing beats in flight.
func _animate(c: Dictionary, dt: float) -> void:
	var spr: Sprite3D = c["spr"]
	var n: Node3D = c["node"]
	var t: float = c["t"]
	var right := Vector3.RIGHT
	if game.view.cam != null:
		right = game.view.cam.global_transform.basis.x
	match c["mode"]:
		"stand":
			spr.scale = Vector3(1.0, 1.0 + 0.012 * sin(t * 2.3), 1.0)
			c["look_t"] -= dt
			if c["look_t"] <= 0.0:        # turns its head the other way, with a tiny hop
				c["look_t"] = randf_range(2.5, 6.0)
				c["face"] = -float(c["face"])
				var tw := spr.create_tween()
				tw.tween_property(spr, "position:y", 0.03, 0.09).set_ease(Tween.EASE_OUT)
				tw.tween_property(spr, "position:y", 0.0, 0.12).set_ease(Tween.EASE_IN)
			spr.flip_h = float(c["face"]) > 0.0
		"fly":
			c["mode_t"] += dt
			var frame := int(float(c["mode_t"]) * FLAP_FPS) % FLAP.size()
			if tex.has("crow_fly_down"):          # real wing beats, picture by picture
				_pic(c, FLAP[frame])
				spr.scale = Vector3.ONE
			else:                                 # only one flying picture: squash it in time with the beat
				spr.scale = Vector3(1.0, 0.86 + 0.14 * absf(sin(float(c["mode_t"]) * 15.0)), 1.0)
			var v: Vector3 = c["vel"]
			spr.flip_h = v.dot(right) > 0.0       # the pictures look to the left
		"sleep":
			spr.scale = Vector3(1.0 + 0.006 * sin(t * 1.5), 1.0 + 0.022 * sin(t * 1.5), 1.0)
			spr.flip_h = false
		"puff":                                   # bristling: trembles, fur breathing hard
			c["mode_t"] += dt
			spr.scale = Vector3(1.0 + 0.015 * sin(t * 31.0), 1.0 + 0.02 * sin(t * 17.0), 1.0)
			spr.position.x = 0.004 * sin(t * 43.0)
			if float(c["mode_t"]) > PUFF_TIME:
				spr.position.x = 0.0
				_mode(c, "awake")
		"awake":
			spr.scale = Vector3(1.0, 1.0 + 0.012 * sin(t * 4.0), 1.0)
	var sh: MeshInstance3D = c["shadow"]
	if sh != null and is_instance_valid(sh):
		sh.visible = n.visible and c["mode"] != "fly"

func _mode(c: Dictionary, m: String) -> void:
	c["mode"] = m
	c["mode_t"] = 0.0
	_pic(c, {"stand": "crow_stand", "fly": "crow_fly", "sleep": "cat_sleep", "awake": "cat_awake", "puff": "cat_puff"}[m])

## Show picture `want` (or the nearest one there is), keeping the animal's size and its feet on the spot.
func _pic(c: Dictionary, want: String) -> void:
	var near := {"crow_fly_mid": "crow_fly", "crow_fly_down": "crow_fly", "crow_fly": "crow_stand",
		"cat_puff": "cat_awake", "cat_awake": "cat_sleep"}
	while not tex.has(want) and near.has(want):
		want = near[want]
	if want == c["pic"] or not tex.has(want):
		return
	c["pic"] = want
	var spr: Sprite3D = c["spr"]
	var tx: Texture2D = tex[want]
	var h := float(tx.get_height())
	var p: Dictionary = PICS[want]
	spr.texture = tx
	spr.pixel_size = float(p["h"]) / h if p.has("h") else float(p["w"]) / float(tx.get_width())
	spr.offset = Vector2(0, h * (0.5 - float(p["foot"])))   # feet on the spot

## A soft dark patch on the ground under the animal, so it sits on things and does not float.
func _shadow(at: Vector3, w: float) -> MeshInstance3D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.5))
	g.set_color(1, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2(w, w * 0.45)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = gt
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0, 0.006, 0)
	game.view.level_root.add_child(mi)
	return mi

func _react(c: Dictionary, v: Vector2) -> void:
	var n: Node3D = c["node"]
	match c["kind"]:
		"crow":
			c["busy"] = 7.0
			_mode(c, "fly")
			_sound("flap", -10.0)
			_sound("crow", -9.0)
			var side := -1.0 if v.x > 0.0 else 1.0
			var to: Vector3 = c["home"] + Vector3(side * randf_range(1.0, 2.0), 3.2, -2.5)
			c["vel"] = to - n.position
			var tw := n.create_tween()
			tw.tween_property(n, "position", to, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void: n.visible = false)
		"cat":
			c["busy"] = 5.0
			_mode(c, "puff")                    # jumps up with its back arched and its fur on end, hissing
			_sound("hiss", -9.0)
			var spr: Sprite3D = c["spr"]
			var tw := spr.create_tween()
			tw.tween_property(spr, "position:y", 0.1, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(spr, "position:y", 0.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"rabbit":
			c["busy"] = 2.4
			_play(c, "ouch")
			if game.opt.voice:
				_sound("ouch", 0.0)
			_say(c, "哎哟！不可以射我啦！")

## The boxes it stands on, if it stands on boxes that can be knocked over (the stacked boxes in the snow act).
func _find_perch(c: Dictionary) -> void:
	c["looked"] = true
	var under: Array = []
	for b in get_tree().get_nodes_in_group("block"):
		var body := b as RigidBody2D
		if body == null:
			continue
		var shape := body.get_child(0) as CollisionShape2D
		var hh := 0.0
		if shape != null and shape.shape is RectangleShape2D:
			hh = (shape.shape as RectangleShape2D).size.y * 0.5
		if (body.position - Vector2(0, hh)).distance_to(c["at"]) < 50.0:
			under.append([body, body.position, body.rotation])
	c["perch"] = under

func _perch_moved(c: Dictionary) -> bool:
	if not c["looked"] or c["perch"] == null:
		return false
	for u in c["perch"]:
		if not is_instance_valid(u[0]):
			return true
		var body := u[0] as RigidBody2D
		if body.position.distance_to(u[1]) > 5.0 or absf(body.rotation - float(u[2])) > 0.08:
			return true
	return false

## Back to normal after the surprise.
func _calm(c: Dictionary) -> void:
	var n: Node3D = c["node"]
	if c["gone"]:
		return
	match c["kind"]:
		"crow":                  # flies back in and lands on its spot
			if _perch_moved(c):
				c["gone"] = true
				return
			n.visible = true
			n.position = c["home"] + Vector3(-1.5, 2.5, -1.5)
			c["vel"] = c["home"] - n.position
			_mode(c, "fly")
			var tw := n.create_tween()
			tw.tween_property(n, "position", c["home"], 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func() -> void: _mode(c, "stand"))
		"cat":
			_mode(c, "sleep")
		"rabbit":
			_play(c, "idle")
	var l: Label3D = c["label"]
	if l != null and is_instance_valid(l):
		l.queue_free()
	c["label"] = null

func _say(c: Dictionary, words: String) -> void:
	var l := Label3D.new()
	l.text = words
	l.font = game.font_ui
	l.font_size = 64
	l.pixel_size = 0.0016
	l.outline_size = 14
	l.modulate = Color("fff3d6")
	l.outline_modulate = Color(0.05, 0.04, 0.03, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 0.95, 0)
	(c["node"] as Node3D).add_child(l)
	l.scale = Vector3.ONE / (c["node"] as Node3D).scale.x
	c["label"] = l

func _sound(n: String, db: float) -> void:
	game._play(snd[n], db, randf_range(0.95, 1.05))

func _play(c: Dictionary, n: String) -> void:
	var a: AnimationPlayer = c["anim"]
	if a != null and a.has_animation(n):
		a.play(n, 0.15)

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for k in n.get_children():
		var a := _find_anim(k)
		if a != null:
			return a
	return null
