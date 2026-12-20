extends RefCounted
## The editor plugin's story scaffold (it needs no editor): file names, input problems, and the scenes it
## writes for each root type, which the runner then accepts. Also the editor link staying silent without an
## editor.

const Scaffold = preload("res://addons/storybook/editor/story_scaffold.gd")
const EditorLink = preload("res://addons/storybook/core/story_editor_link.gd")
const LegacyStoryRoots = preload("res://addons/storybook/core/story_legacy_roots.gd")
const FOLDER: String = "res://tests/tmp_scaffold/enemies"


func run(t: SceneTree) -> void:
	t.check_eq(Scaffold.file_name_for("Slime patrol"), "slime_patrol", "words joined by underscores")
	t.check_eq(Scaffold.file_name_for("  HUD: low health!  "), "hud_low_health", "punctuation dropped")
	t.check_eq(Scaffold.file_name_for("Boss 2 – phase B"), "boss_2_phase_b", "digits kept, dashes dropped")
	t.check_eq(Scaffold.file_name_for("!!!"), "", "nothing usable")
	t.check_eq(Scaffold.story_path(FOLDER, "Slime patrol"), FOLDER + "/slime_patrol.story.tscn", "path")
	t.check(not Scaffold.describe_problem(FOLDER, "", "Node2D").is_empty(), "a title is needed")
	t.check(not Scaffold.describe_problem("stories", "A", "Node2D").is_empty(), "the folder must be res://")
	t.check(not Scaffold.describe_problem(FOLDER, "A", "Sprite2D").is_empty(), "only offered root types")
	t.check(not Scaffold.describe_problem("res://stories/gameplay", "Obstacle course", "Node2D").is_empty(),
		"an existing story is not overwritten")
	t.check_eq(Scaffold.describe_problem(FOLDER, "Slime patrol", "Node2D"), "", "valid inputs")

	var plain: String = Scaffold.create(FOLDER, "Slime Patrol", "Node2D", "Walks back and forth.")
	t.check_eq(plain, FOLDER + "/slime_patrol.story.tscn", "Node2D story written")
	var root: Node = _instantiate(plain)
	t.check(root is Node2D, "Node2D root")
	t.check_eq(String(root.name), "SlimePatrol", "root named after the title")
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(root)
	t.check(definition != null and definition.get_parent() == root, "the runner finds its StoryDefinition")
	t.check_eq(definition.title, "", "a title the file name gives is not stored")
	t.check_eq(definition.get_title(), "Slime Patrol", "title from the file name")
	t.check_eq(definition.description, "Walks back and forth.", "description stored")
	t.check_eq(definition.get_preview_camera(), StoryDefinition.PreviewCamera.SCENE, "2D keeps the scene camera")
	root.free()

	var ui: String = Scaffold.create(FOLDER, "HUD: low health", "Control")
	root = _instantiate(ui)
	t.check(root is Control and (root as Control).anchor_right == 1.0, "Control root fills the preview")
	t.check_eq(StoryDefinition.find_in(root).title, "HUD: low health", "a title unlike the file name is stored")
	root.free()

	var spatial: String = Scaffold.create(FOLDER, "Crate", "Node3D")
	root = _instantiate(spatial)
	t.check_eq(StoryDefinition.find_in(root).get_preview_camera(), StoryDefinition.PreviewCamera.ORBIT_3D,
		"3D stories use the orbit camera")
	t.check(root.get_node_or_null(^"Light") is DirectionalLight3D, "3D stories get a light")
	root.free()

	t.check_eq(Scaffold.create(FOLDER, "Crate", "Node3D"), "", "creating twice fails")

	var runner: StoryRunner = StoryRunner.new()
	var viewport: SubViewport = SubViewport.new()
	t.root.add_child(viewport)
	t.root.add_child(runner)
	runner.setup(viewport)
	var failures: Array[String] = []
	runner.failed.connect(func(_path: String, reason: String) -> void: failures.append(reason))
	runner.open(plain)
	while runner.is_loading():
		await t.process_frame
	await t.frames(1)
	t.check(runner.get_instance() != null and failures.is_empty(), "the runner opens a new story")
	runner.close()
	runner.queue_free()
	viewport.queue_free()
	await t.frames(1)
	for path: String in [plain, ui, spatial]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER.get_base_dir()))

	t.check(not EditorLink.is_available(), "no editor link without a debugger")
	t.check(not EditorLink.send_saved(PackedStringArray(["res://a.tres"])), "saved message not sent")
	t.check(not EditorLink.send_preset("res://a.story.tscn", {}), "preset message not sent")


func _instantiate(path: String) -> Node:
	var scene: PackedScene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return scene.instantiate() if scene != null else Node.new()
