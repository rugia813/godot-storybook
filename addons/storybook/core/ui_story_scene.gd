class_name UIStoryScene
extends Control
## Legacy root for Control-based stories, still supported: the browser reads its exports into a StoryDefinition
## (see story_legacy_roots.gd). New stories add a StoryDefinition child to any root instead.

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
## Buttons the inspector lists; each calls a method on a node in the story.
@export var actions: Array[StoryAction] = []


func get_title() -> String:
	if not title.is_empty():
		return title
	return scene_file_path.get_file().trim_suffix(".tscn").trim_suffix(".story").capitalize()
