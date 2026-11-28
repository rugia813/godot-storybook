class_name StoryScene
extends Node3D
## Root script of every story scene. A story is a small self-contained scene that shows one thing;
## the story browser loads it, replays it and edits its params. Name the file <name>.story.tscn.

## Display name; empty derives it from the file name.
@export var title: String = ""
## What this story shows, listed in the inspector.
@export_multiline var description: String = ""
## Seconds before the browser replays the story; 0 never auto-replays.
@export_range(0.0, 600.0, 0.1, "or_greater", "suffix:s") var duration: float = 0.0
## Values the inspector can edit.
@export var params: Array[StoryParam] = []
## Buttons the inspector lists; each calls a method on a node in the story.
@export var actions: Array[StoryAction] = []
@export_group("Camera")
## Point the default orbit camera looks at.
@export var focus_point: Vector3 = Vector3.ZERO
## Distance of the default orbit camera from the focus point.
@export_range(0.5, 500.0, 0.1, "or_greater", "suffix:m") var focus_distance: float = 10.0
## Pitch of the default orbit camera; negative looks down.
@export_range(-89.0, 89.0, 0.5, "suffix:°") var focus_pitch_degrees: float = -20.0
## Yaw of the default orbit camera; 0 views the focus point from +Z, 90 from +X.
@export_range(-180.0, 180.0, 0.5, "suffix:°") var focus_yaw_degrees: float = 0.0


func get_title() -> String:
	if not title.is_empty():
		return title
	return scene_file_path.get_file().trim_suffix(".tscn").trim_suffix(".story").capitalize()
