class_name UIStoryScene
extends Control
## Root script of a UI story: a story whose subject is 2D UI instead of a 3D scene. It carries the same
## metadata as StoryScene (GDScript has no multiple inheritance, so the four fields are repeated here;
## StoryRoot reads either type). The browser plays it at a fixed resolution, letterboxed, and lets the
## mouse and keyboard reach the UI after the story has set up its scenario. Name the file <name>.story.tscn.

## Display name; empty derives it from the file name.
@export var title: String = ""
## What this story shows, listed in the inspector.
@export_multiline var description: String = ""
## Seconds before the browser replays the story; 0 never auto-replays.
@export_range(0.0, 600.0, 0.1, "or_greater", "suffix:s") var duration: float = 0.0
## Values the inspector can edit.
@export var params: Array[StoryParam] = []
## Default design resolution; the browser's resolution menu can override it.
@export var reference_resolution: Vector2i = Vector2i(1920, 1080)
## Supporting UI story scenes offered by this catalog entry, in picker order.
@export var scenarios: Array[PackedScene] = []


func get_title() -> String:
	if not title.is_empty():
		return title
	return scene_file_path.get_file().trim_suffix(".tscn").trim_suffix(".story").capitalize()
class_name UIStoryScene
extends Control
## Root script of a UI story: a story whose subject is 2D UI instead of a 3D scene. It carries the same
## metadata as StoryScene (GDScript has no multiple inheritance, so the four fields are repeated here;
## StoryRoot reads either type). The browser plays it at a fixed resolution, letterboxed, and lets the
## mouse and keyboard reach the UI after the story has set up its scenario. Name the file <name>.story.tscn.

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
## Default design resolution; the browser's resolution menu can override it.
@export var reference_resolution: Vector2i = Vector2i(1920, 1080)


func get_title() -> String:
	if not title.is_empty():
		return title
	return scene_file_path.get_file().trim_suffix(".tscn").trim_suffix(".story").capitalize()
