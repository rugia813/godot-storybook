class_name StoryDefinition
extends Node
## Adds Storybook settings to a scene. Place it directly under the scene root.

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
## Scenes offered in the scenario picker.
@export var scenarios: Array[PackedScene] = []
## Optional 2D design resolution. Zero uses the preview's native size.
@export var reference_resolution: Vector2i = Vector2i.ZERO
## Moves nodes the story adds to the current scene (bullets, debris, effects) into the story's viewport
## and frees them on replay. Off leaves them alone. Game code can call StoryRunner.spawn_parent_for() to
## spawn in the right place from the first frame.
@export var catch_spawned_nodes: bool = true

@export_group("3D Orbit Camera")
## Use Storybook's orbit camera as a fallback for the scene's own camera.
@export var use_orbit_camera: bool = false
@export var focus_point: Vector3 = Vector3.ZERO
@export_range(0.5, 500.0, 0.1, "or_greater", "suffix:m") var focus_distance: float = 10.0
@export_range(-89.0, 89.0, 0.5, "suffix:°") var focus_pitch_degrees: float = -20.0
@export_range(-180.0, 180.0, 0.5, "suffix:°") var focus_yaw_degrees: float = 0.0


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
