extends RefCounted
## The browser scene: keyboard focus after picking a story, the pause button following the game's pause,
## no inspector on the home page, cached story titles and types, the editor plugin's launch handoff and
## Exit, browser shortcuts, the finished state, search, the session report and the narrow layout.

const HOST_SCENE: String = "res://addons/storybook/ui/story_host.tscn"
const COURSE: String = "res://stories/gameplay/obstacle_course.story.tscn"
const SPAWNER: String = "res://tests/fixtures/spawner_2d.story.tscn"
const TURRET: String = "res://stories/gameplay/pixel_turret.story.tscn"
## The test window is the project's size (narrow); the host gets a wide size of its own.
const WIDE: Vector2 = Vector2(1600, 900)
const LOW: String = "res://stories/interface/battery/low_charge.story.tscn"


func run(t: SceneTree) -> void:
	var host: StoryHost = _add_host(t)
	host.show_home()
	await _test_focus(t, host)
	await _test_pause_follows_tree(t, host)
	_test_home_has_no_inspector(t, host)
	await _test_presets_and_view(t, host)
	await _test_shortcuts(t, host)
	await _test_finished(t, host)
	_test_search_and_report(t, host)
	await _test_narrow(t, host)
	host.queue_free()
	await t.frames(1)
	await _test_titles(t)
	await _test_launch_story(t)
	await _test_start_muted(t)


func _test_focus(t: SceneTree, host: StoryHost) -> void:
	var sidebar: StoryHost.Sidebar = host.get_node("%Sidebar")
	# Low Charge: the next row (Normal Charge) is a story, so Down in the list must not open it.
	var row: Button = sidebar.get_row(LOW)
	row.grab_focus()
	row.pressed.emit()
	while host.is_loading_story():
		await t.process_frame
	await t.frames(2)
	t.check_eq(host.get_current_path(), LOW, "picking in the list opens the story")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_DOWN
	key.physical_keycode = KEY_DOWN
	key.pressed = true
	for _press: int in 2:
		var down: InputEventKey = key.duplicate()
		Input.parse_input_event(down)
		var up: InputEventKey = key.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		await t.frames(3)
	t.check_eq(host.get_current_path(), LOW, "arrow keys meant for the story do not switch stories")
	t.check(host.get_node("%ViewportContainer").has_focus(), "the preview has focus after a story starts")
	host.load_story(SPAWNER)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(2)
	var press: InputEventKey = key.duplicate()
	Input.parse_input_event(press)
	await t.frames(2)
	t.check_eq(host.get_story_instance().get(&"keys_seen"), 1, "keys reach the story while the preview has focus")


func _test_pause_follows_tree(t: SceneTree, host: StoryHost) -> void:
	var pause_button: Button = host.get_node("%PauseButton")
	t.paused = true
	await t.frames(2)
	t.check(pause_button.button_pressed, "pause button follows a pause from outside")
	t.paused = false
	await t.frames(2)
	t.check(not pause_button.button_pressed, "and the unpause")


func _test_home_has_no_inspector(t: SceneTree, host: StoryHost) -> void:
	host.show_home()
	var inspector_button: Button = host.get_node("%InspectorButton")
	inspector_button.button_pressed = false
	inspector_button.button_pressed = true
	t.check(not host.get_node("%Inspector").visible, "toggling the inspector on the home page shows no panel")


## A definition title that differs from the file name replaces the catalog's, now and next session.
func _test_titles(t: SceneTree) -> void:
	var previous_root: Variant = ProjectSettings.get_setting(StoryCatalog.SETTING_STORIES_ROOT)
	ProjectSettings.set_setting(StoryCatalog.SETTING_STORIES_ROOT, "res://tests/fixtures")
	var host: StoryHost = _add_host(t)
	var sidebar: StoryHost.Sidebar = host.get_node("%Sidebar")
	t.check(sidebar.get_row(SPAWNER) != null, "fixture listed")
	host.load_story(SPAWNER)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(1)
	t.check_eq(sidebar.get_row_title(SPAWNER), "Spawner 2D", "list shows the definition title")
	host.queue_free()
	await t.frames(1)
	host = _add_host(t)
	sidebar = host.get_node("%Sidebar")
	t.check_eq(sidebar.get_row_title(SPAWNER), "Spawner 2D", "title remembered next session")
	t.check_eq((sidebar.get_row(SPAWNER) as StoryHost.Sidebar.Row).kind, "2D", "type remembered for the list")
	host.queue_free()
	await t.frames(1)
	ProjectSettings.set_setting(StoryCatalog.SETTING_STORIES_ROOT, previous_root)


func _test_presets_and_view(t: SceneTree, host: StoryHost) -> void:
	host.load_story(TURRET)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(2)
	var preset_option: OptionButton = host.get_node("%PresetOption")
	t.check(preset_option.is_visible_in_tree(), "preset picker shown for a story with presets")
	t.check_eq(preset_option.item_count, 3, "authored values plus two presets")
	var before: Node = host.get_story_instance()
	preset_option.select(1)
	preset_option.item_selected.emit(1)
	await t.frames(1)
	t.check(host.get_story_instance() != before, "choosing a preset replays")
	t.check_eq(host.get_story_instance().get(&"bullet_speed"), 240.0, "the replay has the preset's values")
	host.reset_param(1)
	await t.frames(1)
	t.check_eq(host.get_story_instance().get(&"bullet_speed"), 120.0, "reset puts one param back")
	t.check_eq(host.get_story_instance().get(&"fire_interval"), 0.1, "other preset values stay")
	t.check_eq(host.copy_param_values().get(&"fire_interval"), 0.1, "copy returns the current values")
	var pixel_button: Button = host.get_node("%PixelButton")
	t.check(pixel_button.button_pressed and pixel_button.disabled, "pixel-perfect fixed on by the story")
	host.load_story(COURSE)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(1)
	t.check(not preset_option.is_visible_in_tree(), "no preset picker for a story without presets")
	t.check(not pixel_button.disabled, "pixel-perfect follows the toolbar for INHERIT stories")
	var was: bool = pixel_button.button_pressed
	host.set_pixel_perfect(not was)
	t.check_eq(pixel_button.button_pressed, not was, "toggle applies")
	host.set_pixel_perfect(was)


## The editor plugin hands a story over in the settings file; the browser opens it once and forgets it.
func _test_launch_story(t: SceneTree) -> void:
	var settings: StoryHost.Settings = StoryHost.Settings.new()
	settings.load_file()
	settings.launch_story = COURSE
	settings.save_file()
	var host: StoryHost = _add_host(t)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(1)
	t.check_eq(host.get_current_path(), COURSE, "the handed-over story opens at start")
	settings.load_file()
	t.check_eq(settings.launch_story, "", "the handover is used once")
	var exits: Array[int] = [0]
	host.exit_requested.connect(func() -> void: exits[0] += 1)
	host.get_node("%BackButton").pressed.emit()
	t.check_eq(exits[0], 1, "Back asks the owner to leave when one listens")
	t.check(not host.add_preset_in_editor(), "no preset request without an editor listening")
	host.queue_free()
	await t.frames(1)


## The project setting decides how the sound starts, and the button still switches it.
func _test_start_muted(t: SceneTree) -> void:
	var setting: String = StoryHost.Playback.SETTING_START_MUTED
	var previous: Variant = ProjectSettings.get_setting(setting)
	var was_muted: bool = AudioServer.is_bus_mute(0)
	for value: Variant in [null, true, false]:
		ProjectSettings.set_setting(setting, value)
		var muted: bool = value != false
		var host: StoryHost = _add_host(t)
		var button: Button = host.get_node("%SoundButton")
		t.check_eq(AudioServer.is_bus_mute(0), muted, "start_muted %s: master bus" % value)
		t.check_eq(button.button_pressed, not muted, "start_muted %s: sound button" % value)
		button.button_pressed = muted
		t.check_eq(AudioServer.is_bus_mute(0), not muted, "start_muted %s: the button switches it" % value)
		host.queue_free()
		await t.frames(1)
		t.check_eq(AudioServer.is_bus_mute(0), was_muted, "start_muted %s: put back on closing" % value)
	ProjectSettings.set_setting(setting, previous)


## Browser keys work while the stage does not have focus, and leave the story's keys alone while it does.
func _test_shortcuts(t: SceneTree, host: StoryHost) -> void:
	host.load_story(COURSE)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(1)
	var stage: Control = host.get_node("%ViewportContainer")
	var pause_button: Button = host.get_node("%PauseButton")
	stage.grab_focus()
	await _press(t, KEY_SPACE)
	t.check(not pause_button.button_pressed, "Space goes to the story while the stage has focus")
	stage.release_focus()
	await _press(t, KEY_SPACE)
	t.check(pause_button.button_pressed, "Space pauses while the stage does not have focus")
	await _press(t, KEY_SPACE)
	t.check(not pause_button.button_pressed, "and plays again")
	var before: Node = host.get_story_instance()
	await _press(t, KEY_R)
	t.check(host.get_story_instance() != before, "R replays")
	await _press(t, KEY_BRACKETLEFT)
	t.check_eq(Engine.time_scale, 0.5, "[ slows down")
	await _press(t, KEY_BRACKETRIGHT)
	t.check_eq(Engine.time_scale, 1.0, "] speeds up")
	var inspector: Control = host.get_node("%Inspector")
	var was_open: bool = inspector.visible
	await _press(t, KEY_I)
	t.check_eq(inspector.visible, not was_open, "I toggles the inspector")
	await _press(t, KEY_I)
	var sidebar: Control = host.get_node("%Sidebar")
	await _press(t, KEY_S)
	t.check(not sidebar.visible, "S hides the story list")
	await _press(t, KEY_S)
	t.check(sidebar.visible, "and shows it again")


## With auto-replay off, the story pauses when it reaches its duration and offers Replay.
func _test_finished(t: SceneTree, host: StoryHost) -> void:
	var view: StoryHost.ViewFrame = host.get_node("%ViewArea")
	host.set_auto_replay(false)
	var runner: StoryRunner = host.get_node("StoryRunner")
	runner.finished.emit()
	await t.frames(1)
	t.check(view.is_finished_shown() and t.paused, "finished: paused, with the finished card")
	host.replay()
	await t.frames(1)
	t.check(not view.is_finished_shown() and not t.paused, "Replay plays again")
	host.set_auto_replay(true)


func _test_search_and_report(t: SceneTree, host: StoryHost) -> void:
	var sidebar: StoryHost.Sidebar = host.get_node("%Sidebar")
	var search: LineEdit = host.get_node("%Search")
	search.text = "charge"
	search.text_changed.emit("charge")
	t.check(sidebar.get_row(LOW) != null and sidebar.get_row(COURSE) == null, "search filters the list")
	t.check_eq(sidebar.get_first_match(), LOW.get_base_dir().path_join("low_charge.story.tscn"), "first match")
	sidebar.clear_search()
	t.check(sidebar.get_row(COURSE) != null, "clearing the search shows every story")
	var report: StoryHost.StoryReport = host.get_node("%StoryReport")
	host.open_report()
	t.check(report.is_open(), "report drawer opens")
	var feedback: TextEdit = host.get_node("%Feedback")
	feedback.text = "The ball clips the wall."
	t.check(report.add_issue(), "issue added for the story on the stage")
	t.check(report.format_markdown().contains(COURSE), "report names the story file")
	report.close()
	t.check(not report.is_open(), "report drawer closes")


## Below 1200 px the story list becomes a rail and the inspector a sheet.
func _test_narrow(t: SceneTree, host: StoryHost) -> void:
	var sidebar: StoryHost.Sidebar = host.get_node("%Sidebar")
	var inspector: Control = host.get_node("%Inspector")
	host.size = Vector2(1024, 640)
	await t.frames(1)
	t.check(sidebar.is_compact(), "narrow: the story list is a rail")
	t.check(not inspector.visible, "narrow: the inspector sheet starts closed")
	(host.get_node("%InspectorButton") as Button).button_pressed = true
	t.check(inspector.visible and inspector.top_level, "narrow: the inspector opens as a sheet")
	host.size = WIDE
	await t.frames(1)
	t.check(not sidebar.is_compact() and not inspector.top_level, "wide again: list and inspector are back")


func _press(t: SceneTree, keycode: Key) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	Input.parse_input_event(key)
	var up: InputEventKey = key.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await t.frames(2)


func _add_host(t: SceneTree) -> StoryHost:
	var host: StoryHost = load(HOST_SCENE).instantiate()
	host.set_anchors_preset(Control.PRESET_TOP_LEFT)
	host.size = WIDE
	t.root.add_child(host)
	t.current_scene = host
	return host
