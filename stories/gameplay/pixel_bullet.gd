extends Node2D
## A 2×2 pixel bullet that flies in a straight line and frees itself when it leaves its bounds.

## Pixels per second.
var velocity: Vector2 = Vector2.ZERO
var color: Color = Color.WHITE
## Area the bullet lives in, in its parent's coordinates.
var bounds: Rect2 = Rect2(0, 0, 320, 180)


func _process(delta: float) -> void:
	position += velocity * delta
	if not bounds.has_point(position):
		queue_free()
	queue_redraw()


func _draw() -> void:
	# Snap to whole pixels so the bullet never straddles two.
	draw_rect(Rect2(position.round() - position, Vector2(2, 2)), color)
