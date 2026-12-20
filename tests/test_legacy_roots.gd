extends RefCounted
## Legacy roots turn into a StoryDefinition carrying their exports; definitions win; non-stories stay null.

const LegacyStoryRoots = preload("res://addons/storybook/core/story_legacy_roots.gd")


func run(t: SceneTree) -> void:
	var legacy_3d: Node = load("res://tests/fixtures/legacy_3d.story.tscn").instantiate()
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(legacy_3d)
	t.check(definition != null, "3D legacy root gets a definition")
	t.check_eq(definition.get_title(), "Legacy 3D root", "3D title")
	t.check_eq(definition.duration, 5.0, "3D duration")
	t.check_eq(definition.get_preview_camera(), StoryDefinition.PreviewCamera.ORBIT_3D, "3D legacy root uses the orbit camera")
	t.check_eq(definition.focus_distance, 4.0, "3D focus distance")
	t.check_eq(definition.params.size(), 1, "3D params carried")
	t.check(LegacyStoryRoots.ensure_definition(legacy_3d) == definition, "second call returns the same definition")
	t.check_eq(legacy_3d.get_child_count(), 3, "definition added once")
	legacy_3d.free()

	var legacy_ui: Node = load("res://tests/fixtures/legacy_ui.story.tscn").instantiate()
	definition = LegacyStoryRoots.ensure_definition(legacy_ui)
	t.check_eq(definition.reference_resolution, Vector2i(1920, 1080), "UI default resolution kept")
	t.check_eq(definition.scenarios.size(), 2, "UI scenarios carried")
	t.check_eq(definition.get_preview_camera(), StoryDefinition.PreviewCamera.SCENE, "UI root uses its own camera")
	legacy_ui.free()

	var course: Node = load("res://stories/gameplay/obstacle_course.story.tscn").instantiate()
	t.check(LegacyStoryRoots.ensure_definition(course) == StoryDefinition.find_in(course), "authored definition returned")
	t.check_eq(StoryDefinition.find_in(course).get_title(), "Obstacle Course", "title from the scene file")
	course.free()

	var plain: Node = load("res://tests/fixtures/not_a_story.story.tscn").instantiate()
	t.check(LegacyStoryRoots.ensure_definition(plain) == null, "plain scene is not a story")
	t.check_eq(plain.get_child_count(), 0, "plain scene untouched")
	t.check(not StoryRoot.is_story(plain), "deprecated StoryRoot shim still answers")
	plain.free()
