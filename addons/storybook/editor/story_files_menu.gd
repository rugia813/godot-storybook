@tool
extends EditorContextMenuPlugin
## FileSystem dock menu entries: "Run in Storybook" on a story scene, and "New Story…" in a folder's
## Create New menu. The plugin passes the actions in; this only decides when to offer them.

## Called with a story path.
var run_story: Callable
## Called with a folder path.
var new_story: Callable
## Which menu this instance fills: the file menu (false) or the Create New submenu (true).
var create_menu: bool = false


func _popup_menu(paths: PackedStringArray) -> void:
	if paths.size() != 1:
		return
	var path: String = paths[0]
	var theme: Theme = EditorInterface.get_editor_theme()
	if create_menu:
		add_context_menu_item("Story…", _on_new_story, theme.get_icon(&"PackedScene", &"EditorIcons"))
	elif path.ends_with(StoryCatalog.STORY_SUFFIX):
		add_context_menu_item("Run in Storybook", _on_run, theme.get_icon(&"Play", &"EditorIcons"))


func _on_run(paths: Variant) -> void:
	var list: PackedStringArray = PackedStringArray(paths)
	if list.size() == 1:
		run_story.call(list[0])


func _on_new_story(paths: Variant) -> void:
	var list: PackedStringArray = PackedStringArray(paths)
	if list.is_empty():
		return
	var path: String = list[0]
	new_story.call(path if path.ends_with("/") or DirAccess.dir_exists_absolute(path) else path.get_base_dir())
