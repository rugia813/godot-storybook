extends RefCounted
## Messages from a running story browser to the Godot editor, over the debugger connection. They only go out
## when the game was started from an editor that has the Storybook plugin enabled; otherwise every call does
## nothing, so the browser works the same without the plugin.
##
## Messages (the editor's EditorDebuggerPlugin captures the "storybook" prefix):
## - "storybook:saved" [paths: PackedStringArray]: these .tres files were written; reload them.
## - "storybook:add_preset" [story_path: String, values: Dictionary]: add a StoryPreset with these values
##   to the story's StoryDefinition.

const PREFIX: String = "storybook"
const PLUGIN_CONFIG: String = "res://addons/storybook/plugin.cfg"


## True when an editor with the Storybook plugin is listening.
static func is_available() -> bool:
	if not EngineDebugger.is_active():
		return false
	var enabled: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray())
	return enabled.has(PLUGIN_CONFIG)


## Tells the editor that these files changed on disk. Returns whether the message was sent.
static func send_saved(paths: PackedStringArray) -> bool:
	if paths.is_empty() or not is_available():
		return false
	EngineDebugger.send_message(PREFIX + ":saved", [paths])
	return true


## Asks the editor to add a preset with `values` (param key to value) to the story at `story_path`.
## Returns whether the message was sent.
static func send_preset(story_path: String, values: Dictionary) -> bool:
	if story_path.is_empty() or not is_available():
		return false
	EngineDebugger.send_message(PREFIX + ":add_preset", [story_path, values])
	return true
