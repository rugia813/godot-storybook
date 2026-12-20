extends Control
## The preview area: holds the SubViewport stories run in and fits it to the free space. A 2D story's
## design resolution is kept letterboxed; when pixel-perfect, the viewport renders at exactly the design
## size and is scaled up by a whole number with nearest filtering. Also shows loading and error messages.

## The preview's scale changed: `scale` design pixels to screen pixels, `integer` when it is a whole number
## from pixel-perfect fitting; zero when the story has no design size.
signal scale_changed(scale: float, integer: bool)

const StoryThumbnails = preload("res://addons/storybook/core/story_thumbnails.gd")

## Resolution menu entries after "Story default" and "Project": label and design size.
const RESOLUTION_PRESETS: Array[Dictionary] = [
	{"label": "1280×720", "size": Vector2i(1280, 720)},
	{"label": "1920×1080", "size": Vector2i(1920, 1080)},
	{"label": "2560×1440", "size": Vector2i(2560, 1440)},
	{"label": "1280×800 (Steam Deck)", "size": Vector2i(1280, 800)},
]
## Menu items before the presets: "Story default" and "Project".
const FIXED_ITEMS: int = 2

## Design resolution chosen in the toolbar; zero uses each story's own.
var resolution_override: Vector2i = Vector2i.ZERO
## Pixel-perfect for stories whose definition says INHERIT (the toolbar toggle).
var pixel_perfect_default: bool = false

var _story: Node
var _definition: StoryDefinition

@onready var _container: SubViewportContainer = %ViewportContainer
@onready var _viewport: SubViewport = %StoryViewport
@onready var _orbit_camera: StoryOrbitCamera = %OrbitCamera
@onready var _pan_camera: StoryPanCamera2D = %PanCamera
@onready var _status_label: Label = %StatusLabel


func _ready() -> void:
	resized.connect(fit)
	# Arrow keys a story does not use would move focus to the story list, where the next press switches
	# stories; the preview keeps focus for them (Tab still leaves it).
	var itself: NodePath = NodePath(".")
	_container.focus_neighbor_left = itself
	_container.focus_neighbor_top = itself
	_container.focus_neighbor_right = itself
	_container.focus_neighbor_bottom = itself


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


## Labels of the resolution menu: "Story default", "Project (W×H)", then the presets.
static func get_resolution_labels() -> PackedStringArray:
	var project: Vector2i = get_project_resolution()
	var labels: PackedStringArray = ["Story default", "Project (%d×%d)" % [project.x, project.y]]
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
	apply_view_mode()


func clear_story() -> void:
	_story = null
	_definition = null
	apply_view_mode()


func show_preview(show_view: bool) -> void:
	_container.visible = show_view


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


## Whether the story's definition fixes pixel-perfect (the toolbar toggle then does nothing).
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
	if _definition != null and _definition.reference_resolution != Vector2i.ZERO:
		return _definition.reference_resolution.max(Vector2i.ONE)
	if is_pixel_perfect():
		return get_project_resolution()
	return Vector2i.ZERO


## Fits the viewport to the available space, preserving the design aspect when set.
func fit() -> void:
	var area: Vector2 = size
	var design_size: Vector2i = get_design_size()
	if design_size == Vector2i.ZERO:
		_container.stretch_shrink = 1
		_container.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		_viewport.size_2d_override = Vector2i.ZERO
		_viewport.size_2d_override_stretch = false
		_container.position = Vector2.ZERO
		_container.size = area
		scale_changed.emit(0.0, false)
		return
	var view: Dictionary = fit_view(area, design_size, is_pixel_perfect())
	var integer: bool = view["integer"]
	# Pixel-perfect: the viewport renders at exactly the design size and the container scales it by a whole
	# number. Otherwise the 2D canvas is stretched to the container at full resolution.
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if integer else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_viewport.size_2d_override = Vector2i.ZERO if integer else design_size
	_viewport.size_2d_override_stretch = not integer
	_container.stretch_shrink = view["shrink"]
	_container.size = view["size"]
	_container.position = view["position"]
	scale_changed.emit(view["scale"], integer)


## Gives keyboard focus to the preview, so keys reach the story instead of the browser's own controls
## (arrow keys in the story list would switch stories).
func focus_preview() -> void:
	if _container.is_visible_in_tree():
		_container.grab_focus()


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


func set_status(text: String) -> void:
	_status_label.text = text
	_status_label.visible = not text.is_empty()
