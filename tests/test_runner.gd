extends RefCounted
## StoryRunner opens, replays, expands collections, switches scenarios, fails cleanly and auto-replays.

var _started: Array = []
var _failures: Array = []
var _scenario_names: PackedStringArray = []


func run(t: SceneTree) -> void:
	var viewport: SubViewport = SubViewport.new()
	t.root.add_child(viewport)
	var runner: StoryRunner = StoryRunner.new()
	runner.auto_replay = false
	t.root.add_child(runner)
	runner.setup(viewport)
	runner.story_started.connect(func(story: Node, _definition: StoryDefinition, first_run: bool) -> void:
		_started.append([story, first_run]))
	runner.failed.connect(func(path: String, reason: String) -> void: _failures.append([path, reason]))
	runner.scenarios_found.connect(func(names: PackedStringArray) -> void: _scenario_names = names)

	await _open(t, runner, "res://stories/gameplay/obstacle_course.story.tscn")
	var first: Node = runner.get_instance()
	t.check(first != null and first.get_parent() == viewport, "story runs in the viewport")
	t.check_eq(runner.get_title(), "Obstacle Course", "title")
	t.check_eq(_started.size(), 1, "started once")
	t.check(_started[0][1], "first run flagged")
	runner.replay()
	t.check(runner.get_instance() != first and _started.size() == 2 and not _started[1][1], "replay starts a new instance")
	runner.open("res://stories/gameplay/obstacle_course.story.tscn")
	t.check(not runner.is_loading() and _started.size() == 2, "opening the open story does nothing")

	await _open(t, runner, "res://tests/fixtures/legacy_ui.story.tscn")
	t.check_eq(_scenario_names, PackedStringArray(["Low Charge", "Normal Charge"]), "scenario names")
	t.check_eq(runner.get_title(), "Legacy UI collection", "collection keeps its own title")
	t.check_eq(runner.get_instance().get(&"charge"), 15, "first scenario runs")
	t.check_eq(runner.get_scenario_path(), "res://stories/interface/battery/low_charge.story.tscn", "scenario path")
	runner.select_scenario(1)
	t.check_eq(runner.get_instance().get(&"charge"), 72, "second scenario runs")
	t.check_eq(runner.get_title(), "Legacy UI collection", "title kept across scenarios")

	await _open(t, runner, "res://tests/fixtures/legacy_3d.story.tscn")
	t.check(viewport.get_camera_3d() != null and viewport.get_camera_3d() is StoryOrbitCamera, "legacy 3D uses the orbit camera")
	t.check_eq(runner.get_duration(), 5.0, "legacy duration")

	await _open(t, runner, "res://tests/fixtures/not_a_story.story.tscn")
	t.check(runner.get_instance() == null, "non-story does not run")
	t.check(not _failures.is_empty() and String(_failures[-1][1]).contains("missing story metadata"), "non-story fails")
	runner.open("res://tests/fixtures/missing.story.tscn")
	t.check(String(_failures[-1][1]).begins_with("Cannot load"), "missing file fails")

	await _open(t, runner, "res://stories/three_d/turntable.story.tscn")
	runner.auto_replay = true
	runner.get_definition().duration = 0.05
	var before: int = _started.size()
	await t.create_timer(0.3).timeout
	t.check(_started.size() > before, "auto-replay after the duration")

	await _open(t, runner, "res://stories/gameplay/pixel_turret.story.tscn")
	var pan: StoryPanCamera2D = runner.get_pan_camera()
	t.check(pan.enabled and viewport.get_camera_2d() == pan, "PAN_2D makes the pan camera current")
	t.check_eq(pan.position, Vector2(160, 90), "pan camera framed on focus_point_2d")
	pan.integer_zoom = true
	pan.frame(Vector2(10.4, 3.6), 2.6)
	t.check_eq(pan.zoom, Vector2(3, 3), "integer zoom rounds to whole steps")
	t.check_eq(pan.position, Vector2(10, 4), "integer zoom keeps whole-pixel positions")
	await _open(t, runner, "res://stories/gameplay/obstacle_course.story.tscn")
	t.check(not pan.enabled, "other stories leave the pan camera off")

	runner.close()
	t.check(runner.get_instance() == null and runner.get_story_path().is_empty(), "close clears the story")
	await t.frames(2)
	t.check_eq(viewport.get_child_count(), 2, "only the preview cameras are left in the viewport")
	runner.queue_free()
	viewport.queue_free()


func _open(t: SceneTree, runner: StoryRunner, path: String) -> void:
	runner.open(path)
	while runner.is_loading():
		await t.process_frame
