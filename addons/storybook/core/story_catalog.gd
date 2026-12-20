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
## path, title and group (folder path relative to the root, "" at the top level).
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
			})


static func _compare_entries(a: Dictionary, b: Dictionary) -> bool:
	if a["group"] != b["group"]:
		return a["group"] < b["group"]
	return a["title"] < b["title"]
