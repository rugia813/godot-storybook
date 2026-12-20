extends Control
## The preview area: holds the SubViewport stories run in, fits it to the free space (keeping a 2D
## story's design resolution letterboxed) and shows loading and error messages over it.

const StoryThumbnails = preload("res://addons/storybook/core/story_thumbnails.gd")

## Resolution menu entries after "Story default": label and design size for 2D stories.
const RESOLUTION_PRESETS: Array[Dictionary] = [
	{"label": "1280×720", "size": Vector2i(1280, 720)},
	{"label": "1920×1080", "size": Vector2i(1920, 1080)},
	{"label": "2560×1440", "size": Vector2i(2560, 1440)},
	{"label": "1280×800 (Steam Deck)", "size": Vector2i(1280, 800)},
]

## Design resolution chosen in the toolbar; zero uses each story's reference_resolution.
var resolution_override: Vector2i = Vector2i.ZERO

var _story: Node
var _definition: StoryDefinition

@onready var _container: SubViewportContainer = %ViewportContainer
@onready var _viewport: SubViewport = %StoryViewport
@onready var _orbit_camera: StoryOrbitCamera = %OrbitCamera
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


## Labels of the resolution menu: "Story default", then the presets.
static func get_resolution_labels() -> PackedStringArray:
	var labels: PackedStringArray = ["Story default"]
	for preset: Dictionary in RESOLUTION_PRESETS:
		labels.append(preset["label"])
	return labels


## The menu item of a design size: 0 for zero or an unknown size.
static func get_resolution_item(design_size: Vector2i) -> int:
	for index: int in RESOLUTION_PRESETS.size():
		if RESOLUTION_PRESETS[index]["size"] == design_size:
			return index + 1
	return 0


## The design size of menu item `item`, or zero for "Story default".
static func get_resolution_size(item: int) -> Vector2i:
	return RESOLUTION_PRESETS[item - 1]["size"] if item >= 1 and item <= RESOLUTION_PRESETS.size() else Vector2i.ZERO


## Fits the view to a new story instance (before or after it enters the viewport).
func set_story(story: Node, definition: StoryDefinition) -> void:
	_story = story
	_definition = definition
	apply_view_mode()


func clear_story() -> void:
	_story = null
	_definition = null
	_viewport.size_2d_override_stretch = false


func show_preview(show_view: bool) -> void:
	_container.visible = show_view


## Whether the current story has a design resolution the menu can change (2D and UI stories).
func supports_design_size() -> bool:
	return _story is CanvasItem or (_definition != null and _definition.reference_resolution != Vector2i.ZERO)


## Applies the current story's optional letterboxed design resolution.
func apply_view_mode() -> void:
	var design_size: Vector2i = get_design_size()
	_viewport.size_2d_override = design_size
	_viewport.size_2d_override_stretch = design_size != Vector2i.ZERO
	fit()


## The overridden or authored design resolution. Zero uses the native preview size.
func get_design_size() -> Vector2i:
	if not supports_design_size():
		return Vector2i.ZERO
	if resolution_override != Vector2i.ZERO:
		return resolution_override
	if _definition != null and _definition.reference_resolution != Vector2i.ZERO:
		return _definition.reference_resolution.max(Vector2i.ONE)
	return Vector2i.ZERO


## Fits the viewport to the available space, preserving the design aspect when set.
func fit() -> void:
	var area: Vector2 = size
	var design_size: Vector2i = get_design_size()
	if design_size == Vector2i.ZERO:
		_container.position = Vector2.ZERO
		_container.size = area
		return
	var fitted: Vector2 = (Vector2(design_size) * minf(area.x / design_size.x, area.y / design_size.y)).floor().max(Vector2.ONE)
	_container.size = fitted
	_container.position = ((area - fitted) * 0.5).floor()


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
	var image: Image = StoryThumbnails.capture(_viewport)
	if image != null:
		var error: Error = StoryThumbnails.save_cached(path, image)
		if error != OK:
			push_warning("Could not cache thumbnail for %s: %s" % [path, error_string(error)])


## Gives keyboard focus to the preview, so keys reach the story instead of the browser's own controls
## (arrow keys in the story list would switch stories).
func focus_preview() -> void:
	if _container.is_visible_in_tree():
		_container.grab_focus()


func set_status(text: String) -> void:
	_status_label.text = text
	_status_label.visible = not text.is_empty()
