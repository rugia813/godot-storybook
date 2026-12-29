extends RefCounted
## Pause, speed and sound of the story browser. These are engine-wide (SceneTree.paused,
## Engine.time_scale, the master audio bus), the same switches a game's own pause uses; start() records
## their values and stop() puts them back.

## Project setting: whether the browser opens with story sound off. The sound button still switches it.
const SETTING_START_MUTED: String = "storybook/start_muted"
const DEFAULT_START_MUTED: bool = true

var _tree: SceneTree
var _previous_paused: bool = false
var _previous_time_scale: float = 1.0
var _previous_master_mute: bool = false


static func starts_muted() -> bool:
	return bool(ProjectSettings.get_setting(SETTING_START_MUTED, DEFAULT_START_MUTED))


func start(tree: SceneTree) -> void:
	_tree = tree
	_previous_paused = tree.paused
	_previous_time_scale = Engine.time_scale
	_previous_master_mute = AudioServer.is_bus_mute(0)


func stop() -> void:
	if _tree == null:
		return
	_tree.paused = _previous_paused
	Engine.time_scale = _previous_time_scale
	AudioServer.set_bus_mute(0, _previous_master_mute)
	_tree = null


func is_paused() -> bool:
	return _tree != null and _tree.paused


func set_paused(paused: bool) -> void:
	if _tree != null:
		_tree.paused = paused


func set_speed(speed: float) -> void:
	Engine.time_scale = speed


## Flat and positional sounds on every story bus reach the master mix, so muting it silences the story.
func set_sound_enabled(enabled: bool) -> void:
	AudioServer.set_bus_mute(0, not enabled)
