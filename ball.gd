extends RigidBody2D
## The bronze bead the player launches.

signal bumped(body: Node)

const R := 14.0

var away := false

## True once the bead has flown off and then come back to the slingshot.
func came_back(home: Vector2) -> bool:
	var d := position.distance_to(home)
	if d > 200.0:
		away = true
	if not away:
		return false
	# a bead still rising high up was shot backwards on purpose, let it fly
	var rising := linear_velocity.y < -50.0 and position.y < home.y
	return d < 60.0 or (position.x < home.x + 50.0 and linear_velocity.x < 0.0 and not rising)

func _ready() -> void:
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = R
	cs.shape = sh
	add_child(cs)
	var m := PhysicsMaterial.new()
	m.bounce = 0.45
	m.friction = 0.35
	physics_material_override = m
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE     # a fast bead must not slip through a thin wall
	mass = 1.0
	lock_rotation = true
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false
	add_to_group("bead")
	collision_layer = 2
	collision_mask = 1
	body_entered.connect(func(b: Node) -> void: bumped.emit(b))

func _draw() -> void:
	paint(self, Vector2.ZERO)

static func paint(c: CanvasItem, p: Vector2) -> void:
	c.draw_circle(p, R, Color("4a3d30"))
	c.draw_circle(p, R - 2.0, Color("89735C"))
	c.draw_circle(p + Vector2(-3, -3), R * 0.55, Color("B4A28A"))
	c.draw_circle(p + Vector2(-5, -5), R * 0.22, Color("EFD8B8"))
