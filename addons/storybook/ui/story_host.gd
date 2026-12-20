class_name StoryHost
extends Control
## The story browser. Puts the story list, toolbar, preview and inspector together around a StoryRunner
## (loading and running stories), a param session (edits and saving) and playback (pause, speed, sound).
## It does not know how to leave; the owner listens to exit_requested. Run on its own (as the current scene,
## with nothing connected to exit_requested), Back quits.

## The Back button was pressed.
signal exit_requested
## A story finished loading and its first instance is running.
signal story_loaded(path: String)
## A story could not be loaded or is missing story metadata.
signal story_failed(path: String, reason: String)
## A fresh instance of the current story started (first run, replay or scenario change).
signal story_replayed
## The set of unsaved .tres changes changed.
signal dirty_changed

const EditorLink = preload("res://addons/storybook/core/story_editor_link.gd")
const ParamSession = preload("res://addons/storybook/core/story_param_session.gd")
const Playback = preload("res://addons/storybook/core/story_playback.gd")
const Settings = preload("res://addons/storybook/core/storybook_settings.gd")
const Sidebar = preload("res://addons/storybook/ui/story_sidebar.gd")
const Toolbar = preload("res://addons/storybook/ui/story_toolbar.gd")
const ViewFrame = preload("res://addons/storybook/ui/story_view_frame.gd")
const Inspector = preload("res://addons/storybook/ui/story_inspector.gd")
const StoryHome = preload("res://addons/storybook/ui/story_home.gd")
const StoryReport = preload("res://addons/storybook/ui/story_report.gd")

var _runner: StoryRunner
var _session: ParamSession = ParamSession.new()
var _playback: Playback = Playback.new()
var _settings: Settings = Settings.new()
var _entries: Array[Dictionary] = []
## The story opened last (this session or a previous one), offered as a shortcut on the home page.
var _last_story: String = ""

@onready var _sidebar: Sidebar = %Sidebar
@onready var _toolbar: Toolbar = %Toolbar
@onready var _view: ViewFrame = %ViewArea
@onready var _inspector: Inspector = %Inspector
@onready var _home: StoryHome = %Home
@onready var _report: StoryReport = %StoryReport
@onready var _report_scrim: ColorRect = %ReportScrim


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_playback.start(get_tree())
	_settings.load_file()
	_last_story = _settings.last_story
	_runner = StoryRunner.new()
	_runner.name = &"StoryRunner"
	_runner.auto_replay = _settings.auto_replay
	add_child(_runner)
	_runner.setup(_view.get_story_viewport(), _view.get_orbit_camera(), _view.get_pan_camera())
	_runner.story_instantiated.connect(_on_story_instantiated)
	_runner.story_started.connect(_on_story_started)
	_runner.scenarios_found.connect(_toolbar.show_scenarios)
	_runner.opened.connect(_on_story_opened)
	_runner.failed.connect(_on_story_failed)
	_sidebar.back_pressed.connect(_on_back_pressed)
	_sidebar.home_pressed.connect(show_home)
	_sidebar.story_selected.connect(load_story)
	_home.story_chosen.connect(load_story)
	_toolbar.replay_pressed.connect(replay)
	_toolbar.pause_toggled.connect(set_paused)
	_toolbar.speed_chosen.connect(set_speed)
	_toolbar.auto_replay_toggled.connect(set_auto_replay)
	_toolbar.resolution_chosen.connect(set_resolution_preset)
	_toolbar.inspector_toggled.connect(_on_inspector_toggled)
	_toolbar.sound_toggled.connect(_set_sound_enabled)
	_toolbar.report_pressed.connect(_on_report_pressed)
	_toolbar.scenario_chosen.connect(_runner.select_scenario)
	_toolbar.preset_chosen.connect(apply_preset)
	_toolbar.pixel_perfect_toggled.connect(set_pixel_perfect)
	_view.scale_changed.connect(_toolbar.set_view_scale)
	_inspector.param_changed.connect(set_param_value)
	_inspector.action_pressed.connect(run_action)
	_inspector.save_pressed.connect(save_dirty)
	_inspector.param_reset.connect(reset_param)
	_inspector.copy_values_pressed.connect(copy_param_values)
	_inspector.add_preset_pressed.connect(add_preset_in_editor)
	_inspector.editor_presets_available = EditorLink.is_available()
	_session.dirty_changed.connect(_on_dirty_changed)
	_set_sound_enabled(false)
	_toolbar.set_paused(_playback.is_paused())
	_toolbar.set_auto_replay(_settings.auto_replay)
	_toolbar.set_inspector_open(not _settings.inspector_collapsed)
	_view.resolution_override = _settings.resolution_override
	_view.pixel_perfect_default = ViewFrame.project_prefers_pixel_perfect() if _settings.pixel_perfect < 0 else _settings.pixel_perfect == 1
	_toolbar.set_resolution_items(ViewFrame.get_resolution_labels(), ViewFrame.get_resolution_item(_settings.resolution_override))
	_inspector.set_dirty_lines(_session.get_dirty_lines())
	refresh_catalog()
	var requested: String = _get_story_argument()
	if not _settings.launch_story.is_empty():
		# Handed over by the editor plugin's "Run in Storybook"; only for this start.
		if requested.is_empty():
			requested = _settings.launch_story
		_settings.launch_story = ""
		_settings.save_file()
	if requested.is_empty():
		show_home()
	else:
		load_story(requested)


func _exit_tree() -> void:
	_playback.stop()
	_session.revert_all()


func _process(_delta: float) -> void:
	# A story (or the game around the browser) can pause the tree itself.
	_toolbar.set_paused(_playback.is_paused())
	if _runner.get_instance() != null:
		_toolbar.set_elapsed(_runner.get_elapsed(), _runner.get_duration())


## Rescans the stories root and rebuilds the list.
func refresh_catalog() -> void:
	_entries = StoryCatalog.scan()
	StoryCatalog.apply_titles(_entries, _settings.titles)
	_sidebar.set_entries(_entries)
	if _home.visible:
		_home.populate(_entries, _last_story)


## Starts loading a story scene; it runs as soon as the load finishes.
func load_story(path: String) -> void:
	if _runner.is_current(path):
		return
	_session.end()
	_inspector.clear()
	_toolbar.hide_scenarios()
	_toolbar.show_presets([])
	_home.visible = false
	_view.show_preview(true)
	_set_story_controls_visible(true)
	_toolbar.set_replay_enabled(true)
	_sidebar.select(path)
	_toolbar.set_title(path.get_file().trim_suffix(StoryCatalog.STORY_SUFFIX).capitalize())
	_toolbar.clear_elapsed()
	_runner.open(path)
	if _runner.is_loading():
		_view.set_status("Loading…")


## Leaves the running story and shows the home page.
func show_home() -> void:
	_runner.close()
	_session.end()
	_inspector.clear()
	_toolbar.hide_scenarios()
	_toolbar.show_presets([])
	_sidebar.select("")
	_view.clear_story()
	_toolbar.set_view_controls_visible(false)
	_toolbar.set_title("Home")
	_toolbar.clear_elapsed()
	_toolbar.set_replay_enabled(false)
	_set_story_controls_visible(false)
	_view.set_status("")
	_home.populate(_entries, _last_story)
	_home.visible = true
	_view.show_preview(false)


## Restarts the current story from scratch; resource edits persist, node edits are re-applied.
func replay() -> void:
	_runner.replay()


func set_paused(paused: bool) -> void:
	_playback.set_paused(paused)
	_toolbar.set_paused(paused)


func set_speed(speed: float) -> void:
	_playback.set_speed(speed)
	_toolbar.set_speed(speed)


func set_auto_replay(enabled: bool) -> void:
	_runner.auto_replay = enabled
	_settings.auto_replay = enabled
	_toolbar.set_auto_replay(enabled)
	_save_settings()


## Picks the design resolution of 2D and UI stories: item 0 is each story's own, 1 the project's window
## size, then the presets.
func set_resolution_preset(item: int) -> void:
	if item < 0 or item >= ViewFrame.FIXED_ITEMS + ViewFrame.RESOLUTION_PRESETS.size():
		return
	_settings.resolution_override = ViewFrame.get_resolution_size(item)
	_view.resolution_override = _settings.resolution_override
	_toolbar.select_resolution(item)
	_view.apply_view_mode()
	_save_settings()


## Turns integer-only scaling on or off for stories whose definition leaves it to the toolbar.
func set_pixel_perfect(enabled: bool) -> void:
	_settings.pixel_perfect = int(enabled)
	_view.pixel_perfect_default = enabled
	_view.apply_view_mode()
	_toolbar.set_pixel_perfect(_view.is_pixel_perfect(), _view.is_pixel_perfect_fixed())
	_save_settings()


## Replays the story with preset `item` of its definition (1 is the first preset); 0 goes back to the
## authored values.
func apply_preset(item: int) -> void:
	var story: Node = _runner.get_instance()
	var definition: StoryDefinition = _runner.get_definition()
	if story == null or item < 0 or item > definition.presets.size():
		return
	_session.reset_all(story)
	if item > 0 and definition.presets[item - 1] != null:
		_session.apply_preset(story, definition.presets[item - 1])
	_toolbar.select_preset(item)
	replay()
	_rebuild_inspector()


## Puts param `index` back to its authored value (or its value on disk).
func reset_param(index: int) -> void:
	var story: Node = _runner.get_instance()
	if story == null:
		return
	if _session.reset(story, index):
		replay()
	_rebuild_inspector()


## Copies every param's current value to the clipboard as a StoryPreset values dictionary, and returns it.
func copy_param_values() -> Dictionary:
	var story: Node = _runner.get_instance()
	if story == null:
		return {}
	var values: Dictionary = _session.get_values(story)
	DisplayServer.clipboard_set(var_to_str(values))
	_inspector.show_action_output("Copied %d values. Paste them into a StoryPreset's values." % values.size())
	return values


## Asks the editor (with the Storybook plugin on) to add the current param values as a new preset of the
## story's StoryDefinition. Returns whether the request was sent.
func add_preset_in_editor() -> bool:
	var story: Node = _runner.get_instance()
	if story == null:
		return false
	var sent: bool = EditorLink.send_preset(_runner.get_story_path(), _session.get_values(story))
	_inspector.show_action_output(
		"Sent to the editor: the new preset is in the StoryDefinition. Save the scene there." if sent
		else "No editor with the Storybook plugin is listening.")
	return sent


## The running scene's root.
func get_story_instance() -> Node:
	return _runner.get_instance()


func get_current_path() -> String:
	return _runner.get_story_path()


func is_loading_story() -> bool:
	return _runner.is_loading()


func get_dirty_paths() -> PackedStringArray:
	return _session.get_dirty_paths()


## Applies an inspector edit: node params become session values, resource params edit the cached
## resource and, for .tres files, are tracked as unsaved changes.
func set_param_value(index: int, value: Variant) -> void:
	var story: Node = _runner.get_instance()
	if story == null:
		return
	var needs_replay: bool = _session.set_value(story, index, value)
	_inspector.set_row_changed(index, _session.is_changed(index))
	_inspector.set_dirty_lines(_session.get_dirty_lines())
	if needs_replay:
		replay()


## Runs the story's action `index` (an inspector button). A String the method returns is shown below the
## buttons. Returns the method's result.
func run_action(index: int) -> Variant:
	var definition: StoryDefinition = _runner.get_definition()
	if definition == null or index < 0 or index >= definition.actions.size() or definition.actions[index] == null:
		return null
	var result: Variant = definition.actions[index].invoke(_runner.get_instance())
	if result is String:
		_inspector.show_action_output(result)
	return result


## Writes every unsaved .tres change to disk. Returns each file path with its Error.
func save_dirty() -> Dictionary:
	var results: Dictionary = _session.save()
	var lines: PackedStringArray = []
	var saved: PackedStringArray = []
	for path: String in results:
		lines.append("%s: %s" % [path, "saved" if results[path] == OK else error_string(results[path])])
		if results[path] == OK:
			saved.append(path)
	if EditorLink.send_saved(saved):
		lines.append("The editor reloads these files.")
	_inspector.set_save_result("\n".join(lines))
	_refresh_row_marks()
	return results


func _on_story_instantiated(story: Node, definition: StoryDefinition, first_run: bool) -> void:
	if first_run:
		_session.begin(definition.params)
	_session.apply_to(story)
	_view.set_story(story, definition)
	_toolbar.set_view_controls_visible(_view.supports_design_size())
	_toolbar.set_pixel_perfect(_view.is_pixel_perfect(), _view.is_pixel_perfect_fixed())


func _on_story_started(story: Node, definition: StoryDefinition, first_run: bool) -> void:
	if first_run:
		_toolbar.set_title(_runner.get_title())
		_remember_title(_runner.get_story_path(), _runner.get_title())
		var preset_names: PackedStringArray = []
		for preset: StoryPreset in definition.presets:
			preset_names.append(preset.name if preset != null else "")
		_toolbar.show_presets(preset_names)
		_inspector.show_story(story, definition, _session.get_overrides())
		_refresh_row_marks()
		_view.focus_preview()
	_inspector.show_action_output("")
	_view.set_status("")
	story_replayed.emit()


func _on_story_opened(path: String) -> void:
	_last_story = path
	_save_settings()
	_view.cache_thumbnail(path)
	story_loaded.emit(path)


func _on_story_failed(path: String, reason: String) -> void:
	_view.set_status(reason)
	story_failed.emit(path, reason)


func _on_dirty_changed() -> void:
	_inspector.set_dirty_lines(_session.get_dirty_lines())
	dirty_changed.emit()


## Keeps the story list's title in step with the story's own, remembered for the next session.
func _remember_title(path: String, title: String) -> void:
	var file_title: String = path.get_file().trim_suffix(StoryCatalog.STORY_SUFFIX).capitalize()
	if _settings.titles.get(path, file_title) == title:
		return
	if title == file_title:
		_settings.titles.erase(path)
	else:
		_settings.titles[path] = title
	_save_settings()
	refresh_catalog()
	_sidebar.select(path)


## Rebuilds the param widgets from the current values (after a reset or preset changed several at once).
func _rebuild_inspector() -> void:
	var definition: StoryDefinition = _runner.get_definition()
	if definition != null:
		_inspector.show_story(_runner.get_instance(), definition, _session.get_overrides())
		_inspector.set_dirty_lines(_session.get_dirty_lines())
		_refresh_row_marks()


func _refresh_row_marks() -> void:
	var definition: StoryDefinition = _runner.get_definition()
	if definition != null:
		for index: int in definition.params.size():
			_inspector.set_row_changed(index, _session.is_changed(index))


func _set_story_controls_visible(show_controls: bool) -> void:
	_toolbar.set_story_controls_visible(show_controls)
	_inspector.visible = show_controls and not _settings.inspector_collapsed


func _set_sound_enabled(enabled: bool) -> void:
	_playback.set_sound_enabled(enabled)
	_toolbar.set_sound_enabled(enabled)


func _on_inspector_toggled(open: bool) -> void:
	_settings.inspector_collapsed = not open
	_inspector.visible = open and not _home.visible
	_save_settings()


func _on_back_pressed() -> void:
	if exit_requested.get_connections().is_empty() and get_tree().current_scene == self:
		get_tree().quit()
		return
	exit_requested.emit()


func _on_report_pressed() -> void:
	_report.open_for_story(_toolbar.get_title(), _runner.get_story_path(), _runner.get_scenario_path())


func _on_report_issue_count_changed(count: int) -> void:
	_toolbar.set_report_count(count)


func _on_report_visibility_changed() -> void:
	_report_scrim.visible = _report.visible


func _save_settings() -> void:
	var path: String = _runner.get_story_path()
	_settings.last_story = path if not path.is_empty() else _last_story
	_settings.save_file()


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
