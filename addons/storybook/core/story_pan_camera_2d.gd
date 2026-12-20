class_name StoryPanCamera2D
extends Camera2D
## Preview camera for 2D stories: right or middle drag pans, the wheel zooms and F returns to the framed
## view. With integer_zoom (pixel-perfect previews) the zoom moves in whole steps and the position stays
## on whole pixels. Only reacts to input while it is enabled and current.

const MIN_ZOOM: float = 0.1
const MAX_ZOOM: float = 32.0

## Wheel zoom factor per notch when not in whole steps.
@export_range(1.05, 2.0, 0.05) var zoom_factor: float = 1.25
## Zoom in whole steps (1×, 2×, 3×…) and keep the position on whole pixels.
@export var integer_zoom: bool = false:
	set(value):
		integer_zoom = value
		_apply()

var _point: Vector2 = Vector2.ZERO
var _zoom_level: float = 1.0
var _home_point: Vector2 = Vector2.ZERO
var _home_zoom: float = 1.0


func _init() -> void:
	enabled = false


## Centres on `point` at `zoom_level` and remembers the view as the one F returns to.
func frame(point: Vector2, zoom_level: float) -> void:
	_home_point = point
	_home_zoom = zoom_level
	refocus()


func refocus() -> void:
	_point = _home_point
	_zoom_level = _home_zoom
	_apply()


## The zoom actually used: whole steps from 1× when integer_zoom is on.
func get_zoom_level() -> float:
	var level: float = clampf(_zoom_level, MIN_ZOOM, MAX_ZOOM)
	return maxf(1.0, roundf(level)) if integer_zoom else level


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not is_current():
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if motion.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_point -= motion.relative / get_zoom_level()
			_apply()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_level = get_zoom_level() + 1.0 if integer_zoom else _zoom_level * zoom_factor
			_apply()
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_level = get_zoom_level() - 1.0 if integer_zoom else _zoom_level / zoom_factor
			_apply()
	elif event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and not key.echo and key.keycode == KEY_F:
			refocus()


func _apply() -> void:
	_zoom_level = clampf(_zoom_level, MIN_ZOOM, MAX_ZOOM)
	var level: float = get_zoom_level()
	zoom = Vector2(level, level)
	position = _point.round() if integer_zoom else _point
