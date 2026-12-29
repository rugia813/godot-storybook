@tool
extends EditorPlugin
## Optional editor side of Storybook. Adds Project > Tools entries ("New Story…", "Run Storybook", "Run Current
## Scene in Storybook"), FileSystem menu entries, and a debugger plugin that reloads .tres files the browser
## saves and takes presets it sends. Nothing in the runtime addon depends on it.

const HOST_SCENE: String = "res://addons/storybook/ui/story_host.tscn"
const Settings = preload("res://addons/storybook/core/storybook_settings.gd")
const Playback = preload("res://addons/storybook/core/story_playback.gd")
const NewStoryDialog = preload("res://addons/storybook/editor/new_story_dialog.gd")
const DebuggerPlugin = preload("res://addons/storybook/editor/story_debugger_plugin.gd")
const FilesMenu = preload("res://addons/storybook/editor/story_files_menu.gd")

const MENU_NEW: String = "Storybook: New Story…"
const MENU_RUN: String = "Storybook: Run Storybook"
const MENU_RUN_CURRENT: String = "Storybook: Run Current Scene in Storybook"

var _dialog: NewStoryDialog
var _debugger: DebuggerPlugin
var _files_menu: FilesMenu
var _create_menu: FilesMenu


func _enter_tree() -> void:
	_register_settings()
	_dialog = NewStoryDialog.new()
	_dialog.story_created.connect(_on_story_created)
	EditorInterface.get_base_control().add_child(_dialog)
	add_tool_menu_item(MENU_NEW, open_new_story.bind(""))
	add_tool_menu_item(MENU_RUN, run_storybook.bind(""))
	add_tool_menu_item(MENU_RUN_CURRENT, run_current_scene)
	_debugger = DebuggerPlugin.new()
	_debugger.undo_redo = get_undo_redo()
	add_debugger_plugin(_debugger)
	_files_menu = FilesMenu.new()
	_files_menu.run_story = run_storybook
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM, _files_menu)
	_create_menu = FilesMenu.new()
	_create_menu.create_menu = true
	_create_menu.new_story = open_new_story
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM_CREATE, _create_menu)


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_NEW)
	remove_tool_menu_item(MENU_RUN)
	remove_tool_menu_item(MENU_RUN_CURRENT)
	remove_debugger_plugin(_debugger)
	remove_context_menu_plugin(_files_menu)
	remove_context_menu_plugin(_create_menu)
	_dialog.queue_free()


## Lists the browser's settings in Project Settings. Left there when the plugin is disabled: the browser
## reads them without it, and removing them would lose the project's values.
func _register_settings() -> void:
	if not ProjectSettings.has_setting(Playback.SETTING_START_MUTED):
		ProjectSettings.set_setting(Playback.SETTING_START_MUTED, Playback.DEFAULT_START_MUTED)
	ProjectSettings.set_initial_value(Playback.SETTING_START_MUTED, Playback.DEFAULT_START_MUTED)
	ProjectSettings.set_as_basic(Playback.SETTING_START_MUTED, true)


## The debugger plugin, for tests.
func get_debugger_plugin() -> DebuggerPlugin:
	return _debugger


## Opens the New Story dialog with `folder` filled in (the stories root when empty).
func open_new_story(folder: String) -> void:
	_dialog.open_in(folder)


## Plays the story browser; with a story path it opens that story (handed over through the settings file).
func run_storybook(story_path: String) -> void:
	var settings: Settings = Settings.new()
	settings.load_file()
	settings.launch_story = story_path
	settings.save_file()
	EditorInterface.play_custom_scene(HOST_SCENE)


## Plays the story browser on the scene open in the editor, when that scene is a story.
func run_current_scene() -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path.is_empty():
		_warn("Save the scene first, then run it in Storybook.")
		return
	if not is_story(root):
		_warn("%s is not a story: add a StoryDefinition below its root." % root.scene_file_path.get_file())
		return
	run_storybook(root.scene_file_path)


## Whether the story browser can run this scene root (a StoryDefinition, or a legacy story root).
static func is_story(root: Node) -> bool:
	return StoryDefinition.find_in(root) != null or root is StoryScene or root is UIStoryScene


func _on_story_created(path: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(path)
	EditorInterface.open_scene_from_path(path)
	EditorInterface.edit_node(StoryDefinition.find_in(EditorInterface.get_edited_scene_root()))


func _warn(text: String) -> void:
	push_warning("Storybook: " + text)
	EditorInterface.get_editor_toaster().push_toast("Storybook: " + text, EditorToaster.SEVERITY_WARNING)
