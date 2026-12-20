extends Node2D
## Test story: spawns physics bodies the way game code often does, into the current scene, and one
## through StoryRunner.spawn_parent_for().

## Bodies spawned into the current scene on start.
@export var start_count: int = 2
## Key presses that reached this story.
var keys_seen: int = 0


func _ready() -> void:
	for i: int in start_count:
		spawn_into_current_scene(Vector2(40 + i * 10, 8))
	var helper_body: StaticBody2D = _make_body(Vector2(-40, 0))
	helper_body.name = &"HelperBody"
	StoryRunner.spawn_parent_for(self).add_child(helper_body)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		keys_seen += 1


func spawn_into_current_scene(at: Vector2 = Vector2(0, 0)) -> String:
	get_tree().current_scene.add_child(_make_body(at))
	return "spawned at %s" % at


func _make_body(at: Vector2) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = at
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	body.add_child(shape)
	var marker: Polygon2D = Polygon2D.new()
	marker.polygon = PackedVector2Array([Vector2(-6, -6), Vector2(6, -6), Vector2(6, 6), Vector2(-6, 6)])
	marker.color = Color(0.95, 0.55, 0.25)
	body.add_child(marker)
	return body
