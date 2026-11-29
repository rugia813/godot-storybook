class_name StoryHost
extends Control
## The story browser: a grouped story list, a viewport that plays the selected story, playback
## controls and an inspector for the story's params. It does not know how to leave; the owner
## listens to exit_requested.

## The Back button was pressed.
signal exit_requested
## A story finished loading and its first instance is running.
signal story_loaded(path: String)
## A story could not be loaded or is missing story metadata.
signal story_failed(path: String, reason: String)
## A fresh instance of the current story started (first run or replay).
signal story_replayed
## The set of unsaved .tres changes changed.
signal dirty_changed

const CONFIG_PATH: String = "user://storybook.cfg"
const CONFIG_SECTION: String = "storybook"
const SPEEDS: Array[float] = [0.25, 0.5, 1.0]
const SOUND_OFF_ICON: Texture2D = preload("res://addons/storybook/ui/sound_off.svg")
const SOUND_ON_ICON: Texture2D = preload("res://addons/storybook/ui/sound_on.svg")
## Resolution menu entries after "Story default": label and size of the 2D canvas of a UI story.
const RESOLUTION_PRESETS: Array[Dictionary] = [
	{"label": "1280×720", "size": Vector2i(1280, 720)},
	{"label": "1920×1080", "size": Vector2i(1920, 1080)},
	{"label": "2560×1440", "size": Vector2i(2560, 1440)},
	{"label": "1280×800 (Steam Deck)", "size": Vector2i(1280, 800)},
]

var _entries: Array[Dictionary] = []
var _path: String = ""
var _packed: PackedScene
var _scenarios: Array[PackedScene] = []
var _instance: Node
var _definition: StoryDefinition
## The story opened in the previous session, offered as a shortcut on the home page.
var _last_story: String = ""
var _loading: bool = false
var _load_progress: Array = []
var _elapsed: float = 0.0
var _previous_time_scale: float = 1.0
var _previous_pause: bool = false
var _previous_master_mute: bool = false
var _shown_tenths: int = -1
var _duration_text: String = ""
var _auto_replay: bool = true
var _inspector_collapsed: bool = false
var _syncing_tree: bool = false
var _speed_buttons: Array[Button] = []
## Session values of node params (param index to value), re-applied to every new instance.
var _overrides: Dictionary = {}
## Unsaved .tres edits: resource path to {resource, originals (property to value on disk)}.
var _dirty: Dictionary = {}
## The scene whose new direct children are adopted by the running story.
var _watched_scene: Node
## Instance ids (as keys) of nodes the story added to the current scene, freed with the story.
var _adopted: Dictionary = {}
## Live-only edits of resources that cannot be saved (sub-resources): resource instance id to
## {resource, originals (property to value before the first edit)}, reverted on exit.
var _live_edits: Dictionary = {}
## Resolution chosen in the toolbar for UI stories; zero uses each story's reference_resolution.
var _resolution_override: Vector2i = Vector2i.ZERO

@onready var _back_button: Button = %BackButton
@onready var _home_button: Button = %HomeButton
@onready var _home: StoryHome = %Home
@onready var _search: LineEdit = %Search
@onready var _tree: Tree = %StoryTree
@onready var _title_label: Label = %TitleLabel
@onready var _replay_button: Button = %ReplayButton
@onready var _pause_button: Button = %PauseButton
@onready var _sound_button: Button = %SoundButton
@onready var _auto_replay_button: CheckButton = %AutoReplayButton
@onready var _elapsed_label: Label = %ElapsedLabel
@onready var _inspector_button: Button = %InspectorButton
@onready var _report_button: Button = %ReportButton
@onready var _report: StoryReport = %StoryReport
@onready var _report_scrim: ColorRect = %ReportScrim
@onready var _view_area: Control = %ViewArea
@onready var _viewport_container: SubViewportContainer = %ViewportContainer
@onready var _story_viewport: SubViewport = %StoryViewport
@onready var _resolution_option: OptionButton = %ResolutionOption
@onready var _scenario_row: HBoxContainer = %ScenarioRow
@onready var _scenario_option: OptionButton = %ScenarioOption
@onready var _orbit_camera: StoryOrbitCamera = %OrbitCamera
@onready var _status_label: Label = %StatusLabel
@onready var _inspector: Control = %Inspector
@onready var _description_label: Label = %DescriptionLabel
@onready var _param_editor: StoryParamEditor = %ParamEditor
@onready var _actions_header: Label = $Margin/MainSplit/ContentSplit/Inspector/Scroll/Column/ActionsHeader
@onready var _action_list: StoryActionList = %ActionList
@onready var _action_output: Label = %ActionOutput
@onready var _dirty_label: Label = %DirtyLabel
@onready var _save_button: Button = %SaveButton
@onready var _result_label: Label = %ResultLabel


func _ready() -> void:
	_previous_time_scale = Engine.time_scale
	_previous_pause = get_tree().paused
	_previous_master_mute = AudioServer.is_bus_mute(0)
	_sound_button.set_pressed_no_signal(false)
	_set_sound_enabled(false)
	_pause_button.set_pressed_no_signal(_previous_pause)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_speed_buttons.assign([%Speed025, %Speed05, %Speed1])
	_back_button.pressed.connect(exit_requested.emit)
	_home_button.pressed.connect(show_home)
	_home.story_chosen.connect(load_story)
	_search.text_changed.connect(_on_search_changed)
	_tree.item_selected.connect(_on_tree_item_selected)
	_replay_button.pressed.connect(replay)
	_pause_button.toggled.connect(set_paused)
	_sound_button.toggled.connect(_set_sound_enabled)
	for i: int in _speed_buttons.size():
		_speed_buttons[i].pressed.connect(set_speed.bind(SPEEDS[i]))
	_auto_replay_button.toggled.connect(set_auto_replay)
	_inspector_button.toggled.connect(_on_inspector_toggled)
	_view_area.resized.connect(_fit_view)
	_resolution_option.item_selected.connect(set_resolution_preset)
	_param_editor.value_changed.connect(set_param_value)
	_action_list.action_pressed.connect(run_action)
	_save_button.pressed.connect(save_dirty)
	_last_story = _load_config()
	_fill_resolution_option()
	_auto_replay_button.set_pressed_no_signal(_auto_replay)
	_inspector_button.set_pressed_no_signal(not _inspector_collapsed)
	_inspector.visible = not _inspector_collapsed
	_refresh_dirty_ui()
	refresh_catalog()
	var requested: String = _get_story_argument()
	if requested.is_empty():
		show_home()
	else:
		load_story(requested)


func _exit_tree() -> void:
	Engine.time_scale = _previous_time_scale
	get_tree().paused = _previous_pause
	AudioServer.set_bus_mute(0, _previous_master_mute)
	_revert_unsaved()
	_unwatch_scene()
	# No next run follows, and the scene may be busy removing this host, so the debris only queues its free.
	_free_adopted(false)
	if _loading:
		_loading = false
		ResourceLoader.load_threaded_get(_path)


## Puts unsaved .tres edits and live-only resource edits back to their original values, so cached
## resources do not carry tuning the user never saved into the rest of the game.
func _revert_unsaved() -> void:
	for entry: Dictionary in _dirty.values() + _live_edits.values():
		var resource: Resource = entry["resource"]
		var originals: Dictionary = entry["originals"]
		for property: StringName in originals:
			resource.set(property, originals[property])
	_dirty.clear()
	_live_edits.clear()


func _process(delta: float) -> void:
	if _loading:
		_poll_loading()
		return
	if _instance == null or get_tree().paused:
		return
	_elapsed += delta
	_update_elapsed_label()
	var duration: float = _definition.duration if is_instance_valid(_definition) else StoryRoot.get_duration(_instance)
	if _auto_replay and duration > 0.0 and _elapsed >= duration:
		replay()


## Rescans the stories root and rebuilds the list.
func refresh_catalog() -> void:
	_entries = StoryCatalog.scan()
	_rebuild_tree()
	if _home.visible:
		_home.populate(_entries, _last_story)


## Starts loading a story scene; it runs as soon as the load finishes.
func load_story(path: String) -> void:
	if path == _path and (_loading or _packed != null):
		return
	if _loading:
		# Finish the previous load first; two in-flight loads sharing dependencies can fail each other.
		_loading = false
		ResourceLoader.load_threaded_get(_path)
	_remove_instance()
	_param_editor.clear()
	_clear_actions()
	_overrides.clear()
	_packed = null
	_scenarios = []
	_scenario_row.hide()
	_path = path
	_home.visible = false
	_viewport_container.visible = true
	_set_story_controls_visible(true)
	_replay_button.disabled = false
	_select_in_tree(path)
	_title_label.text = path.get_file().trim_suffix(StoryCatalog.STORY_SUFFIX).capitalize()
	_description_label.text = ""
	_elapsed_label.text = ""
	if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		_fail(path, "Cannot load " + path)
		return
	_loading = true
	_set_status("Loading…")


## Leaves the running story and shows the home page.
func show_home() -> void:
	if _loading:
		_loading = false
		ResourceLoader.load_threaded_get(_path)
	_remove_instance()
	_param_editor.clear()
	_clear_actions()
	_overrides.clear()
	_packed = null
	_scenarios = []
	_scenario_row.hide()
	_path = ""
	_select_in_tree("")
	_story_viewport.size_2d_override_stretch = false
	_resolution_option.visible = false
	_title_label.text = "Home"
	_description_label.text = ""
	_elapsed_label.text = ""
	_replay_button.disabled = true
	_set_story_controls_visible(false)
	_set_status("")
	_home.populate(_entries, _last_story)
	_home.visible = true
	_viewport_container.visible = false


func _set_story_controls_visible(show_controls: bool) -> void:
	_replay_button.visible = show_controls
	_pause_button.visible = show_controls
	_auto_replay_button.visible = show_controls
	_elapsed_label.visible = show_controls
	_inspector_button.visible = show_controls
	_inspector.visible = show_controls and not _inspector_collapsed
	for button: Button in _speed_buttons:
		button.visible = show_controls


func _set_sound_enabled(enabled: bool) -> void:
	# Flat and positional sounds on all story buses reach the master mix.
	AudioServer.set_bus_mute(0, not enabled)
	_sound_button.icon = SOUND_ON_ICON if enabled else SOUND_OFF_ICON
	_sound_button.tooltip_text = "Mute story sound" if enabled else "Unmute story sound"
	_sound_button.accessibility_name = _sound_button.tooltip_text


func _on_report_pressed() -> void:
	var scenario_path: String = _packed.resource_path if _packed != null and not _scenarios.is_empty() else ""
	_report.open_for_story(_title_label.text, _path, scenario_path)


func _on_report_issue_count_changed(count: int) -> void:
	_report_button.text = "Report (%d)" % count


func _on_report_visibility_changed() -> void:
	_report_scrim.visible = _report.visible


## Restarts the current story from scratch; resource edits persist, node edits are re-applied.
func replay() -> void:
	if _packed != null:
		_spawn_instance(false)


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause_button.set_pressed_no_signal(paused)


func set_speed(speed: float) -> void:
	Engine.time_scale = speed
	for i: int in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(SPEEDS[i], speed))


func set_auto_replay(enabled: bool) -> void:
	_auto_replay = enabled
	_auto_replay_button.set_pressed_no_signal(enabled)
	_save_config()


## The running scene's root.
func get_story_instance() -> Node:
	return _instance


func get_current_path() -> String:
	return _path


func is_loading_story() -> bool:
	return _loading


func get_dirty_paths() -> PackedStringArray:
	return PackedStringArray(_dirty.keys())


## Applies an inspector edit: node params become session overrides, resource params edit the
## cached resource and, for .tres files, are tracked as unsaved changes.
func set_param_value(index: int, value: Variant) -> void:
	var params: Array[StoryParam] = StoryRoot.get_params(_instance)
	if _instance == null or index < 0 or index >= params.size():
		return
	var param: StoryParam = params[index]
	if param == null:
		return
	if param.target_resource != null:
		_edit_resource(index, param, value)
	else:
		_overrides[index] = value
		_param_editor.set_row_changed(index, true)
		if not param.apply_on_replay:
			var target: Object = param.resolve_target(_instance)
			if target != null:
				target.set(param.property, value)
	if param.apply_on_replay:
		replay()


## Runs the story's action `index` (an inspector button). A String the method returns is shown below the
## buttons. Returns the method's result.
func run_action(index: int) -> Variant:
	if _instance == null:
		return null
	var actions: Array[StoryAction] = StoryRoot.get_actions(_instance)
	if index < 0 or index >= actions.size() or actions[index] == null:
		return null
	var result: Variant = actions[index].invoke(_instance)
	if result is String:
		_show_action_output(result)
	return result


## Writes every unsaved .tres change to disk. Returns each file path with its Error.
func save_dirty() -> Dictionary:
	var results: Dictionary = {}
	for path: String in _dirty.keys():
		var entry: Dictionary = _dirty[path]
		var properties: Array[StringName] = []
		properties.assign(entry["originals"].keys())
		var error: Error = TresPropertyWriter.write(entry["resource"], properties)
		results[path] = error
		if error == OK:
			_dirty.erase(path)
	var lines: PackedStringArray = []
	for path: String in results:
		lines.append("%s: %s" % [path, "saved" if results[path] == OK else error_string(results[path])])
	_result_label.text = "\n".join(lines)
	_refresh_dirty_ui()
	_refresh_row_marks()
	dirty_changed.emit()
	return results


func _edit_resource(index: int, param: StoryParam, value: Variant) -> void:
	var resource: Resource = param.target_resource
	var before: Variant = resource.get(param.property)
	resource.set(param.property, value)
	if not param.is_saveable():
		var live: Dictionary = _live_edits.get_or_add(resource.get_instance_id(), {"resource": resource, "originals": {}})
		var live_originals: Dictionary = live["originals"]
		if not live_originals.has(param.property):
			live_originals[param.property] = before
		_param_editor.set_row_changed(index, true)
		return
	var path: String = resource.resource_path
	var was_dirty: bool = _is_prop_dirty(path, param.property)
	var entry: Dictionary = _dirty.get(path, {"resource": resource, "originals": {}})
	var originals: Dictionary = entry["originals"]
	if not originals.has(param.property):
		originals[param.property] = before
	var original: Variant = originals[param.property]
	var changed: bool = typeof(original) != typeof(value) or original != value
	if changed:
		_dirty[path] = entry
	else:
		originals.erase(param.property)
		if originals.is_empty():
			_dirty.erase(path)
	_param_editor.set_row_changed(index, changed)
	if changed != was_dirty:
		_refresh_dirty_ui()
		dirty_changed.emit()


## Whether a property of a tracked file currently differs from disk (a tracked entry always does,
## because unchanged ones are removed as soon as they match again).
func _is_prop_dirty(path: String, property: StringName) -> bool:
	return _dirty.has(path) and _dirty[path]["originals"].has(property)


func _spawn_instance(is_first_run: bool) -> void:
	_remove_instance()
	var root: Node = _packed.instantiate()
	var definition: StoryDefinition = StoryRoot.get_definition(root)
	var scenarios: Array[PackedScene] = []
	if root is UIStoryScene:
		scenarios = (root as UIStoryScene).scenarios
	elif definition != null:
		scenarios = definition.scenarios
	if _scenarios.is_empty() and not scenarios.is_empty():
		_title_label.text = StoryRoot.get_title(root)
		_scenarios.assign(scenarios.filter(func(scene: PackedScene) -> bool: return scene != null))
		root.free()
		if _scenarios.is_empty():
			_fail(_path, "The story collection has no assigned scenarios")
			return
		_scenario_option.clear()
		for scene: PackedScene in _scenarios:
			_scenario_option.add_item(scene.resource_path.get_file().get_basename().capitalize())
		_scenario_option.select(0)
		_scenario_row.show()
		_packed = _scenarios[0]
		root = _packed.instantiate()
		definition = StoryRoot.get_definition(root)
	_watch_scene()
	if not StoryRoot.is_story(root):
		root.free()
		_fail(_path, "%s is missing story metadata. Add a StoryDefinition below its root." % _path)
		return
	var story: Node = root
	_definition = null if story is StoryScene or story is UIStoryScene else definition
	_apply_overrides(story)
	story.process_mode = Node.PROCESS_MODE_PAUSABLE
	_prepare_camera(story, is_first_run)
	_instance = story
	_apply_view_mode()
	_story_viewport.add_child(story)
	var ui_story: Control = story as Control
	if ui_story != null:
		ui_story.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var duration: float = StoryRoot.get_duration(story)
	_elapsed = 0.0
	_shown_tenths = -1
	_duration_text = "" if duration <= 0.0 else " / %.1f s" % duration
	_update_elapsed_label()
	_settle_camera(story)
	if is_first_run:
		if _scenarios.is_empty():
			_title_label.text = StoryRoot.get_title(story)
		_description_label.text = StoryRoot.get_description(story)
		_param_editor.build(story, StoryRoot.get_params(story), _overrides)
		_build_actions(story)
		_refresh_row_marks()
	_show_action_output("")
	_set_status("")
	story_replayed.emit()


func _on_scenario_selected(index: int) -> void:
	_packed = _scenarios[index]
	_overrides.clear()
	_spawn_instance(true)


func _build_actions(story: Node) -> void:
	var actions: Array[StoryAction] = StoryRoot.get_actions(story)
	_action_list.build(actions)
	_actions_header.visible = _action_list.visible


func _clear_actions() -> void:
	_action_list.clear()
	_actions_header.visible = false
	_show_action_output("")


func _show_action_output(text: String) -> void:
	_action_output.text = text
	_action_output.visible = not text.is_empty()


func _remove_instance() -> void:
	_free_adopted()
	if _instance == null:
		return
	_story_viewport.remove_child(_instance)
	_instance.queue_free()
	_instance = null
	_definition = null


## Starts adopting 3D nodes that enter the current scene directly: stories spawn wrecks, parts and
## effects there, and they would outlive a replay. Nodes that already exist and non-3D nodes (the
## owner's UI) are never touched. The tree root is not watched: it holds long-lived singletons such
## as effect pools and inference batchers, and what else lands there frees itself.
func _watch_scene() -> void:
	var scene: Node = get_tree().current_scene
	if scene == _watched_scene or scene == null:
		return
	_unwatch_scene()
	_watched_scene = scene
	scene.child_entered_tree.connect(_on_scene_child_entered)


func _unwatch_scene() -> void:
	if is_instance_valid(_watched_scene) and _watched_scene.child_entered_tree.is_connected(_on_scene_child_entered):
		_watched_scene.child_entered_tree.disconnect(_on_scene_child_entered)
	_watched_scene = null


func _on_scene_child_entered(node: Node) -> void:
	if not node is Node3D or _adopted.has(node.get_instance_id()):
		return
	var id: int = node.get_instance_id()
	_adopted[id] = true
	node.tree_exited.connect(_on_adopted_exited.bind(id), CONNECT_ONE_SHOT)


func _on_adopted_exited(id: int) -> void:
	_adopted.erase(id)


## Frees the adopted nodes. With `detach` they also leave the world now, like the story instance, so the
## next run's actors never share a physics step with the previous run's debris.
func _free_adopted(detach: bool = true) -> void:
	var ids: Array = _adopted.keys()
	_adopted.clear()
	for id: int in ids:
		var node: Node = instance_from_id(id) as Node
		if node == null:
			continue
		var parent: Node = node.get_parent()
		if detach and parent != null:
			parent.remove_child(node)
		node.queue_free()


func _apply_overrides(story: Node) -> void:
	var params: Array[StoryParam] = StoryRoot.get_params(story)
	for index: int in _overrides:
		if index >= params.size():
			continue
		var param: StoryParam = params[index]
		if param == null:
			continue
		var target: Object = param.resolve_target(story)
		if target != null:
			target.set(param.property, _overrides[index])


## Sets the optional orbit camera before the scene enters. An explicit Camera3D can take over.
func _prepare_camera(story: Node, frame_view: bool) -> void:
	if not _uses_orbit_camera(story):
		if _orbit_camera.current:
			_orbit_camera.clear_current(false)
		return
	var settings: Variant = story if story is StoryScene else _definition
	if frame_view:
		_orbit_camera.frame(settings.focus_point, settings.focus_distance, settings.focus_pitch_degrees, settings.focus_yaw_degrees)
	_orbit_camera.make_current()


func _uses_orbit_camera(story: Node) -> bool:
	return story is StoryScene or (is_instance_valid(_definition) and _definition.use_orbit_camera)


## A preview with orbit disabled leaves camera input to the scene.
func _settle_camera(story: Node) -> void:
	if not _uses_orbit_camera(story) and _story_viewport.get_camera_3d() == _orbit_camera:
		_orbit_camera.clear_current(false)


## Applies the preview's optional letterboxed design resolution.
func _apply_view_mode() -> void:
	var design_size: Vector2i = _get_design_size()
	_story_viewport.size_2d_override = design_size
	_story_viewport.size_2d_override_stretch = design_size != Vector2i.ZERO
	_resolution_option.visible = _supports_design_size()
	_fit_view()


func _supports_design_size() -> bool:
	return _instance is CanvasItem or (
		is_instance_valid(_definition) and _definition.reference_resolution != Vector2i.ZERO)


## The authored or overridden design resolution. Zero uses the native preview size.
func _get_design_size() -> Vector2i:
	if not _supports_design_size():
		return Vector2i.ZERO
	if _resolution_override != Vector2i.ZERO:
		return _resolution_override
	if _instance is UIStoryScene:
		return (_instance as UIStoryScene).reference_resolution.max(Vector2i.ONE)
	if is_instance_valid(_definition) and _definition.reference_resolution != Vector2i.ZERO:
		return _definition.reference_resolution.max(Vector2i.ONE)
	return Vector2i.ZERO


## Fits the viewport to the available space, preserving the design aspect when set.
func _fit_view() -> void:
	var area: Vector2 = _view_area.size
	var design_size: Vector2i = _get_design_size()
	if design_size == Vector2i.ZERO:
		_viewport_container.position = Vector2.ZERO
		_viewport_container.size = area
		return
	var fitted: Vector2 = (Vector2(design_size) * minf(area.x / design_size.x, area.y / design_size.y)).floor().max(Vector2.ONE)
	_viewport_container.size = fitted
	_viewport_container.position = ((area - fitted) * 0.5).floor()


func _fill_resolution_option() -> void:
	_resolution_option.clear()
	_resolution_option.add_item("Story default")
	var selected: int = 0
	for index: int in RESOLUTION_PRESETS.size():
		var preset_size: Vector2i = RESOLUTION_PRESETS[index]["size"]
		_resolution_option.add_item(RESOLUTION_PRESETS[index]["label"])
		if preset_size == _resolution_override:
			selected = index + 1
	_resolution_option.select(selected)


## Picks the design resolution of UI stories: item 0 is each story's own, then the presets.
func set_resolution_preset(item: int) -> void:
	if item < 0 or item > RESOLUTION_PRESETS.size():
		return
	_resolution_override = Vector2i.ZERO if item == 0 else RESOLUTION_PRESETS[item - 1]["size"]
	_resolution_option.select(item)
	_apply_view_mode()
	_save_config()


func _poll_loading() -> void:
	match ResourceLoader.load_threaded_get_status(_path, _load_progress):
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			_packed = ResourceLoader.load_threaded_get(_path) as PackedScene
			if _packed == null:
				_fail(_path, "%s is not a scene" % _path)
				return
			_spawn_instance(true)
			if _instance == null:
				return
			_last_story = _path
			_save_config()
			_generate_thumbnail(_path, _instance)
			story_loaded.emit(_path)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading = false
			_fail(_path, "Failed to load " + _path)


func _generate_thumbnail(path: String, story: Node) -> void:
	if DisplayServer.get_name() == "headless" or not path.ends_with(StoryCatalog.STORY_SUFFIX):
		return
	# Let the preview finish layout and render before reading its texture.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if _path != path or not is_instance_valid(story) or _instance != story:
		return
	var image: Image = StoryThumbnails.capture(_story_viewport)
	if image != null:
		var error: Error = StoryThumbnails.save_cached(path, image)
		if error != OK:
			push_warning("Could not cache thumbnail for %s: %s" % [path, error_string(error)])


func _fail(path: String, reason: String) -> void:
	_loading = false
	_packed = null
	_set_status(reason)
	push_error("StoryHost: " + reason)
	story_failed.emit(path, reason)


func _set_status(text: String) -> void:
	_status_label.text = text
	_status_label.visible = not text.is_empty()


func _update_elapsed_label() -> void:
	var tenths: int = int(_elapsed * 10.0)
	if tenths == _shown_tenths:
		return
	_shown_tenths = tenths
	_elapsed_label.text = "%.1f%s" % [tenths / 10.0, _duration_text if not _duration_text.is_empty() else " s"]


func _rebuild_tree() -> void:
	var filter: String = _search.text.strip_edges().to_lower()
	_syncing_tree = true
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var groups: Dictionary = {}
	for entry: Dictionary in _entries:
		if not filter.is_empty() and not (String(entry["title"]).to_lower().contains(filter) or String(entry["group"]).to_lower().contains(filter)):
			continue
		var item: TreeItem = _tree.create_item(_get_group_item(entry["group"], root, groups))
		item.set_text(0, entry["title"])
		item.set_metadata(0, entry["path"])
		item.set_tooltip_text(0, entry["path"])
		if entry["path"] == _path:
			item.select(0)
	_syncing_tree = false


func _get_group_item(group: String, root: TreeItem, groups: Dictionary) -> TreeItem:
	if group.is_empty():
		return root
	if groups.has(group):
		return groups[group]
	var parent_path: String = group.get_base_dir()
	var item: TreeItem = _tree.create_item(_get_group_item(parent_path, root, groups))
	item.set_text(0, group.get_file().capitalize())
	item.set_selectable(0, false)
	item.set_custom_color(0, Color(0.62, 0.68, 0.78))
	groups[group] = item
	return item


func _select_in_tree(path: String) -> void:
	_syncing_tree = true
	var found: TreeItem = _find_item(_tree.get_root(), path)
	if found != null:
		found.select(0)
	else:
		_tree.deselect_all()
	_syncing_tree = false


func _find_item(item: TreeItem, path: String) -> TreeItem:
	if item == null:
		return null
	if item.get_metadata(0) == path:
		return item
	for child: TreeItem in item.get_children():
		var found: TreeItem = _find_item(child, path)
		if found != null:
			return found
	return null


func _on_search_changed(_text: String) -> void:
	_rebuild_tree()


func _on_tree_item_selected() -> void:
	if _syncing_tree:
		return
	var selected: TreeItem = _tree.get_selected()
	if selected != null and selected.get_metadata(0) is String:
		load_story(selected.get_metadata(0))


func _on_inspector_toggled(visible_now: bool) -> void:
	_inspector_collapsed = not visible_now
	_inspector.visible = visible_now
	_save_config()


func _refresh_dirty_ui() -> void:
	_save_button.disabled = _dirty.is_empty()
	if _dirty.is_empty():
		_dirty_label.text = "No unsaved .tres changes."
		return
	var lines: PackedStringArray = []
	for path: String in _dirty:
		var names: PackedStringArray = []
		for property: StringName in _dirty[path]["originals"]:
			names.append(String(property))
		lines.append("%s\n    %s" % [path, ", ".join(names)])
	_dirty_label.text = "\n".join(lines)


## Re-marks the inspector rows after the editor was rebuilt for a story.
func _refresh_row_marks() -> void:
	if _instance == null:
		return
	var params: Array[StoryParam] = StoryRoot.get_params(_instance)
	for index: int in params.size():
		var param: StoryParam = params[index]
		if param == null:
			continue
		var changed: bool = _overrides.has(index)
		if param.target_resource != null:
			changed = param.is_saveable() and _is_prop_dirty(param.target_resource.resource_path, param.property)
		_param_editor.set_row_changed(index, changed)


func _get_story_argument() -> String:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = arguments.find("--story")
	if at < 0 or at + 1 >= arguments.size():
		return ""
	var value: String = arguments[at + 1]
	if value.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(value)
		return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
	return value


## Reads the remembered settings; returns the last opened story path.
func _load_config() -> String:
	var config: ConfigFile = ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return ""
	_auto_replay = config.get_value(CONFIG_SECTION, "auto_replay", true)
	_inspector_collapsed = config.get_value(CONFIG_SECTION, "inspector_collapsed", false)
	_resolution_override = config.get_value(CONFIG_SECTION, "ui_resolution", Vector2i.ZERO)
	return config.get_value(CONFIG_SECTION, "last_story", "")


func _save_config() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(CONFIG_SECTION, "last_story", _path if not _path.is_empty() else _last_story)
	config.set_value(CONFIG_SECTION, "auto_replay", _auto_replay)
	config.set_value(CONFIG_SECTION, "inspector_collapsed", _inspector_collapsed)
	config.set_value(CONFIG_SECTION, "ui_resolution", _resolution_override)
	config.save(CONFIG_PATH)
