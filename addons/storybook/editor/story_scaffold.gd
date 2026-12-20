@tool
extends RefCounted
## Writes a new, empty story scene: a root node of the chosen type with a StoryDefinition below it.
## Used by the editor plugin's "New Story…" dialog; it needs no editor, so tests call it directly.

## Root node types offered for a new story.
const ROOT_TYPES: PackedStringArray = ["Node2D", "Control", "Node3D"]


## File name (without the .story.tscn suffix) for a story title: lower case, words joined by underscores.
static func file_name_for(title: String) -> String:
	var words: RegEx = RegEx.create_from_string("[^\\p{L}\\p{N}]+")
	return words.sub(title.strip_edges().to_lower(), "_", true).trim_prefix("_").trim_suffix("_")


## Where a story with this title goes in `folder`.
static func story_path(folder: String, title: String) -> String:
	return folder.path_join(file_name_for(title) + StoryCatalog.STORY_SUFFIX)


## Why a story can't be made with these inputs, or "" when it can.
static func describe_problem(folder: String, title: String, root_type: String) -> String:
	if not folder.begins_with("res://"):
		return "The folder must be a res:// path."
	if file_name_for(title).is_empty():
		return "Give the story a title."
	if not ROOT_TYPES.has(root_type):
		return "Unknown root type %s." % root_type
	var path: String = story_path(folder, title)
	if FileAccess.file_exists(path) or ResourceLoader.exists(path):
		return "%s already exists." % path
	return ""


## Writes the story scene and returns its path, or "" on failure (with the reason pushed as an error).
static func create(folder: String, title: String, root_type: String, description: String = "") -> String:
	var problem: String = describe_problem(folder, title, root_type)
	if not problem.is_empty():
		push_error("Storybook: " + problem)
		return ""
	var path: String = story_path(folder, title)
	var file_name: String = file_name_for(title)
	var root: Node = ClassDB.instantiate(root_type)
	root.name = file_name.to_pascal_case().validate_node_name()
	if root is Control:
		(root as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var definition: StoryDefinition = StoryDefinition.new()
	definition.name = &"StoryDefinition"
	# An empty title follows the file name; only store one that says something else.
	if title.strip_edges() != file_name.capitalize():
		definition.title = title.strip_edges()
	definition.description = description
	root.add_child(definition)
	definition.owner = root
	if root is Node3D:
		# Nothing in a new 3D scene looks at it yet: frame the origin with the orbit camera, and light it.
		definition.preview_camera = StoryDefinition.PreviewCamera.ORBIT_3D
		var light: DirectionalLight3D = DirectionalLight3D.new()
		light.name = &"Light"
		light.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
		root.add_child(light)
		light.owner = root
	var scene: PackedScene = PackedScene.new()
	var packed: Error = scene.pack(root)
	root.free()
	if packed != OK:
		push_error("Storybook: could not pack the new story: " + error_string(packed))
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var saved: Error = ResourceSaver.save(scene, path)
	if saved != OK:
		push_error("Storybook: could not write %s: %s" % [path, error_string(saved)])
		return ""
	return path
