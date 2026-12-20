@tool
extends EditorDebuggerPlugin
## Receives the running story browser's messages (core/story_editor_link.gd): reloads .tres files it saved, so
## the editor never writes a stale copy over them, and adds presets it sends to the story's StoryDefinition.

const PREFIX: String = "storybook"

## For undoable edits to open scenes; set by the plugin.
var undo_redo: EditorUndoRedoManager


func _has_capture(capture: String) -> bool:
	return capture == PREFIX


func _capture(message: String, data: Array, _session_id: int) -> bool:
	match message:
		PREFIX + ":saved":
			if data.size() == 1:
				reload_files(PackedStringArray(data[0]))
			return true
		PREFIX + ":add_preset":
			if data.size() == 2 and data[0] is String and data[1] is Dictionary:
				add_preset(data[0], data[1])
			return true
	return false


## Reloads these resource files from disk into the copies the editor holds (and its inspector shows).
func reload_files(paths: PackedStringArray) -> void:
	for path: String in paths:
		if not path.begins_with("res://"):
			continue
		if ResourceLoader.has_cached(path):
			ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
		EditorInterface.get_resource_filesystem().update_file(path)
	if not paths.is_empty():
		_toast("Storybook: reloaded %s." % ", ".join(Array(paths).map(func(path: String) -> String: return path.get_file())))


## Opens the story scene and adds a preset holding `values` to its StoryDefinition, as an undoable edit (the
## scene is left unsaved). Returns the preset, or null when the scene has no StoryDefinition node.
func add_preset(story_path: String, values: Dictionary) -> StoryPreset:
	if not ResourceLoader.exists(story_path):
		_toast("Storybook: %s does not exist." % story_path, EditorToaster.SEVERITY_WARNING)
		return null
	EditorInterface.open_scene_from_path(story_path)
	var root: Node = EditorInterface.get_edited_scene_root()
	var definition: StoryDefinition = StoryDefinition.find_in(root) if root != null and root.scene_file_path == story_path else null
	if definition == null:
		_toast("Storybook: %s has no StoryDefinition node to keep presets in." % story_path.get_file(),
			EditorToaster.SEVERITY_WARNING)
		return null
	var preset: StoryPreset = StoryPreset.new()
	preset.name = _unused_name(definition)
	preset.values = values.duplicate(true)
	var presets: Array[StoryPreset] = definition.presets.duplicate()
	presets.append(preset)
	if undo_redo != null:
		undo_redo.create_action("Add story preset")
		undo_redo.add_do_property(definition, &"presets", presets)
		undo_redo.add_undo_property(definition, &"presets", definition.presets)
		undo_redo.commit_action()
	else:
		definition.presets = presets
	EditorInterface.edit_node(definition)
	_toast("Storybook: added \"%s\" to %s. Rename it in the inspector, then save the scene." % [preset.name,
		story_path.get_file()])
	return preset


func _unused_name(definition: StoryDefinition) -> String:
	var taken: PackedStringArray = []
	for preset: StoryPreset in definition.presets:
		if preset != null:
			taken.append(preset.name)
	var number: int = definition.presets.size() + 1
	while taken.has("Preset %d" % number):
		number += 1
	return "Preset %d" % number


func _toast(text: String, severity: EditorToaster.Severity = EditorToaster.SEVERITY_INFO) -> void:
	print(text)
	EditorInterface.get_editor_toaster().push_toast(text, severity)
