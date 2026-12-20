extends Control
## The stage: holds the SubViewport stories run in and fits it to the free space inside a dotted surround,
## with a 1 px frame and a label under it. A 2D story's design resolution is kept letterboxed; when
## pixel-perfect, the viewport renders at exactly the design size and is scaled up by a whole number with
## nearest filtering. Also shows the loading, failed and finished overlays, a status badge and toasts.

## The preview's scale changed: `scale` design pixels to screen pixels, `integer` when it is a whole number
## from pixel-perfect fitting; zero when the story has no design size.
signal scale_changed(scale: float, integer: bool)
## "Try again" on the failure card.
signal retry_pressed
## "Replay" on the finished card.
signal replay_pressed

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const StoryThumbnails = preload("res://addons/storybook/core/story_thumbnails.gd")

## Resolution menu entries after "Story default" and "Project": label and design size.
const RESOLUTION_PRESETS: Array[Dictionary] = [
	{"label": "1280 × 720", "size": Vector2i(1280, 720)},
	{"label": "1920 × 1080", "size": Vector2i(1920, 1080)},
	{"label": "2560 × 1440", "size": Vector2i(2560, 1440)},
	{"label": "1280 × 800 (Steam Deck)", "size": Vector2i(1280, 800)},
]
## Menu items before the presets: "Story default" and "Project".
const FIXED_ITEMS: int = 2
## Space between the stage edge and the story, and the room under it for the frame label.
const PADDING: float = 32.0
const LABEL_ROOM: float = 28.0
const DOT_SPACING: int = 16
const TOAST_SECONDS: float = 4.0

## Design resolution chosen in the view bar; zero uses each story's own.
var resolution_override: Vector2i = Vector2i.ZERO
## Pixel-perfect for stories whose definition says INHERIT (the view bar toggle).
var pixel_perfect_default: bool = false

var _story: Node
var _definition: StoryDefinition
var _frame_label: String = ""
var _dots: ImageTexture
var _failed_path: String = ""

var _loading: CenterContainer
var _loading_path: Label
var _failure: CenterContainer
var _failure_title: Label
var _failure_path: Label
var _failure_text: Label
var _finished: Control
var _finished_label: Label
var _badge: PanelContainer
var _toast: PanelContainer
var _toast_label: Label
var _toast_timer: SceneTreeTimer

@onready var _container: SubViewportContainer = %ViewportContainer
@onready var _viewport: SubViewport = %StoryViewport
@onready var _orbit_camera: StoryOrbitCamera = %OrbitCamera
@onready var _pan_camera: StoryPanCamera2D = %PanCamera


func _ready() -> void:
	clip_contents = true
	resized.connect(fit)
	# Arrow keys a story does not use would move focus to the story list, where the next press switches
	# stories; the preview keeps focus for them (Tab still leaves it).
	var itself: NodePath = NodePath(".")
	_container.focus_neighbor_left = itself
	_container.focus_neighbor_top = itself
	_container.focus_neighbor_right = itself
	_container.focus_neighbor_bottom = itself
	var dot: Image = Image.create_empty(DOT_SPACING, DOT_SPACING, false, Image.FORMAT_RGBA8)
	dot.set_pixel(0, 0, Color(1, 1, 1, 0.09))
	_dots = ImageTexture.create_from_image(dot)
	_build_overlays()


func get_story_viewport() -> SubViewport:
	return _viewport


func get_orbit_camera() -> StoryOrbitCamera:
	return _orbit_camera


func get_pan_camera() -> StoryPanCamera2D:
	return _pan_camera


## The project's window size (display/window/size/viewport_width and _height).
static func get_project_resolution() -> Vector2i:
	return Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
			int(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))


## Whether the project itself looks pixel-perfect: integer stretch or nearest canvas texture filtering.
static func project_prefers_pixel_perfect() -> bool:
	return str(ProjectSettings.get_setting("display/window/stretch/scale_mode", "fractional")) == "integer" \
			or int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", 1)) == 0


## Labels of the resolution menu: "Story default", "Project · W × H", then the presets.
static func get_resolution_labels() -> PackedStringArray:
	var project: Vector2i = get_project_resolution()
	var labels: PackedStringArray = ["Story default", "Project · %d × %d" % [project.x, project.y]]
	for preset: Dictionary in RESOLUTION_PRESETS:
		labels.append(preset["label"])
	return labels


## The menu item of a design size: 0 for zero or an unknown size.
static func get_resolution_item(design_size: Vector2i) -> int:
	if design_size == Vector2i.ZERO:
		return 0
	if design_size == get_project_resolution():
		return 1
	for index: int in RESOLUTION_PRESETS.size():
		if RESOLUTION_PRESETS[index]["size"] == design_size:
			return index + FIXED_ITEMS
	return 0


## The design size of menu item `item`, or zero for "Story default" and unknown items.
static func get_resolution_size(item: int) -> Vector2i:
	if item == 1:
		return get_project_resolution()
	var preset: int = item - FIXED_ITEMS
	return RESOLUTION_PRESETS[preset]["size"] if preset >= 0 and preset < RESOLUTION_PRESETS.size() else Vector2i.ZERO


## Where a view of `design` size goes in `area`, centred: size, position, scale (screen pixels per design
## pixel), shrink (the SubViewportContainer's stretch_shrink) and integer (whole-number scale). With
## `integer`, the scale is the largest whole number that fits; below 1× it falls back to a smooth fit.
static func fit_view(area: Vector2, design: Vector2i, integer: bool) -> Dictionary:
	var ratio: float = minf(area.x / design.x, area.y / design.y)
	var whole: int = floori(ratio)
	var fitted: Vector2
	var result: Dictionary = {}
	if integer and whole >= 1:
		fitted = Vector2(design * whole)
		result = {"scale": float(whole), "shrink": whole, "integer": true}
	else:
		fitted = (Vector2(design) * ratio).floor().max(Vector2.ONE)
		result = {"scale": ratio, "shrink": 1, "integer": false}
	result["size"] = fitted
	result["position"] = ((area - fitted) * 0.5).floor()
	return result


## Fits the view to a new story instance (before or after it enters the viewport).
func set_story(story: Node, definition: StoryDefinition) -> void:
	_story = story
	_definition = definition
	_container.visible = true
	apply_view_mode()


func clear_story() -> void:
	_story = null
	_definition = null
	hide_overlays()
	apply_view_mode()


func show_preview(show_view: bool) -> void:
	_container.visible = show_view
	queue_redraw()


## Whether the current story has a design resolution the menu can change (2D and UI stories).
func supports_design_size() -> bool:
	return _story is CanvasItem or (_definition != null and _definition.reference_resolution != Vector2i.ZERO)


## Whether the current story is shown pixel-perfect.
func is_pixel_perfect() -> bool:
	if _definition == null:
		return false
	match _definition.pixel_perfect:
		StoryDefinition.PixelPerfect.ON:
			return true
		StoryDefinition.PixelPerfect.OFF:
			return false
	return pixel_perfect_default


## Whether the story's definition fixes pixel-perfect (the view bar toggle then does nothing).
func is_pixel_perfect_fixed() -> bool:
	return _definition != null and _definition.pixel_perfect != StoryDefinition.PixelPerfect.INHERIT


## Applies the current design resolution and scaling mode.
func apply_view_mode() -> void:
	_pan_camera.integer_zoom = is_pixel_perfect()
	fit()


## The overridden or authored design resolution; zero uses the native preview size.
func get_design_size() -> Vector2i:
	if not supports_design_size():
		return Vector2i.ZERO
	if resolution_override != Vector2i.ZERO:
		return resolution_override
	return get_story_design_size()


## The story's own design resolution, ignoring the view bar's override; zero when it has none.
func get_story_design_size() -> Vector2i:
	if not supports_design_size():
		return Vector2i.ZERO
	if _definition != null and _definition.reference_resolution != Vector2i.ZERO:
		return _definition.reference_resolution.max(Vector2i.ONE)
	if is_pixel_perfect():
		return get_project_resolution()
	return Vector2i.ZERO


## The rect inside the padding that the story may use.
func get_stage_rect() -> Rect2:
	var area: Rect2 = Rect2(Vector2.ZERO, size).grow_individual(-PADDING, -PADDING, -PADDING, -PADDING - LABEL_ROOM)
	area.size = area.size.max(Vector2(16, 16))
	return area


## Fits the viewport to the available space, preserving the design aspect when set.
func fit() -> void:
	if _container == null:
		return
	var stage: Rect2 = get_stage_rect()
	var design_size: Vector2i = get_design_size()
	if design_size == Vector2i.ZERO:
		_container.stretch_shrink = 1
		_container.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		_viewport.size_2d_override = Vector2i.ZERO
		_viewport.size_2d_override_stretch = false
		_container.position = stage.position
		_container.size = stage.size
		_frame_label = ""
		scale_changed.emit(0.0, false)
		_place_overlays()
		return
	var view: Dictionary = fit_view(stage.size, design_size, is_pixel_perfect())
	var integer: bool = view["integer"]
	# Pixel-perfect: the viewport renders at exactly the design size and the container scales it by a whole
	# number. Otherwise the 2D canvas is stretched to the container at full resolution.
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if integer else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_viewport.size_2d_override = Vector2i.ZERO if integer else design_size
	_viewport.size_2d_override_stretch = not integer
	_container.stretch_shrink = view["shrink"]
	_container.size = view["size"]
	_container.position = stage.position + view["position"]
	var view_scale: float = view["scale"]
	if integer:
		_frame_label = "%d × %d  ·  %d× whole pixels" % [design_size.x, design_size.y, roundi(view_scale)]
	elif view_scale < 1.0:
		_frame_label = "%d × %d  ·  %s× downscaled" % [design_size.x, design_size.y, String.num(view_scale, 2)]
	else:
		_frame_label = "%d × %d  ·  %s×" % [design_size.x, design_size.y, String.num(view_scale, 2)]
	scale_changed.emit(view_scale, integer)
	_place_overlays()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.VOID)
	draw_texture_rect(_dots, Rect2(Vector2(8, 8), size), true)
	if _container == null or not _container.visible or _story == null:
		return
	var frame: Rect2 = Rect2(_container.position, _container.size).grow(1)
	draw_rect(frame, Style.LINE_HI, false, 1.0)
	if not _frame_label.is_empty():
		var mono: Font = Style.mono_font()
		var width: float = mono.get_string_size(_frame_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(mono, Vector2(roundf(frame.get_center().x - width * 0.5), frame.end.y + 20), _frame_label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Style.TEXT3)


## Gives keyboard focus to the preview, so keys reach the story instead of the browser's own controls
## (arrow keys in the story list would switch stories).
func focus_preview() -> void:
	if _container.is_visible_in_tree():
		_container.grab_focus()


func has_preview_focus() -> bool:
	return _container.has_focus()


## Caches a thumbnail of the current story once it has rendered (skipped headless, or when the story
## changed meanwhile).
func cache_thumbnail(path: String) -> void:
	if DisplayServer.get_name() == "headless" or not path.ends_with(StoryCatalog.STORY_SUFFIX):
		return
	var story: Node = _story
	# Let the preview finish layout and render before reading its texture.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if _story != story or not is_instance_valid(story):
		return
	var image: Image = StoryThumbnails.capture(_viewport, is_pixel_perfect())
	if image != null:
		var error: Error = StoryThumbnails.save_cached(path, image)
		if error != OK:
			push_warning("Could not cache thumbnail for %s: %s" % [path, error_string(error)])


# ------------------------------------------------------------------------------------------------------------
# Overlays


## A spinner and the path while the story loads in the background.
func show_loading(path: String) -> void:
	hide_overlays()
	_loading_path.text = path
	_loading.visible = true
	# An empty viewport shows its grey clear colour; the dotted stage reads better while nothing runs.
	_container.visible = false
	queue_redraw()


## The failure card: what went wrong in plain words, the path, and how to fix it.
func show_failure(path: String, reason: String) -> void:
	hide_overlays()
	_failed_path = path
	var lowered: String = reason.to_lower()
	if lowered.contains("missing story metadata"):
		_failure_title.text = "This scene isn't a story yet"
		_failure_text.text = "It has no StoryDefinition node. Add one directly under the scene's root, then open the story again."
	elif lowered.contains("no assigned scenarios"):
		_failure_title.text = "This collection has no scenarios"
		_failure_text.text = "Its StoryDefinition lists scenarios, but none is assigned. Add scenario scenes to it."
	elif lowered.begins_with("cannot load"):
		_failure_title.text = "Couldn't load this scene"
		_failure_text.text = "The file is missing or isn't a scene. Check the path, or rescan with Refresh on Home."
	else:
		_failure_title.text = "Couldn't open this story"
		_failure_text.text = reason
	_failure_path.text = path
	_failure.visible = true
	_container.visible = false
	queue_redraw()


## Dims the stage and offers Replay when the story reached its duration with auto-replay off.
func show_finished(duration: float) -> void:
	_finished_label.text = "Finished at %.1f s" % duration
	_finished.visible = true
	_place_overlays()


func is_finished_shown() -> bool:
	return _finished.visible


func hide_overlays() -> void:
	_loading.visible = false
	_failure.visible = false
	_finished.visible = false
	queue_redraw()


## A badge at the top-left of the stage ("Paused · ¼ speed"); "" hides it.
func set_badge(text: String) -> void:
	_badge.visible = not text.is_empty()
	if _badge.visible:
		Style.set_chip(_badge, text.to_upper(), Style.WARN, Style.WARN_BG)


## A short message at the bottom-left of the stage for a few seconds.
func toast(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.reset_size()
	_place_overlays()
	var timer: SceneTreeTimer = get_tree().create_timer(TOAST_SECONDS, true, false, true)
	_toast_timer = timer
	timer.timeout.connect(func() -> void:
		if _toast_timer == timer:
			_toast.visible = false)


func get_toast_text() -> String:
	return _toast_label.text if _toast.visible else ""


func _build_overlays() -> void:
	_loading = _centered()
	var loading_card: VBoxContainer = VBoxContainer.new()
	loading_card.alignment = BoxContainer.ALIGNMENT_CENTER
	loading_card.add_theme_constant_override(&"separation", 10)
	_loading.add_child(loading_card)
	var spinner: Spinner = Spinner.new()
	spinner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	loading_card.add_child(spinner)
	var loading_label: Label = Style.label("Loading story…", &"Strong")
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_card.add_child(loading_label)
	_loading_path = Style.label("", &"Mono", 11)
	_loading_path.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_path.add_theme_color_override(&"font_color", Style.TEXT3)
	loading_card.add_child(_loading_path)

	_failure = _centered()
	var card: PanelContainer = PanelContainer.new()
	var card_box: StyleBoxFlat = Style.padded(Style.flat(Color("#1C2027"), 10), 24, 20) as StyleBoxFlat
	card_box.border_color = Style.BAD
	card_box.border_width_top = 3
	card_box.shadow_color = Color(0, 0, 0, 0.5)
	card_box.shadow_size = 14
	card_box.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override(&"panel", card_box)
	card.custom_minimum_size.x = 480
	_failure.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	card.add_child(column)
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override(&"separation", 10)
	column.add_child(title_row)
	title_row.add_child(Style.icon_rect("warn", Style.BAD, 18))
	_failure_title = Style.label("", &"Title")
	title_row.add_child(_failure_title)
	_failure_path = Style.label("", &"Mono", 11)
	_failure_path.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_failure_path)
	_failure_text = Style.label("", &"Muted")
	_failure_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_failure_text.custom_minimum_size.x = 420
	column.add_child(_failure_text)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(_margin_top(buttons, 8))
	var retry: Button = Style.text_button("Try again", &"PrimaryButton", "replay")
	retry.pressed.connect(retry_pressed.emit)
	buttons.add_child(retry)
	var copy: Button = Style.text_button("Copy path", &"OutlineButton", "copy")
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_failed_path)
		toast("Path copied"))
	buttons.add_child(copy)

	_finished = Control.new()
	_finished.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finished.visible = false
	add_child(_finished)
	var dim: ColorRect = ColorRect.new()
	dim.name = &"Dim"
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finished.add_child(dim)
	var finished_center: CenterContainer = CenterContainer.new()
	finished_center.name = &"Center"
	finished_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finished.add_child(finished_center)
	var finished_card: PanelContainer = PanelContainer.new()
	finished_card.theme_type_variation = &"OverlayCard"
	finished_center.add_child(finished_card)
	var finished_column: VBoxContainer = VBoxContainer.new()
	finished_column.add_theme_constant_override(&"separation", 6)
	finished_card.add_child(finished_column)
	_finished_label = Style.label("", &"Title")
	_finished_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finished_column.add_child(_finished_label)
	var off: Label = Style.label("Auto-replay is off.", &"Faint")
	off.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finished_column.add_child(off)
	var replay: Button = Style.text_button("Replay", &"PrimaryButton", "replay")
	replay.custom_minimum_size.x = 128
	replay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	replay.pressed.connect(replay_pressed.emit)
	finished_column.add_child(_margin_top(replay, 6))

	_badge = Style.chip("", Style.WARN, Style.WARN_BG, 11)
	_badge.position = Vector2(16, 14)
	_badge.visible = false
	add_child(_badge)
	_toast = PanelContainer.new()
	_toast.theme_type_variation = &"ToastPanel"
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var toast_row: HBoxContainer = HBoxContainer.new()
	toast_row.add_theme_constant_override(&"separation", 10)
	_toast.add_child(toast_row)
	toast_row.add_child(Style.icon_rect("check", Style.OK))
	_toast_label = Style.label("", &"", 13)
	toast_row.add_child(_toast_label)
	add_child(_toast)


func _place_overlays() -> void:
	if _finished == null:
		return
	var frame: Rect2 = Rect2(_container.position, _container.size)
	for child: Control in [_finished.get_node(^"Dim") as Control, _finished.get_node(^"Center") as Control]:
		child.position = frame.position
		child.size = frame.size
	_toast.reset_size()
	_toast.position = Vector2(16, size.y - _toast.size.y - 16)


func _centered() -> CenterContainer:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.visible = false
	add_child(center)
	return center


func _margin_top(child: Control, top: int) -> MarginContainer:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override(&"margin_top", top)
	margin.add_child(child)
	return margin


## A turning arc while something loads.
class Spinner extends Control:
	var _angle: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(28, 28)
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_angle = wrapf(_angle + delta / maxf(Engine.time_scale, 0.01) * TAU * 1.2, 0.0, TAU)
			queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		draw_arc(center, 12.0, 0.0, TAU, 32, Style.CTL_HI, 3.0, true)
		draw_arc(center, 12.0, _angle, _angle + PI * 0.6, 16, Style.ACCENT, 3.0, true)
