extends RefCounted
## The browser scene: keyboard focus after picking a story, the pause button following the game's pause,
## no inspector on the home page, and cached story titles.

const HOST_SCENE: String = "res://addons/storybook/ui/story_host.tscn"
const COURSE: String = "res://stories/gameplay/obstacle_course.story.tscn"
const SPAWNER: String = "res://tests/fixtures/spawner_2d.story.tscn"
const LOW: String = "res://stories/interface/battery/low_charge.story.tscn"


func run(t: SceneTree) -> void:
	var host: StoryHost = load(HOST_SCENE).instantiate()
	t.root.add_child(host)
	t.current_scene = host
	host.show_home()
	await _test_focus(t, host)
	await _test_pause_follows_tree(t, host)
	_test_home_has_no_inspector(t, host)
	host.queue_free()
	await t.frames(1)
	await _test_titles(t)


func _test_focus(t: SceneTree, host: StoryHost) -> void:
	var tree: Tree = host.get_node("%StoryTree")
	tree.grab_focus()
	# Low Charge: the next row (Normal Charge) is a story, so Down in the tree would open it.
	var item: TreeItem = _find(tree.get_root(), LOW)
	item.select(0)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(2)
	t.check_eq(host.get_current_path(), LOW, "picking in the tree opens the story")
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


func _find(item: TreeItem, path: String) -> TreeItem:
	if item == null:
		return null
	if item.get_metadata(0) == path:
		return item
	for child: TreeItem in item.get_children():
		var found: TreeItem = _find(child, path)
		if found != null:
			return found
	return null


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
	var host: StoryHost = load(HOST_SCENE).instantiate()
	t.root.add_child(host)
	t.current_scene = host
	var tree: Tree = host.get_node("%StoryTree")
	var item: TreeItem = _find(tree.get_root(), SPAWNER)
	t.check(item != null, "fixture listed")
	host.load_story(SPAWNER)
	while host.is_loading_story():
		await t.process_frame
	await t.frames(1)
	t.check_eq(_find(tree.get_root(), SPAWNER).get_text(0), "Spawner 2D", "list shows the definition title")
	host.queue_free()
	await t.frames(1)
	host = load(HOST_SCENE).instantiate()
	t.root.add_child(host)
	t.current_scene = host
	tree = host.get_node("%StoryTree")
	t.check_eq(_find(tree.get_root(), SPAWNER).get_text(0), "Spawner 2D", "title remembered next session")
	host.queue_free()
	await t.frames(1)
	ProjectSettings.set_setting(StoryCatalog.SETTING_STORIES_ROOT, previous_root)
