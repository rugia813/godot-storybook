extends Node2D

const COURSE: Rect2 = Rect2(-336.0, -176.0, 672.0, 352.0)
const START: Vector2 = Vector2(-248.0, 0.0)
const GOAL: Vector2 = Vector2(244.0, 0.0)
const PLAYER_COLOR: Color = Color(0.35, 0.87, 0.74)
const GOAL_COLOR: Color = Color(0.98, 0.72, 0.36)

@export_range(60.0, 420.0, 10.0, "suffix:px/s") var move_speed: float = 220.0

@onready var _player: CharacterBody2D = %Player
@onready var _barrier: StaticBody2D = %Barrier

var _destination: Vector2 = START
var _finished: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var click: InputEventMouseButton = make_input_local(event)
		var target: Vector2 = click.position
		if COURSE.grow(-16.0).has_point(target):
			_destination = target
			queue_redraw()
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var previous_position: Vector2 = _player.position
	_player.velocity = (_destination - _player.position).limit_length(move_speed * delta) / delta
	_player.move_and_slide()
	if _player.position != previous_position:
		_finished = _player.position.distance_to(GOAL) < 32.0
		queue_redraw()


func _draw() -> void:
	draw_rect(COURSE, Color(0.055, 0.10, 0.14))
	for x: int in range(-320, 328, 32):
		draw_line(Vector2(x, -176), Vector2(x, 176), Color(0.09, 0.16, 0.21))
	for y: int in range(-160, 170, 32):
		draw_line(Vector2(-336, y), Vector2(336, y), Color(0.09, 0.16, 0.21))
	draw_rect(COURSE, Color(0.23, 0.37, 0.45), false, 2.0)
	draw_rect(Rect2(_barrier.position - Vector2(24, 96), Vector2(48, 192)), Color(0.25, 0.37, 0.49))
	var goal_color: Color = PLAYER_COLOR if _finished else GOAL_COLOR
	draw_circle(GOAL, 24.0, goal_color.darkened(0.67), true, -1.0, true)
	draw_arc(GOAL, 24.0, 0, TAU, 48, goal_color, 2.0, true)
	draw_circle(_destination, 4.0, Color(0.72, 0.82, 0.90), false, 1.0, true)
	draw_circle(_player.position, 16.0, PLAYER_COLOR, true, -1.0, true)
	draw_circle(_player.position, 5.0, PLAYER_COLOR.darkened(0.50), true, -1.0, true)
