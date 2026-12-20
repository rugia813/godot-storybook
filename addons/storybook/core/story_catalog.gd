class_name StoryCatalog
extends RefCounted
## Finds story scenes (<name>.story.tscn) under the stories root without loading them.

const SETTING_STORIES_ROOT: String = "storybook/stories_root"
const DEFAULT_STORIES_ROOT: String = "res://stories"
const STORY_SUFFIX: String = ".story.tscn"
const THUMBNAIL_DIRECTORY: String = "res://addons/storybook/.thumbnails"


static func get_stories_root() -> String:
	return str(ProjectSettings.get_setting(SETTING_STORIES_ROOT, DEFAULT_STORIES_ROOT))


static func thumbnail_path(story_path: String) -> String:
	return THUMBNAIL_DIRECTORY.path_join(story_path.sha256_text() + ".webp")


## Every story under root (the stories root when empty), sorted by group then title. Each entry has
## path, title, group (folder path relative to the root, "" at the top level) and type (read_root_type).
static func scan(root: String = "") -> Array[Dictionary]:
	if root.is_empty():
		root = get_stories_root()
	var entries: Array[Dictionary] = []
	_scan_directory(root, "", entries)
	sort_entries(entries)
	return entries


## Replaces entry titles with remembered ones (path to title), then re-sorts. The catalog derives titles
## from file names without loading scenes; the browser remembers each story's real title once it ran.
static func apply_titles(entries: Array[Dictionary], titles: Dictionary) -> void:
	for entry: Dictionary in entries:
		if titles.has(entry["path"]):
			entry["title"] = titles[entry["path"]]
	sort_entries(entries)


## Adds what the browser remembered about stories (path to {type, scenarios, presets}) to their entries.
static func apply_info(entries: Array[Dictionary], info: Dictionary) -> void:
	for entry: Dictionary in entries:
		var known: Dictionary = info.get(entry["path"], {})
		for key: String in known:
			if key != "type" or not String(known[key]).is_empty():
				entry[key] = known[key]


## "2D", "UI" or "3D" from the root node's class in a text scene, "" when it can't tell (an inherited or
## binary scene, a plain Node root) without loading it.
static func read_root_type(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	while not file.eof_reached():
		var line: String = file.get_line()
		if not line.begins_with("[node "):
			continue
		var at: int = line.find(" type=\"")
		if at < 0:
			return ""
		var start: int = at + 7
		return _type_of_class(line.substr(start, line.find("\"", start) - start))
	return ""


static func _type_of_class(class_text: String) -> String:
	if class_text.is_empty() or not ClassDB.class_exists(class_text):
		return ""
	if class_text == "Control" or ClassDB.is_parent_class(class_text, "Control"):
		return "UI"
	if class_text == "Node3D" or ClassDB.is_parent_class(class_text, "Node3D"):
		return "3D"
	if class_text == "Node2D" or ClassDB.is_parent_class(class_text, "CanvasItem"):
		return "2D"
	return ""


## Sorts entries by group, then title.
static func sort_entries(entries: Array[Dictionary]) -> void:
	entries.sort_custom(_compare_entries)


static func _scan_directory(directory: String, group: String, entries: Array[Dictionary]) -> void:
	for file: String in ResourceLoader.list_directory(directory):
		if file.ends_with("/"):
			var folder: String = file.trim_suffix("/")
			_scan_directory(directory.path_join(folder), folder if group.is_empty() else group + "/" + folder, entries)
		elif file.ends_with(STORY_SUFFIX):
			entries.append({
				"path": directory.path_join(file),
				"title": file.trim_suffix(STORY_SUFFIX).capitalize(),
				"group": group,
				"type": read_root_type(directory.path_join(file)),
			})


static func _compare_entries(a: Dictionary, b: Dictionary) -> bool:
	if a["group"] != b["group"]:
		return a["group"] < b["group"]
	return a["title"] < b["title"]
