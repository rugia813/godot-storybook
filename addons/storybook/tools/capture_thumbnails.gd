extends SceneTree
## Refreshes cached thumbnails in bulk. Runs each story in a StoryRunner of its own, without the browser
## UI, at the story's reference resolution (or DEFAULT_SIZE). Needs a graphical renderer. Pass story paths
## after "--" to refresh only those.

const DEFAULT_SIZE: Vector2i = Vector2i(1280, 720)
const StoryThumbnails = preload("res://addons/storybook/core/story_thumbnails.gd")
## Seconds a story runs before its picture is taken, for layout, animations and viewport textures.
const SETTLE_SECONDS: float = 3.0


func _initialize() -> void:
	_capture_catalog.call_deferred()


func _capture_catalog() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Storybook thumbnails require a graphical renderer.")
		quit(1)
		return
	var viewport: SubViewport = SubViewport.new()
	viewport.size = DEFAULT_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var runner: StoryRunner = StoryRunner.new()
	runner.auto_replay = false
	root.add_child(runner)
	runner.setup(viewport)
	runner.story_instantiated.connect(func(_story: Node, definition: StoryDefinition, _first_run: bool) -> void:
		viewport.size = definition.reference_resolution if definition.reference_resolution != Vector2i.ZERO else DEFAULT_SIZE)
	var selected_paths: PackedStringArray = OS.get_cmdline_user_args()
	var captured: int = 0
	var failed: int = 0
	for entry: Dictionary in StoryCatalog.scan():
		var path: String = entry["path"]
		if not selected_paths.is_empty() and not selected_paths.has(path):
			continue
		runner.open(path)
		while runner.is_loading():
			await process_frame
		if runner.get_instance() == null:
			push_error("Could not open story for thumbnail: " + path)
			failed += 1
			continue
		await create_timer(SETTLE_SECONDS, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = StoryThumbnails.capture(viewport)
		var error: Error = StoryThumbnails.save_cached(path, image) if image != null else ERR_CANT_ACQUIRE_RESOURCE
		if error != OK:
			push_error("Could not cache thumbnail for %s: %s" % [path, error_string(error)])
			failed += 1
		else:
			captured += 1
			print("Captured ", path)
	runner.close()
	print("Storybook thumbnails: %d captured, %d failed" % [captured, failed])
	quit(0 if failed == 0 and captured > 0 else 1)
