extends RefCounted
## Nodes a story adds to the current scene end up in the story's viewport and 2D world, keep their
## position, and are freed on replay and close. Nodes the scene already had are left alone.

const PATH: String = "res://tests/fixtures/spawner_2d.story.tscn"


func run(t: SceneTree) -> void:
	var host: Control = Control.new()
	t.root.add_child(host)
	t.current_scene = host
	var owner_ui: Label = Label.new()
	host.add_child(owner_ui)
	var viewport: SubViewport = SubViewport.new()
	host.add_child(viewport)
	var runner: StoryRunner = StoryRunner.new()
	host.add_child(runner)
	runner.setup(viewport)
	runner.open(PATH)
	while runner.is_loading():
		await t.process_frame
	await t.frames(2)
	var story: Node2D = runner.get_instance() as Node2D
	var spawned: Node = viewport.get_node_or_null("SpawnedNodes")
	t.check(spawned != null, "SpawnedNodes container exists")
	t.check_eq(spawned.get_child_count(), 3, "two caught bodies and the helper's")
	t.check_eq(host.get_child_count(), 3, "nothing left in the current scene")
	t.check(owner_ui.get_parent() == host, "the scene's own children are untouched")
	t.check(runner.get_parent() == host, "the runner is untouched")
	var body: StaticBody2D = spawned.get_child(1) as StaticBody2D
	t.check_eq(spawned.get_child(0).name, &"HelperBody", "helper body first (no deferred move)")
	t.check(body.get_world_2d() == story.get_world_2d(), "caught body is in the story's 2D world")
	t.check_eq(body.position, Vector2(40, 8), "caught body keeps its position")
	t.check(StoryRunner.spawn_parent_for(story) == spawned, "spawn_parent_for inside a story")
	t.check(StoryRunner.spawn_parent_for(owner_ui) == host, "spawn_parent_for outside a story is the current scene")
	t.check(spawned.has_node("HelperBody"), "helper-spawned body went straight in")

	story.spawn_into_current_scene()
	runner.replay()
	await t.frames(2)
	t.check(not is_instance_valid(body), "previous run's bodies freed on replay")
	t.check_eq(host.get_child_count(), 3, "a body spawned just before replay is freed, not kept")
	spawned = viewport.get_node_or_null("SpawnedNodes")
	t.check_eq(spawned.get_child_count(), 3, "new run caught its own bodies")

	runner.story_instantiated.connect(func(_story: Node, definition: StoryDefinition, _first_run: bool) -> void:
		definition.catch_spawned_nodes = false, CONNECT_ONE_SHOT)
	runner.replay()
	await t.frames(2)
	t.check_eq(host.get_child_count(), 5, "a story that opts out leaves its spawned nodes alone")
	for child: Node in host.get_children().slice(3):
		child.free()

	runner.close()
	await t.frames(2)
	t.check_eq(viewport.get_child_count(), 1, "close frees the story and its spawned nodes")
	host.queue_free()
	t.current_scene = null
	await t.frames(1)
