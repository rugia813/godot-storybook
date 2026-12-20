@tool
class_name StoryDefinition
extends Node
## Makes its parent scene a story: place it directly under the scene root. The root keeps its own type and
## script. Holds everything the story browser needs: title, description, editable params, action buttons,
## presets, scenarios, the preview's design resolution and camera.

## Which camera the preview uses.
enum PreviewCamera {
	## The story's own camera (or none).
	SCENE,
	## Storybook's orbit camera for 3D: right drag orbits, middle drag pans, wheel zooms, F refocuses.
	ORBIT_3D,
	## Storybook's pan camera for 2D: right or middle drag pans, wheel zooms, F refocuses.
	PAN_2D,
}

## Whether the preview scales by whole numbers only (sharp, even pixels).
enum PixelPerfect {
	## Follow the view bar's Pixel-perfect toggle; it defaults to on when the project uses integer stretch
	## or nearest texture filtering.
	INHERIT,
	ON,
	OFF,
}

## Display name. Empty derives it from the scene filename.
@export var title: String = ""
## Description shown in the inspector.
@export_multiline var description: String = ""
## Seconds before auto-replay. Zero disables the timer.
@export_range(0.0, 600.0, 0.1, "or_greater", "suffix:s") var duration: float = 0.0
## Values the inspector can edit.
@export var params: Array[StoryParam] = []
## Actions the inspector can run.
@export var actions: Array[StoryAction] = []
## Named sets of param values offered in the preset picker; choosing one replays the story with them.
@export var presets: Array[StoryPreset] = []
## Scenes offered in the scenario picker; this scene then only lists them.
@export var scenarios: Array[PackedScene] = []
## 2D design resolution. Zero uses the preview's native size (or the project's window size when
## pixel-perfect).
@export var reference_resolution: Vector2i = Vector2i.ZERO
## Integer-only scaling of the preview.
@export var pixel_perfect: PixelPerfect = PixelPerfect.INHERIT
## Moves nodes the story adds to the current scene (bullets, debris, effects) into the story's viewport
## and frees them on replay. Off leaves them alone. Game code can call StoryRunner.spawn_parent_for() to
## spawn in the right place from the first frame.
@export var catch_spawned_nodes: bool = true

@export_group("Preview Camera")
## Camera the preview uses.
@export var preview_camera: PreviewCamera = PreviewCamera.SCENE
## Point the 2D pan camera centres on.
@export var focus_point_2d: Vector2 = Vector2.ZERO
## Starting zoom of the 2D pan camera (rounded to whole steps when pixel-perfect).
@export_range(0.1, 32.0, 0.1, "or_greater", "suffix:×") var focus_zoom: float = 1.0
## Point the 3D orbit camera looks at.
@export var focus_point: Vector3 = Vector3.ZERO
## Distance of the 3D orbit camera from its focus point.
@export_range(0.5, 500.0, 0.1, "or_greater", "suffix:m") var focus_distance: float = 10.0
## Pitch of the 3D orbit camera; negative looks down.
@export_range(-89.0, 89.0, 0.5, "suffix:°") var focus_pitch_degrees: float = -20.0
## Yaw of the 3D orbit camera; 0 views the focus point from +Z, 90 from +X.
@export_range(-180.0, 180.0, 0.5, "suffix:°") var focus_yaw_degrees: float = 0.0
## Deprecated: same as preview_camera = ORBIT_3D, kept so older stories keep their camera.
@export var use_orbit_camera: bool = false


## The StoryDefinition directly under `story_root`, or null. Legacy roots (StoryScene, UIStoryScene) get one
## built by the browser when it loads them.
static func find_in(story_root: Node) -> StoryDefinition:
	if story_root == null:
		return null
	for child: Node in story_root.get_children():
		if child is StoryDefinition:
			return child
	return null


## The display name: `title`, or one derived from the story scene's file name.
func get_title() -> String:
	if not title.is_empty():
		return title
	var root: Node = get_parent()
	var path: String = root.scene_file_path if root != null else ""
	return path.get_file().trim_suffix(".tscn").trim_suffix(".story").capitalize()


## The camera the preview uses, counting the deprecated use_orbit_camera.
func get_preview_camera() -> PreviewCamera:
	if preview_camera == PreviewCamera.SCENE and use_orbit_camera:
		return PreviewCamera.ORBIT_3D
	return preview_camera


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []
	var root: Node = get_parent()
	if root == null or (owner != null and root != owner):
		warnings.append("Place the StoryDefinition directly under the scene root.")
		return warnings
	var keys: Dictionary = {}
	for index: int in params.size():
		var param: StoryParam = params[index]
		if param == null:
			continue
		keys[String(param.get_key())] = true
		var problem: String = param.describe_problem(root)
		if not problem.is_empty():
			warnings.append("Param %d (%s): %s" % [index, param.get_display_label(), problem])
	for index: int in actions.size():
		var action: StoryAction = actions[index]
		if action != null and root.get_node_or_null(action.target_node) == null:
			warnings.append("Action %d (%s): no node at '%s'." % [index, action.get_display_label(), action.target_node])
	for preset: StoryPreset in presets:
		if preset == null:
			continue
		for key: Variant in preset.values:
			if not keys.has(String(key)):
				warnings.append("Preset '%s' sets '%s', which no param has as its key." % [preset.name, key])
	return warnings
