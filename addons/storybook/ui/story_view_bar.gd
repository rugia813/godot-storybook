extends PanelContainer
## The bar between the top bar and the stage. Left: scenario tabs for a collection, or the camera hint (or a
## note). Right, for 2D and UI stories: the design resolution, the scale chip and the pixel-perfect toggle.
## It only shows state and reports presses; the host acts.

## A scenario tab was picked; index in the collection's order.
signal scenario_chosen(index: int)
## Item of the resolution menu: 0 is the story's own, then the view frame's presets.
signal resolution_chosen(item: int)
signal pixel_perfect_toggled(enabled: bool)

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const CAMERA_HINTS: Dictionary = {
	StoryDefinition.PreviewCamera.SCENE: ["scene", "Scene camera · the story's own view"],
	StoryDefinition.PreviewCamera.PAN_2D: ["move", "Pan camera · right-drag pans, wheel zooms, F refocuses"],
	StoryDefinition.PreviewCamera.ORBIT_3D: ["orbit", "Orbit camera · right-drag orbits, middle-drag pans, wheel zooms, F refocuses"],
}

var _tabs: HBoxContainer
var _tab_keys: Label
var _tab_group: ButtonGroup = ButtonGroup.new()
var _hint: HBoxContainer
var _hint_icon: TextureRect
var _hint_label: Label
var _view_controls: HBoxContainer
var _resolution_option: OptionButton
var _scale_chip: PanelContainer
var _pixel_button: Button
var _note: String = ""
var _scenario_count: int = 0
## Children of the tab row before the first tab: the "Scenario" caption and a gap.
const TAB_OFFSET: int = 2


func _ready() -> void:
	theme_type_variation = &"BarPanel"
	custom_minimum_size.y = Style.VIEW_BAR_HEIGHT
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override(&"separation", 4)
	_tabs.visible = false
	row.add_child(_tabs)
	_tab_keys = Style.label("", &"Faint", 11)
	_tab_keys.add_theme_stylebox_override(&"normal", Style.padded(Style.flat(Color.TRANSPARENT, 4, Style.LINE_HI, 1), 5, 1))
	_tab_keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tab_keys.tooltip_text = "Number keys pick a scenario"
	_tab_keys.mouse_filter = Control.MOUSE_FILTER_PASS
	_tab_keys.visible = false
	row.add_child(_tab_keys)
	_hint = HBoxContainer.new()
	_hint.add_theme_constant_override(&"separation", 8)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.clip_contents = true
	row.add_child(_hint)
	_hint_icon = Style.icon_rect("scene", Style.TEXT3)
	_hint.add_child(_hint_icon)
	_hint_label = Style.label("", &"Faint")
	_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.add_child(_hint_label)
	_view_controls = HBoxContainer.new()
	_view_controls.add_theme_constant_override(&"separation", 8)
	_view_controls.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(_view_controls)
	var resolution: PanelContainer = PanelContainer.new()
	resolution.add_theme_stylebox_override(&"panel", Style.padded(Style.flat(Style.CTL, 6), 10, 0))
	resolution.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_view_controls.add_child(resolution)
	var resolution_row: HBoxContainer = HBoxContainer.new()
	resolution_row.add_theme_constant_override(&"separation", 4)
	resolution.add_child(resolution_row)
	resolution_row.add_child(Style.label("Resolution", &"Faint"))
	_resolution_option = OptionButton.new()
	_resolution_option.flat = true
	_resolution_option.fit_to_longest_item = false
	_resolution_option.tooltip_text = "Design resolution of 2D and UI stories"
	_resolution_option.add_theme_stylebox_override(&"normal", Style.empty_box(4, 4))
	_resolution_option.add_theme_stylebox_override(&"hover", Style.empty_box(4, 4))
	_resolution_option.add_theme_stylebox_override(&"pressed", Style.empty_box(4, 4))
	_resolution_option.item_selected.connect(resolution_chosen.emit)
	resolution_row.add_child(_resolution_option)
	Style.own(_resolution_option, "ResolutionOption", self)
	_scale_chip = Style.chip("", Style.TEXT2, Style.CTL, 12)
	_scale_chip.tooltip_text = "Preview scale: screen pixels per design pixel"
	_scale_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_view_controls.add_child(_scale_chip)
	_pixel_button = Style.text_button("Pixel-perfect", &"ChipToggle", "pixel")
	_pixel_button.toggle_mode = true
	_pixel_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pixel_button.toggled.connect(pixel_perfect_toggled.emit)
	_view_controls.add_child(_pixel_button)
	Style.own(_pixel_button, "PixelButton", self)
	set_view_controls_visible(false)


## Scenario tabs (keys 1–9); an empty list hides them and shows the hint again.
func show_scenarios(names: PackedStringArray) -> void:
	for child: Node in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	if not names.is_empty():
		var caption: Label = Style.label("Scenario", &"Faint")
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_tabs.add_child(caption)
		var gap: Control = Control.new()
		gap.custom_minimum_size.x = 4
		_tabs.add_child(gap)
	for index: int in names.size():
		var tab: Button = Style.text_button(names[index], &"TabButton")
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.button_pressed = index == 0
		tab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tab.tooltip_text = "Scenario %d" % (index + 1) if index < 9 else ""
		tab.pressed.connect(scenario_chosen.emit.bind(index))
		_tabs.add_child(tab)
	_tabs.visible = not names.is_empty()
	_tab_keys.visible = names.size() > 1
	_tab_keys.text = "1–%d" % mini(names.size(), 9)
	_scenario_count = names.size()
	if not names.is_empty():
		# The tabs take the left part; the empty hint keeps the view controls at the right.
		_hint_icon.visible = false
		_hint_label.text = ""


func select_scenario(index: int) -> void:
	var tab_index: int = index + TAB_OFFSET
	if index >= 0 and index < _scenario_count:
		(_tabs.get_child(tab_index) as Button).set_pressed_no_signal(true)


func get_scenario_count() -> int:
	return _scenario_count


## The camera hint for a story's preview camera; a note given with set_note() wins.
func set_camera(mode: int) -> void:
	if _tabs.visible:
		return
	var hint: Array = CAMERA_HINTS.get(mode, CAMERA_HINTS[StoryDefinition.PreviewCamera.SCENE])
	_hint_icon.visible = _note.is_empty()
	_hint_icon.texture = Style.icon(hint[0])
	_hint_label.text = _note if not _note.is_empty() else hint[1]


## A line shown instead of the camera hint (focus mode); "" brings the hint back.
func set_note(text: String) -> void:
	_note = text


func clear() -> void:
	show_scenarios([])
	_hint_icon.visible = false
	_hint_label.text = ""
	set_view_controls_visible(false)


func set_resolution_items(labels: PackedStringArray, selected: int) -> void:
	_resolution_option.clear()
	for text: String in labels:
		_resolution_option.add_item(text)
	_resolution_option.select(selected)


func select_resolution(item: int) -> void:
	_resolution_option.select(item)


## Renames the first menu item for the open story ("Story · 320 × 180", or "Story default").
func set_story_resolution(design: Vector2i) -> void:
	if _resolution_option.item_count > 0:
		_resolution_option.set_item_text(0, "Story · %d × %d" % [design.x, design.y] if design != Vector2i.ZERO
				else "Story default")
		_resolution_option.select(_resolution_option.selected)


## Shows or hides the view controls of 2D and UI stories: resolution, scale and pixel-perfect.
func set_view_controls_visible(show_controls: bool) -> void:
	_view_controls.visible = show_controls


## The pixel-perfect toggle; `fixed` when the story's definition decides it (then it shows a lock).
func set_pixel_perfect(enabled: bool, fixed: bool) -> void:
	_pixel_button.set_pressed_no_signal(enabled)
	_pixel_button.disabled = fixed
	_pixel_button.icon = Style.icon("lock" if fixed else "pixel")
	_pixel_button.tooltip_text = ("Set by this story's definition (pixel_perfect = %s)" % ("ON" if enabled else "OFF")
			if fixed else "Scale the preview by whole numbers only, with sharp pixels")


## The scale chip: green for a whole number, grey for a fraction, amber below 1×; zero hides it.
func set_view_scale(view_scale: float, integer: bool) -> void:
	_scale_chip.visible = view_scale > 0.0
	if view_scale <= 0.0:
		return
	if integer:
		Style.set_chip(_scale_chip, "%d×" % roundi(view_scale), Style.OK_TEXT, Style.OK_BG)
	elif view_scale < 1.0:
		Style.set_chip(_scale_chip, "%s× downscaled" % _short(view_scale), Style.WARN, Style.WARN_BG)
	else:
		Style.set_chip(_scale_chip, "%s×" % _short(view_scale), Style.TEXT2, Style.CTL)


static func _short(value: float) -> String:
	return String.num(value, 2)
