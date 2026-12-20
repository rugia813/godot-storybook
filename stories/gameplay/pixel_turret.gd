extends Node2D
## A pixel-art turret on a 320×180 field that fires bullets into the current scene, the way game code
## usually spawns them. The story browser catches those bullets into the preview and frees them on replay.

const FIELD: Rect2i = Rect2i(0, 0, 320, 180)
const CELL: int = 8
const GROUND_Y: int = 152
const SKY: Color = Color(0.09, 0.11, 0.18)
const GROUND: Color = Color(0.2, 0.16, 0.14)
const GROUND_EDGE: Color = Color(0.42, 0.33, 0.24)
const BODY: Color = Color(0.36, 0.55, 0.62)
const BODY_DARK: Color = Color(0.2, 0.32, 0.38)
const BARREL: Color = Color(0.78, 0.84, 0.86)

const BULLET_SCRIPT: GDScript = preload("res://stories/gameplay/pixel_bullet.gd")

## Seconds between shots.
@export_range(0.05, 2.0, 0.05, "suffix:s") var fire_interval: float = 0.5
## Bullet speed in pixels per second.
@export_range(20.0, 400.0, 10.0, "suffix:px/s") var bullet_speed: float = 120.0
## Turret position in 8-pixel cells from the field's top-left corner.
@export var turret_cell: Vector2i = Vector2i(4, 17)
## Bullet colour.
@export var bullet_color: Color = Color(1.0, 0.78, 0.3)

var _cooldown: float = 0.0


func _process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = fire_interval
		fire()
	queue_redraw()


## Fires one bullet; returns a note for the inspector.
func fire() -> String:
	var bullet: Node2D = BULLET_SCRIPT.new()
	bullet.position = Vector2(_muzzle())
	bullet.set(&"velocity", Vector2(bullet_speed, 0.0))
	bullet.set(&"color", bullet_color)
	bullet.set(&"bounds", Rect2(FIELD))
	get_tree().current_scene.add_child(bullet)
	return "Fired from %s" % _muzzle()


func _muzzle() -> Vector2i:
	return turret_cell * CELL + Vector2i(14, -6)


func _draw() -> void:
	draw_rect(Rect2(FIELD), SKY)
	draw_rect(Rect2(0, GROUND_Y, FIELD.size.x, FIELD.size.y - GROUND_Y), GROUND)
	draw_rect(Rect2(0, GROUND_Y, FIELD.size.x, 1), GROUND_EDGE)
	var base: Vector2i = turret_cell * CELL
	draw_rect(Rect2(base + Vector2i(0, -8), Vector2i(12, 8)), BODY_DARK)
	draw_rect(Rect2(base + Vector2i(1, -7), Vector2i(10, 4)), BODY)
	draw_rect(Rect2(base + Vector2i(8, -7), Vector2i(6, 2)), BARREL)
