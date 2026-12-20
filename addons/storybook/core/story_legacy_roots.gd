extends RefCounted
## Reads the legacy story roots (StoryScene, UIStoryScene) into a StoryDefinition, so everything else
## only deals with definitions. This is the only file that knows the legacy classes.


## The story's definition: its StoryDefinition child, or one built from a legacy root's exports and added
## as a child (call it before the root enters the tree). Null when `root` is not a story. A definition
## placed by hand wins over the legacy root's exports.
static func ensure_definition(root: Node) -> StoryDefinition:
	if root == null:
		return null
	var existing: StoryDefinition = StoryDefinition.find_in(root)
	if existing != null:
		return existing
	var definition: StoryDefinition
	if root is StoryScene:
		var scene: StoryScene = root
		definition = _make(scene.title, scene.description, scene.duration, scene.params, scene.actions)
		definition.preview_camera = StoryDefinition.PreviewCamera.ORBIT_3D
		definition.focus_point = scene.focus_point
		definition.focus_distance = scene.focus_distance
		definition.focus_pitch_degrees = scene.focus_pitch_degrees
		definition.focus_yaw_degrees = scene.focus_yaw_degrees
	elif root is UIStoryScene:
		var ui: UIStoryScene = root
		definition = _make(ui.title, ui.description, ui.duration, ui.params, ui.actions)
		definition.scenarios = ui.scenarios
		definition.reference_resolution = ui.reference_resolution
	else:
		return null
	definition.name = &"StoryDefinition"
	root.add_child(definition)
	return definition


static func _make(title: String, description: String, duration: float, params: Array[StoryParam],
		actions: Array[StoryAction]) -> StoryDefinition:
	var definition: StoryDefinition = StoryDefinition.new()
	definition.title = title
	definition.description = description
	definition.duration = duration
	definition.params = params
	definition.actions = actions
	return definition
