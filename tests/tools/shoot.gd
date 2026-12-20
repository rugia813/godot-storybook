extends SceneTree
## Opens the story browser on one story and saves a screenshot of the whole window. Needs a graphical
## renderer. Usage: godot --path . -s res://tests/tools/shoot.gd -- --story <res path> --shot <absolute png path>
## [--wait <seconds>] [--size <width>x<height>] [--search <text>] [--param <index>=<number>] [--report <text>]
## [--finish] [--inspector]. --param edits a param (a .tres param shows the save bar), --report opens the report
## drawer with <text> written, --finish ends the story (auto-replay is off in shots), --inspector opens the
## inspector sheet in narrow windows.

const HOST_SCENE: String = "res://addons/storybook/ui/story_host.tscn"


func _initialize() -> void:
	_shoot.call_deferred()


func _shoot() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var story: String = _arg(args, "--story")
	var shot: String = _arg(args, "--shot")
	var wait: float = float(_arg(args, "--wait", "1.0"))
	var window: PackedStringArray = _arg(args, "--size", "1600x900").split("x")
	root.size = Vector2i(int(window[0]), int(window[1]))
	DisplayServer.window_set_size(root.size)
	change_scene_to_file(HOST_SCENE)
	await scene_changed
	var host: StoryHost = current_scene as StoryHost
	host.set_auto_replay(false)
	(host.get_node("%InspectorButton") as Button).button_pressed = true
	if not story.is_empty():
		host.load_story(story)
		while host.is_loading_story():
			await process_frame
	var query: String = _arg(args, "--search")
	if not query.is_empty():
		var search: LineEdit = host.get_node("%Search")
		search.text = query
		search.text_changed.emit(query)
		search.grab_focus()
	var param: String = _arg(args, "--param")
	if not param.is_empty():
		host.set_param_value(param.get_slice("=", 0).to_int(), param.get_slice("=", 1).to_float())
		# Widgets show what the user typed; an edit made from code needs them rebuilt.
		host.call(&"_rebuild_inspector")
	if args.has("--inspector"):
		(host.get_node("%InspectorButton") as Button).button_pressed = true
	await create_timer(wait, true, false, true).timeout
	if args.has("--finish"):
		(host.get_node("StoryRunner") as StoryRunner).finished.emit()
		host.set_speed(0.25)
	var report: String = _arg(args, "--report")
	if not report.is_empty():
		host.open_report()
		(host.get_node("%Feedback") as TextEdit).text = report
	await process_frame
	await RenderingServer.frame_post_draw
	var error: Error = root.get_texture().get_image().save_png(shot)
	print("shot %s -> %s (%s)" % [story, shot, error_string(error)])
	quit(0 if error == OK else 1)


func _arg(args: PackedStringArray, name: String, fallback: String = "") -> String:
	var at: int = args.find(name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback
