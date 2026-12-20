extends RefCounted
## Param keys, presets, reset and value export in the param session; definition warnings.

const ParamSession = preload("res://addons/storybook/core/story_param_session.gd")
const TURRET: String = "res://stories/gameplay/pixel_turret.story.tscn"


func run(t: SceneTree) -> void:
	_test_keys(t)
	_test_session(t)
	_test_warnings(t)


func _test_keys(t: SceneTree) -> void:
	var param: StoryParam = StoryParam.new()
	param.target_node = NodePath("Body")
	param.property = &"speed"
	t.check_eq(param.get_key(), &"Body:speed", "default key from node and property")
	param.key = &"speed"
	t.check_eq(param.get_key(), &"speed", "explicit key")
	var preset: StoryPreset = StoryPreset.new()
	preset.values = {"speed": 3}
	t.check(preset.has_value(&"speed") and preset.get_value(&"speed") == 3, "preset keys may be Strings")


func _test_session(t: SceneTree) -> void:
	var story: Node = load(TURRET).instantiate()
	var definition: StoryDefinition = StoryDefinition.find_in(story)
	var session: ParamSession = ParamSession.new()
	session.begin(definition.params)
	session.apply_to(story)
	session.apply_preset(story, definition.presets[1])
	t.check_eq(story.get(&"fire_interval"), 1.0, "preset value applied")
	t.check_eq(story.get(&"turret_cell"), Vector2i(10, 12), "preset Vector2i applied")
	t.check(session.is_changed(0) and session.is_changed(2), "preset values count as changed")
	var values: Dictionary = session.get_values(story)
	t.check_eq(values.get(&"turret_cell"), Vector2i(10, 12), "values export changed params")
	t.check_eq(values.get(&"bullet_speed"), 60.0, "values export every param")
	session.reset(story, 2)
	t.check_eq(story.get(&"turret_cell"), Vector2i(4, 17), "reset restores the authored value")
	t.check(not session.is_changed(2), "reset row is unchanged")
	session.reset_all(story)
	t.check_eq(story.get(&"fire_interval"), 0.5, "reset_all restores every authored value")
	t.check(session.get_overrides().is_empty(), "no session values after reset_all")
	var next: Node = load(TURRET).instantiate()
	session.apply_preset(story, definition.presets[0])
	session.apply_to(next)
	t.check_eq(next.get(&"bullet_speed"), 240.0, "preset values carry to the next instance")
	story.free()
	next.free()

	var resource: Resource = load("res://stories/three_d/turntable_settings.tres")
	var before: float = resource.get(&"spin_speed")
	var param: StoryParam = StoryParam.new()
	param.target_resource = resource
	param.property = &"spin_speed"
	session.begin([param] as Array[StoryParam])
	session.set_value(null, 0, before + 1.0)
	t.check(session.has_unsaved(), "resource edit unsaved")
	session.reset(null, 0)
	t.check_eq(resource.get(&"spin_speed"), before, "reset restores the value on disk")
	t.check(not session.has_unsaved(), "reset clears the unsaved edit")


func _test_warnings(t: SceneTree) -> void:
	var story: Node = load(TURRET).instantiate()
	var definition: StoryDefinition = StoryDefinition.find_in(story)
	t.check(definition._get_configuration_warnings().is_empty(), "the example has no warnings")
	definition.params[0].property = &"no_such_property"
	var bad_preset: StoryPreset = StoryPreset.new()
	bad_preset.name = "Bad"
	bad_preset.values = {&"missing_key": 1}
	definition.presets.append(bad_preset)
	var warnings: PackedStringArray = definition._get_configuration_warnings()
	definition.params[0].property = &"fire_interval"
	definition.presets.pop_back()
	t.check_eq(warnings.size(), 2, "missing property and unknown preset key")
	t.check(warnings[0].contains("no_such_property") and warnings[1].contains("missing_key"), "warnings name the problem")
	story.free()
