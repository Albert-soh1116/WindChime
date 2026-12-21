extends Node2D
## Song-style bronze wind chime: swing and hit zone. The 3D model is in view3d.gd.
## The node's origin is the hook under the eave. It swings when the bead hits it.

signal rung(body: Node)

var lit := true          # may be hit now
var done := false        # already rung
var home_pos := Vector2.ZERO
var travel := Vector2.ZERO
var period := 6.0
var cord := 100.0   # hook to canopy
var hit_size := Vector2(84, 64)  # set by main.gd (CHIME_HIT)
var wind := 0.0     # sideways push from the level's wind
var angle := 0.0
var ang_vel := 0.0
var t := 0.0
var quiet_test := false   # solver: hundreds of test beads must not push the chime about
var struck := 0.0   # last push, read once by view3d.gd
var swing_left := 0.75   # how far it may swing (radians): a wall next to it stops it (set by main.gd)
var swing_right := 0.75
var stir_t := 0.0     # the mouse brushed it a moment ago

func _ready() -> void:
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitorable = false
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = hit_size
	cs.shape = sh
	cs.position = Vector2(0, cord + 34)
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(_on_body_entered)

## Where the bells are, for ring effects.
func bell_center() -> Vector2:
	return global_position + Vector2(0, cord + 40).rotated(rotation)

## dir 1 = pushed to the right, -1 = to the left. (On screen a positive angle swings the bells to the left.)
func hit(dir: float, strength := 1.0) -> void:
	ang_vel -= dir * 1.9 * strength
	struck = dir * strength

func _on_body_entered(body: Node) -> void:
	var v := Vector2.ZERO
	if body is RigidBody2D:
		v = body.linear_velocity
	if quiet_test:
		rung.emit(body)
		return
	# the chime swings the way the bead was flying; a bead that drops from above moves it only a little
	hit(1.0 if v.x >= 0.0 else -1.0, clampf(absf(v.x) / 650.0, 0.3, 1.25))
	# a bell that is already rung, or not shining yet, only tinkles: the bead flies on as the aim line shows
	if body is RigidBody2D and lit:
		_bounce.call_deferred(body, v)
	rung.emit(body)

## The bead knocks against the bronze and falls away, it does not fly through.
func _bounce(body: RigidBody2D, v: Vector2) -> void:
	if not is_instance_valid(body):
		return
	var back := -1.0 if v.x >= 0.0 else 1.0           # the side the bead came from
	var on_side := (body.global_position.x - bell_center().x) * back > 0.0
	var n := Vector2(back * 0.9, -0.44) if on_side else Vector2(back * 0.5, -0.87)
	v = (v - n * minf(v.dot(n), 0.0) * 1.35) * 0.6
	v.x = back * maxf(absf(v.x) * 0.6, 80.0)
	body.linear_velocity = v

func _process(delta: float) -> void:
	t += delta
	var gust := wind * 0.0025 * (1.0 + 0.6 * sin(t * 1.7) + 0.3 * sin(t * 4.3))
	ang_vel += (-6.0 * sin(angle) - 1.1 * ang_vel - gust) * delta
	angle += ang_vel * delta
	# a positive angle swings the bells to the left: they knock against a wall and come back
	if angle > swing_left:
		angle = swing_left
		ang_vel = -absf(ang_vel) * 0.3
	elif angle < -swing_right:
		angle = -swing_right
		ang_vel = absf(ang_vel) * 0.3
	rotation = angle
	stir_t = maxf(0.0, stir_t - delta)

## The mouse runs through the bells: a soft push, not a hit.
func stir(dir: float) -> bool:
	if stir_t > 0.0:
		return false
	stir_t = 0.45
	hit(dir, 0.35)
	return true
