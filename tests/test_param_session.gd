extends RefCounted
## Node params become session values; .tres params track unsaved edits, save in place and revert.

const ParamSession = preload("res://addons/storybook/core/story_param_session.gd")
const SOURCE: String = "res://stories/three_d/turntable_settings.tres"
const COPY: String = "user://storybook_tests/settings_copy.tres"


func run(t: SceneTree) -> void:
	_test_node_params(t)
	_test_resource_params(t)


func _test_node_params(t: SceneTree) -> void:
	var session: ParamSession = ParamSession.new()
	var param: StoryParam = StoryParam.new()
	param.target_node = NodePath(".")
	param.property = &"position"
	session.begin([param] as Array[StoryParam])
	var story: Node2D = Node2D.new()
	t.check(not session.is_changed(0), "untouched param is unchanged")
	t.check(not session.set_value(story, 0, Vector2(3, 4)), "live param needs no replay")
	t.check_eq(story.position, Vector2(3, 4), "live value applied")
	t.check(session.is_changed(0), "edited param is changed")
	var next: Node2D = Node2D.new()
	session.apply_to(next)
	t.check_eq(next.position, Vector2(3, 4), "session value re-applied to a new instance")
	param.apply_on_replay = true
	t.check(session.set_value(story, 0, Vector2(5, 6)), "apply_on_replay asks for a replay")
	t.check(not session.set_value(story, 7, 1), "out-of-range index is ignored")
	session.begin([param] as Array[StoryParam])
	t.check(not session.is_changed(0), "begin clears session values")
	story.free()
	next.free()


func _test_resource_params(t: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(COPY.get_base_dir())
	DirAccess.copy_absolute(ProjectSettings.globalize_path(SOURCE), ProjectSettings.globalize_path(COPY))
	var resource: Resource = ResourceLoader.load(COPY, "", ResourceLoader.CACHE_MODE_IGNORE)
	resource.take_over_path(COPY)
	var original: float = resource.get(&"spin_speed")
	var param: StoryParam = StoryParam.new()
	param.target_resource = resource
	param.property = &"spin_speed"
	var session: ParamSession = ParamSession.new()
	session.begin([param] as Array[StoryParam])
	var flips: Array[int] = [0]
	session.dirty_changed.connect(func() -> void: flips[0] += 1)
	session.set_value(null, 0, original + 1.0)
	t.check_eq(session.get_dirty_paths(), PackedStringArray([COPY]), "edit is unsaved")
	t.check(session.is_changed(0), "resource param marked changed")
	t.check_eq(flips[0], 1, "dirty_changed on the first edit")
	session.set_value(null, 0, original + 2.0)
	t.check_eq(flips[0], 1, "no dirty_changed for a second edit of the same property")
	session.set_value(null, 0, original)
	t.check(not session.has_unsaved(), "editing back clears the unsaved edit")
	t.check_eq(flips[0], 2, "dirty_changed when it becomes clean")
	session.set_value(null, 0, 1.5)
	var results: Dictionary = session.save()
	t.check_eq(results.get(COPY), OK, "save succeeds")
	t.check(not session.has_unsaved(), "nothing unsaved after save")
	var text: String = FileAccess.get_file_as_string(COPY)
	t.check(text.contains("spin_speed = 1.5"), "file patched in place")
	t.check(text.contains("uid=\""), "uid attributes kept")
	session.set_value(null, 0, 2.5)
	session.revert_all()
	t.check_eq(resource.get(&"spin_speed"), 1.5, "revert restores the saved value")
	t.check(not session.has_unsaved(), "nothing unsaved after revert")
	DirAccess.remove_absolute(COPY)
