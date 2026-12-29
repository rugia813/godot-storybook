class_name StoryHost
extends Control
## The story browser. Puts the story list, top bar, view bar, stage, transport, inspector, home page and
## session report together around a StoryRunner (loading and running stories), a param session (edits and
## saving) and playback (pause, speed, sound). It does not know how to leave; the owner listens to
## exit_requested. Run on its own (as the current scene, with nothing connected to exit_requested), Exit quits.

## The Exit button was pressed.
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
const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const Sidebar = preload("res://addons/storybook/ui/story_sidebar.gd")
const TopBar = preload("res://addons/storybook/ui/story_top_bar.gd")
const ViewBar = preload("res://addons/storybook/ui/story_view_bar.gd")
const ViewFrame = preload("res://addons/storybook/ui/story_view_frame.gd")
const Transport = preload("res://addons/storybook/ui/story_transport.gd")
const Inspector = preload("res://addons/storybook/ui/story_inspector.gd")
const StoryHome = preload("res://addons/storybook/ui/story_home.gd")
const StoryReport = preload("res://addons/storybook/ui/story_report.gd")
const SPEEDS: Array[float] = [0.25, 0.5, 1.0]

var _runner: StoryRunner
var _session: ParamSession = ParamSession.new()
var _playback: Playback = Playback.new()
var _settings: Settings = Settings.new()
var _entries: Array[Dictionary] = []
## The story opened last (this session or a previous one), offered as Continue on the home page.
var _last_story: String = ""
var _speed: float = 1.0
var _scenario_names: PackedStringArray = []
var _scenario_index: int = 0
## Preset picked in the inspector (0 is the authored values), and whether params changed since.
var _preset_item: int = 0
## Story path to the .tres files its params edited this session, for the unsaved dots in the story list.
var _story_files: Dictionary = {}
var _editor_linked: bool = false
## Focus mode: the story list hidden with S.
var _sidebar_hidden: bool = false
var _compact: bool = false
## In a narrow window: the story list opened from the rail, and the inspector sheet.
var _sidebar_expanded: bool = false
var _sheet_open: bool = false
var _badge: String = ""

@onready var _sidebar: Sidebar = %Sidebar
@onready var _top_bar: TopBar = %TopBar
@onready var _view_bar: ViewBar = %ViewBar
@onready var _view: ViewFrame = %ViewArea
@onready var _transport: Transport = %Transport
@onready var _inspector: Inspector = %Inspector
@onready var _home: StoryHome = %Home
@onready var _report: StoryReport = %StoryReport


func _init() -> void:
	theme = Style.get_theme()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().current_scene == self:
		_use_native_pixels(get_window())
	_playback.start(get_tree())
	_settings.load_file()
	_last_story = _settings.last_story
	_editor_linked = EditorLink.is_available()
	_runner = StoryRunner.new()
	_runner.name = &"StoryRunner"
	_runner.auto_replay = _settings.auto_replay
	add_child(_runner)
	_runner.setup(_view.get_story_viewport(), _view.get_orbit_camera(), _view.get_pan_camera())
	_runner.story_instantiated.connect(_on_story_instantiated)
	_runner.story_started.connect(_on_story_started)
	_runner.scenarios_found.connect(_on_scenarios_found)
	_runner.opened.connect(_on_story_opened)
	_runner.failed.connect(_on_story_failed)
	_runner.finished.connect(_on_story_finished)
	_sidebar.back_pressed.connect(_on_back_pressed)
	_sidebar.home_pressed.connect(show_home)
	_sidebar.story_selected.connect(load_story)
	_sidebar.report_pressed.connect(open_report)
	_sidebar.search_changed.connect(_on_search_changed)
	_sidebar.expand_requested.connect(_on_sidebar_expand_requested)
	_top_bar.sidebar_toggled.connect(toggle_sidebar)
	_top_bar.report_pressed.connect(open_report)
	_top_bar.inspector_toggled.connect(_on_inspector_toggled)
	_view_bar.scenario_chosen.connect(select_scenario)
	_view_bar.resolution_chosen.connect(set_resolution_preset)
	_view_bar.pixel_perfect_toggled.connect(set_pixel_perfect)
	_view.scale_changed.connect(_on_scale_changed)
	_view.retry_pressed.connect(_on_retry)
	_view.replay_pressed.connect(replay)
	_transport.replay_pressed.connect(replay)
	_transport.pause_toggled.connect(set_paused)
	_transport.speed_chosen.connect(set_speed)
	_transport.auto_replay_toggled.connect(set_auto_replay)
	_transport.sound_toggled.connect(_set_sound_enabled)
	_inspector.param_changed.connect(set_param_value)
	_inspector.action_pressed.connect(run_action)
	_inspector.save_pressed.connect(save_dirty)
	_inspector.revert_pressed.connect(revert_dirty)
	_inspector.param_reset.connect(reset_param)
	_inspector.reset_all_pressed.connect(reset_all_params)
	_inspector.preset_chosen.connect(apply_preset)
	_inspector.copy_values_pressed.connect(copy_param_values)
	_inspector.add_preset_pressed.connect(add_preset_in_editor)
	_inspector.editor_presets_available = _editor_linked
	_home.story_chosen.connect(load_story)
	_home.refresh_pressed.connect(refresh_catalog)
	_home.clear_search_pressed.connect(_sidebar.clear_search)
	_report.issue_count_changed.connect(_on_report_issue_count_changed)
	_report.open_story_requested.connect(load_story)
	_session.dirty_changed.connect(_on_dirty_changed)
	resized.connect(_update_layout)
	_set_sound_enabled(not Playback.starts_muted())
	_top_bar.set_editor_linked(_editor_linked)
	_transport.set_paused(_playback.is_paused())
	_transport.set_auto_replay(_settings.auto_replay)
	_top_bar.set_inspector_open(not _settings.inspector_collapsed)
	_view.resolution_override = _settings.resolution_override
	_view.pixel_perfect_default = ViewFrame.project_prefers_pixel_perfect() if _settings.pixel_perfect < 0 else _settings.pixel_perfect == 1
	_view_bar.set_resolution_items(ViewFrame.get_resolution_labels(), ViewFrame.get_resolution_item(_settings.resolution_override))
	refresh_catalog()
	_update_layout()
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
	var paused: bool = _playback.is_paused()
	_transport.set_paused(paused)
	if _runner.get_instance() == null:
		_set_badge("")
		return
	_transport.set_elapsed(_runner.get_elapsed(), _runner.get_duration())
	var speed: String = "" if is_equal_approx(_speed, 1.0) else "%s speed" % Transport.SPEED_LABELS[SPEEDS.find(_speed)].trim_suffix("×")
	if paused:
		_set_badge("Paused" + (" · " + speed if not speed.is_empty() else ""))
	else:
		_set_badge(speed)


## Draws the browser at the screen's own pixels. Run as the main scene, the window takes the project's stretch
## settings (made for the game), which would scale the whole browser up in a large or fullscreen window and
## make the stage's whole-number scaling land on fractional screen pixels.
static func _use_native_pixels(window: Window) -> void:
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	window.content_scale_factor = 1.0


## Rescans the stories root and rebuilds the list.
func refresh_catalog() -> void:
	_entries = StoryCatalog.scan()
	StoryCatalog.apply_titles(_entries, _settings.titles)
	StoryCatalog.apply_info(_entries, _settings.story_info)
	_sidebar.set_entries(_entries)
	_sidebar.set_unsaved(_get_unsaved_stories())
	if _home.visible:
		_home.populate(_entries, _last_story)


## Starts loading a story scene; it runs as soon as the load finishes.
func load_story(path: String) -> void:
	if _runner.is_current(path):
		return
	_session.end()
	_scenario_names = []
	_scenario_index = 0
	_preset_item = 0
	_view_bar.clear()
	_inspector.show_presets([])
	_view.hide_overlays()
	_show_stage(true)
	_transport.set_enabled(false)
	_sidebar.select(path)
	var entry: Dictionary = _find_entry(path)
	var title: String = entry.get("title", path.get_file().trim_suffix(StoryCatalog.STORY_SUFFIX).capitalize())
	_top_bar.set_title(_folder_title(entry.get("group", "")), title)
	_inspector.show_loading(title)
	_runner.open(path)
	if _runner.is_loading():
		_view.show_loading(path)


## Leaves the running story and shows the home page, rescanning the stories root for new files.
func show_home() -> void:
	refresh_catalog()
	_runner.close()
	_session.end()
	_scenario_names = []
	_inspector.clear()
	_inspector.show_presets([])
	_view_bar.clear()
	_sidebar.select("home")
	_view.clear_story()
	_transport.set_enabled(false)
	_home.set_query(_sidebar.get_query())
	_home.populate(_entries, _last_story)
	_top_bar.set_title("", _home.get_heading())
	_show_stage(false)


## Restarts the current story from scratch; resource edits persist, node edits are re-applied.
func replay() -> void:
	if _view.is_finished_shown():
		_view.hide_overlays()
		set_paused(false)
	_runner.replay()


func set_paused(paused: bool) -> void:
	_playback.set_paused(paused)
	_transport.set_paused(paused)


func set_speed(speed: float) -> void:
	_speed = speed
	_playback.set_speed(speed)
	_transport.set_speed(speed)


func set_auto_replay(enabled: bool) -> void:
	_runner.auto_replay = enabled
	_settings.auto_replay = enabled
	_transport.set_auto_replay(enabled)
	_save_settings()


## Runs scenario `index` of the open collection.
func select_scenario(index: int) -> void:
	if index < 0 or index >= _scenario_names.size():
		return
	_scenario_index = index
	_view_bar.select_scenario(index)
	_view.hide_overlays()
	_runner.select_scenario(index)


## Picks the design resolution of 2D and UI stories: item 0 is each story's own, 1 the project's window
## size, then the presets.
func set_resolution_preset(item: int) -> void:
	if item < 0 or item >= ViewFrame.FIXED_ITEMS + ViewFrame.RESOLUTION_PRESETS.size():
		return
	_settings.resolution_override = ViewFrame.get_resolution_size(item)
	_view.resolution_override = _settings.resolution_override
	_view_bar.select_resolution(item)
	_view.apply_view_mode()
	_save_settings()


## Turns integer-only scaling on or off for stories whose definition leaves it to the view bar.
func set_pixel_perfect(enabled: bool) -> void:
	_settings.pixel_perfect = int(enabled)
	_view.pixel_perfect_default = enabled
	_view.apply_view_mode()
	_view_bar.set_pixel_perfect(_view.is_pixel_perfect(), _view.is_pixel_perfect_fixed())
	_view_bar.set_story_resolution(_view.get_story_design_size())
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
	_preset_item = item
	_inspector.select_preset(item)
	replay()
	_rebuild_inspector()


## Puts param `index` back to its authored value (or its value on disk).
func reset_param(index: int) -> void:
	var story: Node = _runner.get_instance()
	if story == null:
		return
	if _session.reset(story, index):
		replay()
	_inspector.set_preset_edited(true)
	_rebuild_inspector()


## Puts every param back to its authored value (and the preset picker to "Authored values").
func reset_all_params() -> void:
	var story: Node = _runner.get_instance()
	if story == null:
		return
	_session.reset_all(story)
	_preset_item = 0
	_inspector.select_preset(0)
	replay()
	_rebuild_inspector()


## Copies every param's current value to the clipboard as a StoryPreset values dictionary, and returns it.
func copy_param_values() -> Dictionary:
	var story: Node = _runner.get_instance()
	if story == null:
		return {}
	var values: Dictionary = _session.get_values(story)
	DisplayServer.clipboard_set(var_to_str(values))
	_view.toast("Copied %d values. Paste them into a StoryPreset's values." % values.size())
	return values


## Asks the editor (with the Storybook plugin on) to add the current param values as a new preset of the
## story's StoryDefinition. Returns whether the request was sent.
func add_preset_in_editor() -> bool:
	var story: Node = _runner.get_instance()
	if story == null:
		return false
	var sent: bool = EditorLink.send_preset(_runner.get_story_path(), _session.get_values(story))
	_view.toast("Sent to the editor: the new preset is in the StoryDefinition. Save the scene there." if sent
			else "No editor with the Storybook plugin is listening.")
	return sent


## Opens the session report drawer for the story on the stage (or just the issue list on Home).
func open_report() -> void:
	var path: String = _runner.get_story_path() if not _home.visible else ""
	var scenario: String = _scenario_names[_scenario_index] if _scenario_index < _scenario_names.size() else ""
	_report.open_for_story(_top_bar.get_title(), path, scenario, _find_entry(path).get("type", ""))


## Hides or shows the story list (focus mode).
func toggle_sidebar() -> void:
	if _compact:
		_sidebar_expanded = not _sidebar_expanded
	else:
		_sidebar_hidden = not _sidebar_hidden
	_update_layout()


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
	var definition: StoryDefinition = _runner.get_definition()
	if story == null or definition == null:
		return
	var param: StoryParam = definition.params[index] if index >= 0 and index < definition.params.size() else null
	if param != null and param.is_saveable():
		var files: PackedStringArray = _story_files.get(_runner.get_story_path(), PackedStringArray())
		if not files.has(param.target_resource.resource_path):
			files.append(param.target_resource.resource_path)
			_story_files[_runner.get_story_path()] = files
	var needs_replay: bool = _session.set_value(story, index, value)
	_inspector.set_row_changed(index, _session.is_changed(index))
	_inspector.set_preset_edited(true)
	_on_dirty_changed()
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
	var saved: PackedStringArray = []
	for path: String in results:
		if results[path] == OK:
			saved.append(path)
	var reloaded: bool = EditorLink.send_saved(saved)
	_inspector.set_save_result(results, reloaded)
	if saved.size() == results.size() and not saved.is_empty():
		var names: String = saved[0].get_file() if saved.size() == 1 else "%d files" % saved.size()
		_view.toast("Saved %s.%s" % [names, " The editor reloaded it." if reloaded else ""])
	_refresh_row_marks()
	return results


## Puts every unsaved .tres value back to the one on disk and replays.
func revert_dirty() -> void:
	_session.revert_all()
	if _runner.get_instance() != null:
		replay()
		_rebuild_inspector()
	_view.toast("Reverted unsaved changes.")


func _on_story_instantiated(story: Node, definition: StoryDefinition, first_run: bool) -> void:
	if first_run:
		_session.begin(definition.params)
	_session.apply_to(story)
	_view.set_story(story, definition)
	_view_bar.set_view_controls_visible(_view.supports_design_size())
	_view_bar.set_pixel_perfect(_view.is_pixel_perfect(), _view.is_pixel_perfect_fixed())
	_view_bar.set_story_resolution(_view.get_story_design_size())


func _on_story_started(story: Node, definition: StoryDefinition, first_run: bool) -> void:
	if first_run:
		var path: String = _runner.get_story_path()
		var title: String = _runner.get_title()
		_top_bar.set_title(_folder_title(_find_entry(path).get("group", "")), title)
		_remember_story(path, title, {
			"type": Style.type_of(story),
			"scenarios": _scenario_names.size(),
			"presets": definition.presets.size() if _scenario_names.is_empty() else 0,
		})
		var preset_names: PackedStringArray = []
		for preset: StoryPreset in definition.presets:
			preset_names.append(preset.name if preset != null else "")
		_preset_item = 0
		_inspector.show_presets(preset_names)
		_inspector.show_story(story, definition, _session.get_overrides(), title)
		_on_scale_changed(-1.0, false)
		_view_bar.set_camera(definition.get_preview_camera())
		_refresh_row_marks()
		_transport.set_enabled(true)
		_view.focus_preview()
	_inspector.show_action_output("")
	_view.hide_overlays()
	story_replayed.emit()


func _on_scenarios_found(names: PackedStringArray) -> void:
	_scenario_names = names
	_scenario_index = 0
	_view_bar.show_scenarios(names)


func _on_story_opened(path: String) -> void:
	_last_story = path
	_save_settings()
	_view.cache_thumbnail(path)
	story_loaded.emit(path)


func _on_story_failed(path: String, reason: String) -> void:
	_view.show_failure(path, reason)
	_inspector.clear()
	_transport.set_enabled(false)
	story_failed.emit(path, reason)


func _on_story_finished() -> void:
	set_paused(true)
	_view.show_finished(_runner.get_duration())


func _on_retry() -> void:
	var path: String = _runner.get_story_path()
	_runner.close()
	if not path.is_empty():
		load_story(path)


func _on_dirty_changed() -> void:
	_inspector.set_dirty_files(_session.get_dirty_files(), _editor_linked)
	_sidebar.set_unsaved(_get_unsaved_stories())
	dirty_changed.emit()


func _on_scale_changed(view_scale: float, integer: bool) -> void:
	if view_scale >= 0.0:
		_view_bar.set_view_scale(view_scale, integer)
	var design: Vector2i = _view.get_design_size()
	var stage: Vector2 = _view.get_stage_rect().size
	var downscaled: bool = design != Vector2i.ZERO and (stage.x < design.x or stage.y < design.y)
	_inspector.set_note("The stage is smaller than %d × %d, so the story is shown downscaled. Pick a smaller resolution or widen the window to see it 1:1." % [design.x, design.y]
			if downscaled else "")


func _on_search_changed(query: String) -> void:
	_home.set_query(query)
	if _home.visible:
		_top_bar.set_title("", _home.get_heading())


func _on_sidebar_expand_requested(search: bool) -> void:
	_sidebar_expanded = true
	_update_layout()
	if search:
		_sidebar.focus_search()


func _on_inspector_toggled(open: bool) -> void:
	if _compact:
		_sheet_open = open
	else:
		_settings.inspector_collapsed = not open
		_save_settings()
	_update_inspector()


func _on_report_issue_count_changed(count: int) -> void:
	_sidebar.set_issue_count(count)
	_top_bar.set_report_count(count)


func _on_back_pressed() -> void:
	if exit_requested.get_connections().is_empty() and get_tree().current_scene == self:
		get_tree().quit()
		return
	exit_requested.emit()


# ------------------------------------------------------------------------------------------------------------
# Keyboard


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or _report.is_open():
		return
	if key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	# The stage keeps every key while it has focus, so stories get their own input.
	if _view.has_preview_focus():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	if _handle_key(key.keycode):
		get_viewport().set_input_as_handled()


## Runs the browser shortcut for `keycode`; returns whether it was one.
func _handle_key(keycode: Key) -> bool:
	var story_open: bool = _runner.get_instance() != null and not _home.visible
	match keycode:
		KEY_SLASH:
			if _compact:
				_sidebar_expanded = true
			_sidebar_hidden = false
			_update_layout()
			_sidebar.focus_search()
		KEY_S:
			toggle_sidebar()
		KEY_I:
			if not _home.visible:
				_top_bar.set_inspector_open(not _is_inspector_open())
				_on_inspector_toggled(not _is_inspector_open())
		KEY_ENTER, KEY_KP_ENTER:
			if not _home.visible or _home.get_continue_path().is_empty():
				return false
			load_story(_home.get_continue_path())
		KEY_SPACE:
			if not story_open:
				return false
			set_paused(not _playback.is_paused())
		KEY_R:
			if not story_open:
				return false
			replay()
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			var at: int = maxi(SPEEDS.find(_speed), 0)
			set_speed(SPEEDS[clampi(at + (1 if keycode == KEY_BRACKETRIGHT else -1), 0, SPEEDS.size() - 1)])
		KEY_F:
			if not story_open:
				return false
			match _runner.get_definition().get_preview_camera():
				StoryDefinition.PreviewCamera.PAN_2D:
					_view.get_pan_camera().refocus()
				StoryDefinition.PreviewCamera.ORBIT_3D:
					_view.get_orbit_camera().refocus()
				_:
					return false
		_:
			if keycode >= KEY_1 and keycode <= KEY_9 and story_open and keycode - KEY_1 < _scenario_names.size():
				select_scenario(keycode - KEY_1)
			else:
				return false
	return true


# ------------------------------------------------------------------------------------------------------------
# Layout


## Shows the stage (view bar, stage, transport) or the home page in the centre column.
func _show_stage(stage: bool) -> void:
	_view_bar.visible = stage
	_view.visible = stage
	_transport.visible = stage
	_home.visible = not stage
	_view.show_preview(stage)
	_top_bar.set_inspector_available(stage)
	_update_inspector()


func _update_layout() -> void:
	var compact: bool = size.x > 0.0 and size.x < Style.COMPACT_WIDTH
	if compact != _compact:
		_compact = compact
		_sidebar_expanded = false
		_sheet_open = false
	_sidebar.visible = not _sidebar_hidden or _compact
	_sidebar.set_compact(_compact and not _sidebar_expanded)
	_top_bar.set_sidebar_hidden(_sidebar_hidden and not _compact)
	_transport.set_compact(_compact)
	_inspector.top_level = _compact
	_inspector.set_sheet(_compact)
	_top_bar.set_inspector_open(_is_inspector_open())
	_update_inspector()


func _is_inspector_open() -> bool:
	return _sheet_open if _compact else not _settings.inspector_collapsed


func _update_inspector() -> void:
	_inspector.visible = not _home.visible and _is_inspector_open()
	if _compact and _inspector.visible:
		# A sheet over the stage, between the top bar and the transport.
		var top: float = Style.TOP_BAR_HEIGHT
		_inspector.global_position = global_position + Vector2(size.x - Style.INSPECTOR_WIDTH, top)
		_inspector.size = Vector2(Style.INSPECTOR_WIDTH, size.y - top - Style.TRANSPORT_HEIGHT)


# ------------------------------------------------------------------------------------------------------------
# Helpers


## Remembers a story's title (when it differs from the file name) and its type and counts for the list and
## cards, for this and the next session.
func _remember_story(path: String, title: String, info: Dictionary) -> void:
	var changed: bool = false
	var file_title: String = path.get_file().trim_suffix(StoryCatalog.STORY_SUFFIX).capitalize()
	if _settings.titles.get(path, file_title) != title:
		if title == file_title:
			_settings.titles.erase(path)
		else:
			_settings.titles[path] = title
		changed = true
	if _settings.story_info.get(path, {}) != info:
		_settings.story_info[path] = info
		changed = true
	if not changed:
		return
	_save_settings()
	refresh_catalog()
	_sidebar.select(path)


## Rebuilds the param widgets from the current values (after a reset or preset changed several at once).
func _rebuild_inspector() -> void:
	var definition: StoryDefinition = _runner.get_definition()
	if definition != null:
		_inspector.show_story(_runner.get_instance(), definition, _session.get_overrides(), _runner.get_title())
		_on_dirty_changed()
		_refresh_row_marks()


func _refresh_row_marks() -> void:
	var definition: StoryDefinition = _runner.get_definition()
	if definition != null:
		for index: int in definition.params.size():
			_inspector.set_row_changed(index, _session.is_changed(index))


func _get_unsaved_stories() -> PackedStringArray:
	var dirty: PackedStringArray = _session.get_dirty_paths()
	var stories: PackedStringArray = []
	for story: String in _story_files:
		for file: String in _story_files[story]:
			if dirty.has(file):
				stories.append(story)
				break
	return stories


func _find_entry(path: String) -> Dictionary:
	for entry: Dictionary in _entries:
		if entry["path"] == path:
			return entry
	return {}


static func _folder_title(group: String) -> String:
	var parts: PackedStringArray = []
	for segment: String in group.split("/", false):
		parts.append(segment.capitalize())
	return " › ".join(parts)


func _set_badge(text: String) -> void:
	if text != _badge:
		_badge = text
		_view.set_badge(text)


func _set_sound_enabled(enabled: bool) -> void:
	_playback.set_sound_enabled(enabled)
	_transport.set_sound_enabled(enabled)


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
