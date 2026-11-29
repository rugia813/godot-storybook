class_name StoryOrbitCamera
extends Camera3D
## Default camera of the story browser: right mouse orbits, middle mouse pans, the wheel zooms and
## F refocuses. Only reacts to input while it is the current camera.

const MIN_DISTANCE: float = 0.3
const MAX_PITCH: float = deg_to_rad(89.0)

## Orbit speed in radians per pixel.
@export_range(0.0005, 0.02, 0.0005) var orbit_sensitivity: float = 0.005
## Wheel zoom: share of the distance changed per notch.
@export_range(0.01, 0.5, 0.01) var zoom_step: float = 0.1

var _target: Vector3 = Vector3.ZERO
var _distance: float = 10.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _home_target: Vector3 = Vector3.ZERO
var _home_distance: float = 10.0
var _home_yaw: float = 0.0
var _home_pitch: float = 0.0


## Places the camera and remembers the view as the one F returns to.
func frame(target: Vector3, distance: float, pitch_degrees: float, yaw_degrees: float) -> void:
	_home_target = target
	_home_distance = maxf(distance, MIN_DISTANCE)
	_home_pitch = clampf(deg_to_rad(pitch_degrees), -MAX_PITCH, MAX_PITCH)
	_home_yaw = deg_to_rad(yaw_degrees)
	refocus()


func refocus() -> void:
	_target = _home_target
	_distance = _home_distance
	_pitch = _home_pitch
	_yaw = _home_yaw
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if not current:
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_yaw -= motion.relative.x * orbit_sensitivity
			_pitch = clampf(_pitch - motion.relative.y * orbit_sensitivity, -MAX_PITCH, MAX_PITCH)
			_apply()
		elif motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var pan_scale: float = _distance * 0.0015
			_target += (-basis.x * motion.relative.x + basis.y * motion.relative.y) * pan_scale
			_apply()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(_distance * (1.0 - zoom_step), MIN_DISTANCE)
			_apply()
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance *= 1.0 + zoom_step
			_apply()
	elif event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and not key.echo and key.keycode == KEY_F:
			refocus()


func _apply() -> void:
	var orientation: Basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0), EULER_ORDER_YXZ)
	transform = Transform3D(orientation, _target + orientation.z * _distance)
