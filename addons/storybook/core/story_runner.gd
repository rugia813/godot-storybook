class_name StoryRunner
extends Node
## Loads and runs one story at a time inside a SubViewport, with no UI: background loading, legacy roots,
## scenario collections, replay, the elapsed timer and auto-replay, the orbit camera, and freeing what a
## run leaves behind. The story browser drives it; tools can drive it without the browser.

## A story started loading in the background.
signal loading_started(path: String)
## A new instance exists and is about to enter the viewport: set it up here (param values, view).
signal story_instantiated(story: Node, definition: StoryDefinition, first_run: bool)
## An instance entered the viewport. first_run is false for a replay of the same scene.
signal story_started(story: Node, definition: StoryDefinition, first_run: bool)
## The opened story is a collection; these are its scenario names, in picker order.
signal scenarios_found(names: PackedStringArray)
## A story finished loading and its first instance is running.
signal opened(path: String)
## A story could not be loaded or is not a story.
signal failed(path: String, reason: String)
## The story reached its definition's duration with auto_replay off; it keeps running until replayed.
signal finished

const LegacyStoryRoots = preload("res://addons/storybook/core/story_legacy_roots.gd")
const SpawnCatcher = preload("res://addons/storybook/core/story_spawn_catcher.gd")
## Meta on a running story's root: the node its spawned nodes go into.
const SPAWN_PARENT_META: StringName = &"_storybook_spawn_parent"

## Replays the story when the elapsed time reaches its definition's duration.
var auto_replay: bool = true

var _viewport: SubViewport
var _orbit_camera: StoryOrbitCamera
var _pan_camera: StoryPanCamera2D
var _path: String = ""
var _packed: PackedScene
var _scenarios: Array[PackedScene] = []
var _instance: Node
var _definition: StoryDefinition
var _title: String = ""
var _loading: bool = false
var _load_progress: Array = []
var _elapsed: float = 0.0
## Whether `finished` was sent for the running instance.
var _finished: bool = false
## Plain node next to the story in the viewport, holding what the story spawned; freed with the story.
var _spawned: Node
var _catcher: SpawnCatcher = SpawnCatcher.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Sets the viewport stories run in, and the preview cameras inside it (created when null).
func setup(viewport: SubViewport, orbit_camera: StoryOrbitCamera = null, pan_camera: StoryPanCamera2D = null) -> void:
	_viewport = viewport
	# A SubViewport filters textures smoothly whatever the project says; stories should look as they do in the project.
	_viewport.canvas_item_default_texture_filter = int(ProjectSettings.get_setting(
			"rendering/textures/canvas_textures/default_texture_filter",
			Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR)) as Viewport.DefaultCanvasItemTextureFilter
	_orbit_camera = orbit_camera
	if _orbit_camera == null:
		_orbit_camera = StoryOrbitCamera.new()
		_viewport.add_child(_orbit_camera)
	_pan_camera = pan_camera
	if _pan_camera == null:
		_pan_camera = StoryPanCamera2D.new()
		_viewport.add_child(_pan_camera)


## The 2D pan camera (set integer_zoom on it for pixel-perfect previews).
func get_pan_camera() -> StoryPanCamera2D:
	return _pan_camera


func _exit_tree() -> void:
	_catcher.unwatch()
	# Nothing runs next, and the tree may be busy removing this node, so the debris only queues its free.
	_catcher.release_pending(false)
	_finish_loading()


func _process(delta: float) -> void:
	if _loading:
		_poll_loading()
		return
	if _instance == null or get_tree().paused:
		return
	_elapsed += delta
	if _definition == null or _definition.duration <= 0.0 or _elapsed < _definition.duration:
		return
	if auto_replay:
		replay()
	elif not _finished:
		_finished = true
		finished.emit()


## Starts loading a story scene; it runs as soon as the load finishes. Does nothing when `path` is already
## open or loading.
func open(path: String) -> void:
	if is_current(path):
		return
	_finish_loading()
	_remove_instance()
	_packed = null
	_scenarios.clear()
	_title = ""
	_path = path
	if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		_fail("Cannot load " + path)
		return
	_loading = true
	loading_started.emit(path)


## Stops and frees the running story.
func close() -> void:
	_finish_loading()
	_remove_instance()
	_packed = null
	_scenarios.clear()
	_path = ""
	_title = ""


## Restarts the current story from scratch.
func replay() -> void:
	if _packed != null:
		_spawn(false)


## Runs scenario `index` of the open collection.
func select_scenario(index: int) -> void:
	if index < 0 or index >= _scenarios.size():
		return
	_packed = _scenarios[index]
	_spawn(true)


## Whether `path` is the story that is open or loading.
func is_current(path: String) -> bool:
	return path == _path and (_loading or _packed != null)


func is_loading() -> bool:
	return _loading


func get_story_path() -> String:
	return _path


## The running instance's root, or null.
func get_instance() -> Node:
	return _instance


func get_definition() -> StoryDefinition:
	return _definition


## The story's display name; a collection's own title, not its scenario's.
func get_title() -> String:
	return _title


## Seconds the current instance has run (scaled by Engine.time_scale, stopped while paused).
func get_elapsed() -> float:
	return _elapsed


## Seconds before auto-replay; zero never replays.
func get_duration() -> float:
	return _definition.duration if _definition != null else 0.0


## Where a node inside a running story should add what it spawns: the story's SpawnedNodes container,
## freed with the story. Outside the story browser this is the current scene, so game code can call it
## unconditionally and spawn in the right place from the first frame.
static func spawn_parent_for(node: Node) -> Node:
	var ancestor: Node = node
	while ancestor != null:
		if ancestor.has_meta(SPAWN_PARENT_META):
			var parent: Node = ancestor.get_meta(SPAWN_PARENT_META) as Node
			if is_instance_valid(parent):
				return parent
		ancestor = ancestor.get_parent()
	return node.get_tree().current_scene if node.is_inside_tree() else null


## The running scenario's scene path, or "" when the story is not a collection.
func get_scenario_path() -> String:
	return _packed.resource_path if _packed != null and not _scenarios.is_empty() else ""


func _poll_loading() -> void:
	match ResourceLoader.load_threaded_get_status(_path, _load_progress):
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			_packed = ResourceLoader.load_threaded_get(_path) as PackedScene
			if _packed == null:
				_fail("%s is not a scene" % _path)
				return
			_spawn(true)
			if _instance != null:
				opened.emit(_path)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading = false
			_fail("Failed to load " + _path)


## Waits for a load in flight; two in-flight loads sharing dependencies can fail each other.
func _finish_loading() -> void:
	if _loading:
		_loading = false
		ResourceLoader.load_threaded_get(_path)


func _spawn(first_run: bool) -> void:
	_remove_instance()
	var root: Node = _packed.instantiate()
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(root)
	if _scenarios.is_empty() and definition != null and not definition.scenarios.is_empty():
		# A collection: its own scene only lists the scenarios, so run the first one instead.
		_title = definition.get_title()
		_scenarios.assign(definition.scenarios.filter(func(scene: PackedScene) -> bool: return scene != null))
		root.free()
		if _scenarios.is_empty():
			_fail("The story collection has no assigned scenarios")
			return
		var names: PackedStringArray = []
		for scene: PackedScene in _scenarios:
			names.append(scene.resource_path.get_file().trim_suffix(StoryCatalog.STORY_SUFFIX).get_basename().capitalize())
		scenarios_found.emit(names)
		_packed = _scenarios[0]
		root = _packed.instantiate()
		definition = LegacyStoryRoots.ensure_definition(root)
	if definition == null:
		root.free()
		_fail("%s is missing story metadata. Add a StoryDefinition below its root." % _path)
		return
	if first_run and _scenarios.is_empty():
		_title = definition.get_title()
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	_instance = root
	_definition = definition
	_spawned = Node.new()
	_spawned.name = &"SpawnedNodes"
	root.set_meta(SPAWN_PARENT_META, _spawned)
	_prepare_camera(first_run)
	story_instantiated.emit(root, definition, first_run)
	_catcher.watch(get_tree().current_scene, [self] as Array[Node])
	_catcher.set_destination(_spawned if definition.catch_spawned_nodes else null)
	_viewport.add_child(root)
	_viewport.add_child(_spawned)
	var ui_story: Control = root as Control
	if ui_story != null:
		ui_story.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_elapsed = 0.0
	_finished = false
	_settle_camera()
	story_started.emit(root, definition, first_run)


func _remove_instance() -> void:
	_catcher.set_destination(null)
	_catcher.release_pending()
	if _spawned != null:
		if _spawned.get_parent() == _viewport:
			_viewport.remove_child(_spawned)
		_spawned.queue_free()
		_spawned = null
	if _instance == null:
		return
	_viewport.remove_child(_instance)
	_instance.queue_free()
	_instance = null
	_definition = null


func _fail(reason: String) -> void:
	_loading = false
	_packed = null
	push_error("Storybook: " + reason)
	failed.emit(_path, reason)


## Frames the preview camera the definition asks for before the story enters (only on a first run, so a
## replay keeps the view). For the 3D orbit camera, a story camera made current later takes over.
func _prepare_camera(frame_view: bool) -> void:
	var mode: StoryDefinition.PreviewCamera = _definition.get_preview_camera()
	if mode == StoryDefinition.PreviewCamera.ORBIT_3D:
		if frame_view:
			_orbit_camera.frame(_definition.focus_point, _definition.focus_distance,
					_definition.focus_pitch_degrees, _definition.focus_yaw_degrees)
		_orbit_camera.make_current()
	elif _orbit_camera.current:
		_orbit_camera.clear_current(false)
	_pan_camera.enabled = mode == StoryDefinition.PreviewCamera.PAN_2D
	if _pan_camera.enabled and frame_view:
		_pan_camera.frame(_definition.focus_point_2d, _definition.focus_zoom)


## After the story entered: a story without the orbit camera keeps camera input to itself, and the pan
## camera wins over the story's own 2D camera.
func _settle_camera() -> void:
	var mode: StoryDefinition.PreviewCamera = _definition.get_preview_camera()
	if mode != StoryDefinition.PreviewCamera.ORBIT_3D and _viewport.get_camera_3d() == _orbit_camera:
		_orbit_camera.clear_current(false)
	if mode == StoryDefinition.PreviewCamera.PAN_2D:
		_pan_camera.make_current()
