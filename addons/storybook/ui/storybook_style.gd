extends RefCounted
## The browser's look in one place: colour and size tokens (the same as docs/ui-redesign/mockups.py), the Theme
## built from them, icons, and small helpers the panels use to make controls in that style.

const VOID: Color = Color("#0B0D10")
const BG: Color = Color("#121418")
const PANEL: Color = Color("#16191E")
const BAR: Color = Color("#1A1D23")
const FIELD: Color = Color("#0F1115")
const CTL: Color = Color("#252A32")
const CTL_HI: Color = Color("#2E343E")
const LINE: Color = Color("#262A31")
const LINE_HI: Color = Color("#343A44")
const TEXT: Color = Color("#E4E7EC")
const TEXT2: Color = Color("#A0A7B2")
const TEXT3: Color = Color("#6C737E")
const ACCENT: Color = Color("#4C8DF0")
const ACCENT_BG: Color = Color("#1C3355")
const ACCENT_LINE: Color = Color("#2F5D9E")
const ACCENT_TEXT: Color = Color("#CFE0FF")
const WARN: Color = Color("#E3A948")
const WARN_BG: Color = Color("#3A2E17")
const OK: Color = Color("#4CC38A")
const OK_BG: Color = Color("#163225")
const OK_TEXT: Color = Color("#8FE0B8")
const BAD: Color = Color("#E5675F")
const BAD_BG: Color = Color("#3A1C1B")
const POPUP: Color = Color("#22262D")

const SIDEBAR_WIDTH: float = 248.0
const RAIL_WIDTH: float = 52.0
const TOP_BAR_HEIGHT: float = 48.0
const VIEW_BAR_HEIGHT: float = 40.0
const TRANSPORT_HEIGHT: float = 56.0
const INSPECTOR_WIDTH: float = 336.0
## Below this window width the story list becomes a rail and the inspector a sheet over the stage.
const COMPACT_WIDTH: float = 1200.0

const FONT_NAMES: PackedStringArray = ["Inter", "Segoe UI", "Roboto", "Helvetica", "Arial", "sans-serif"]
const MONO_NAMES: PackedStringArray = ["JetBrains Mono", "Cascadia Mono", "Consolas", "Menlo", "monospace"]
const ICON_DIR: String = "res://addons/storybook/ui/icons/"
## Story type tags: text colour and background.
const TAG_COLORS: Dictionary = {
	"2D": [Color("#8FC2FF"), Color("#1A2C44")],
	"UI": [Color("#B9A6FF"), Color("#29223F")],
	"3D": [Color("#7FDCB5"), Color("#173328")],
}

static var _theme: Theme
static var _fonts: Dictionary = {}


## The shared theme, built on first use.
static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build_theme()
	return _theme


static func icon(icon_name: String) -> Texture2D:
	return load(ICON_DIR + icon_name + ".svg") as Texture2D


## The UI font at `weight` (400 regular, 600 semibold, 700 bold).
static func font(weight: int = 400) -> Font:
	var key: String = "sans%d" % weight
	if not _fonts.has(key):
		var system: SystemFont = SystemFont.new()
		system.font_names = FONT_NAMES
		system.font_weight = weight
		system.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_fonts[key] = system
	return _fonts[key]


static func mono_font() -> Font:
	if not _fonts.has("mono"):
		var system: SystemFont = SystemFont.new()
		system.font_names = MONO_NAMES
		_fonts["mono"] = system
	return _fonts["mono"]


## Small caps-style section heading: upper case, spaced, faint.
static func heading_font() -> Font:
	if not _fonts.has("heading"):
		var variation: FontVariation = FontVariation.new()
		variation.base_font = font(600)
		variation.spacing_glyph = 1
		_fonts["heading"] = variation
	return _fonts["heading"]


## "2D", "UI" or "3D" for a story root, "" when it is none of those.
static func type_of(node: Node) -> String:
	if node is Control:
		return "UI"
	if node is Node3D:
		return "3D"
	if node is CanvasItem:
		return "2D"
	return ""


## "2D", "UI" or "3D" for a class name ("" for unknown or plain Node).
static func type_of_class(class_name_text: String) -> String:
	if class_name_text.is_empty() or not ClassDB.class_exists(class_name_text):
		return ""
	if class_name_text == "Control" or ClassDB.is_parent_class(class_name_text, "Control"):
		return "UI"
	if class_name_text == "Node3D" or ClassDB.is_parent_class(class_name_text, "Node3D"):
		return "3D"
	if class_name_text == "Node2D" or ClassDB.is_parent_class(class_name_text, "CanvasItem"):
		return "2D"
	return ""


## Draws a type tag (22 × 15) with its top-left at `at`.
static func draw_tag(canvas: CanvasItem, at: Vector2, kind: String) -> void:
	if not TAG_COLORS.has(kind):
		return
	var colors: Array = TAG_COLORS[kind]
	var box: StyleBoxFlat = flat(colors[1], 4)
	canvas.draw_style_box(box, Rect2(at, Vector2(22, 15)))
	var bold: Font = font(700)
	var width: float = bold.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	canvas.draw_string(bold, at + Vector2((22.0 - width) * 0.5, 11.0), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, colors[0])


static func flat(color: Color, radius: int = 0, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if border_width > 0:
		box.border_color = border
		box.set_border_width_all(border_width)
	box.anti_aliasing = radius > 0
	return box


static func padded(box: StyleBox, horizontal: float, vertical: float) -> StyleBox:
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box


static func empty_box(horizontal: float = 0.0, vertical: float = 0.0) -> StyleBoxEmpty:
	return padded(StyleBoxEmpty.new(), horizontal, vertical) as StyleBoxEmpty


## A panel with a 1 px line on some of its sides.
static func edged(color: Color, line: Color, left: int, top: int, right: int, bottom: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = flat(color)
	box.border_color = line
	box.border_width_left = left
	box.border_width_top = top
	box.border_width_right = right
	box.border_width_bottom = bottom
	return box


# ------------------------------------------------------------------------------------------------------------
# Control helpers


## Square, icon-only button; `toggle` makes it show its pressed state in accent.
static func icon_button(icon_name: String, tooltip: String, toggle: bool = false, size: float = 32.0) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"IconButton"
	button.icon = icon(icon_name)
	button.tooltip_text = tooltip
	button.accessibility_name = tooltip.get_slice(" (", 0)
	button.toggle_mode = toggle
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(size, size)
	button.focus_mode = Control.FOCUS_ACCESSIBILITY
	return button


static func text_button(text: String, variation: StringName = &"", icon_name: String = "") -> Button:
	var button: Button = Button.new()
	button.text = text
	button.theme_type_variation = variation
	if not icon_name.is_empty():
		button.icon = icon(icon_name)
	return button


static func label(text: String, variation: StringName = &"", size: int = 0) -> Label:
	var result: Label = Label.new()
	result.text = text
	result.theme_type_variation = variation
	if size > 0:
		result.add_theme_font_size_override(&"font_size", size)
	return result


static func heading(text: String) -> Label:
	return label(text.to_upper(), &"Heading")


static func icon_rect(icon_name: String, color: Color, size: float = 16.0) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = icon(icon_name)
	rect.modulate = color
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func spacer() -> Control:
	var space: Control = Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space


## A rounded chip: a label on a coloured background.
static func chip(text: String, fg: Color, bg: Color, size: int = 12) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", padded(flat(bg, 12), 10, 2))
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var text_label: Label = label(text, &"", size)
	text_label.add_theme_color_override(&"font_color", fg)
	text_label.add_theme_font_override(&"font", font(600))
	panel.add_child(text_label)
	return panel


## Recolours a chip made by chip().
static func set_chip(panel: PanelContainer, text: String, fg: Color, bg: Color) -> void:
	panel.add_theme_stylebox_override(&"panel", padded(flat(bg, 12), 10, 2))
	var text_label: Label = panel.get_child(0) as Label
	text_label.text = text
	text_label.add_theme_color_override(&"font_color", fg)


## Makes a node created in code reachable as %name from the scene that owns `anchor`.
static func own(node: Node, node_name: String, anchor: Node) -> void:
	node.name = node_name
	var scene_owner: Node = anchor.owner if anchor.owner != null else anchor
	if scene_owner.is_ancestor_of(node):
		node.owner = scene_owner
		node.unique_name_in_owner = true


# ------------------------------------------------------------------------------------------------------------
# Theme


static func _build_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = font(400)
	t.default_font_size = 13

	# Buttons: the plain Button is the secondary button.
	_button_type(t, &"Button", flat(CTL, 6), flat(CTL_HI, 6), flat(ACCENT_BG, 6, ACCENT_LINE, 1), TEXT, 12, 6)
	t.set_color(&"font_pressed_color", &"Button", ACCENT_TEXT)
	t.set_color(&"icon_pressed_color", &"Button", ACCENT_TEXT)
	t.set_font(&"font", &"Button", font(600))
	t.set_constant(&"h_separation", &"Button", 6)

	t.set_type_variation(&"PrimaryButton", &"Button")
	_button_type(t, &"PrimaryButton", flat(ACCENT, 6), flat(ACCENT.lightened(0.12), 6), flat(ACCENT.darkened(0.15), 6),
			Color.WHITE, 14, 7)

	t.set_type_variation(&"OutlineButton", &"Button")
	_button_type(t, &"OutlineButton", flat(Color.TRANSPARENT, 6, LINE_HI, 1), flat(CTL, 6, LINE_HI, 1),
			flat(CTL_HI, 6, LINE_HI, 1), TEXT, 12, 6)

	t.set_type_variation(&"IconButton", &"Button")
	_button_type(t, &"IconButton", flat(Color.TRANSPARENT, 6), flat(CTL_HI, 6), flat(ACCENT_BG, 6, ACCENT_LINE, 1),
			TEXT2, 6, 6)
	t.set_color(&"icon_normal_color", &"IconButton", TEXT2)
	t.set_color(&"icon_hover_color", &"IconButton", TEXT)
	t.set_color(&"icon_pressed_color", &"IconButton", ACCENT_TEXT)
	t.set_color(&"icon_hover_pressed_color", &"IconButton", ACCENT_TEXT)
	t.set_color(&"icon_focus_color", &"IconButton", TEXT)
	t.set_color(&"icon_disabled_color", &"IconButton", TEXT3.darkened(0.3))

	# Chip toggles (Auto, Pixel-perfect): outlined, accent when on.
	t.set_type_variation(&"ChipToggle", &"Button")
	_button_type(t, &"ChipToggle", flat(Color.TRANSPARENT, 6, LINE_HI, 1), flat(CTL, 6, LINE_HI, 1),
			flat(ACCENT_BG, 6, ACCENT_LINE, 1), TEXT2, 10, 5)
	t.set_stylebox(&"disabled", &"ChipToggle", padded(flat(ACCENT_BG, 6), 10, 5))
	t.set_color(&"font_disabled_color", &"ChipToggle", Color("#9DB8E0"))
	t.set_color(&"icon_disabled_color", &"ChipToggle", Color("#9DB8E0"))
	t.set_color(&"icon_normal_color", &"ChipToggle", TEXT2)
	t.set_color(&"icon_pressed_color", &"ChipToggle", ACCENT_TEXT)
	t.set_color(&"icon_hover_pressed_color", &"ChipToggle", ACCENT_TEXT)
	t.set_font(&"font", &"ChipToggle", font(500))
	t.set_font_size(&"font_size", &"ChipToggle", 12)

	# Segmented control buttons (speed) and tabs (scenarios).
	t.set_type_variation(&"SegmentButton", &"Button")
	_button_type(t, &"SegmentButton", empty_box(8, 4), flat(CTL, 5), flat(CTL_HI, 5), TEXT3, 8, 4)
	t.set_color(&"font_pressed_color", &"SegmentButton", TEXT)
	t.set_color(&"font_hover_pressed_color", &"SegmentButton", TEXT)
	t.set_font_size(&"font_size", &"SegmentButton", 12)
	var tab_on: StyleBoxFlat = flat(CTL_HI, 6)
	tab_on.border_color = ACCENT
	tab_on.border_width_bottom = 2
	t.set_type_variation(&"TabButton", &"Button")
	_button_type(t, &"TabButton", empty_box(12, 5), flat(CTL, 6), tab_on, TEXT3, 12, 5)
	t.set_color(&"font_pressed_color", &"TabButton", TEXT)
	t.set_color(&"font_hover_pressed_color", &"TabButton", TEXT)
	t.set_font(&"font", &"TabButton", font(500))

	# The round play / pause button.
	t.set_type_variation(&"PlayButton", &"Button")
	_button_type(t, &"PlayButton", flat(CTL_HI, 18), flat(CTL_HI.lightened(0.08), 18), flat(ACCENT, 18), TEXT, 10, 10)
	t.set_color(&"icon_pressed_color", &"PlayButton", Color.WHITE)
	t.set_color(&"icon_hover_pressed_color", &"PlayButton", Color.WHITE)

	# Navigation rows (Home, Session report) and links.
	t.set_type_variation(&"NavButton", &"Button")
	_button_type(t, &"NavButton", empty_box(12, 7), flat(CTL, 6), flat(CTL_HI, 6), TEXT2, 12, 7)
	t.set_color(&"font_pressed_color", &"NavButton", TEXT)
	t.set_color(&"icon_pressed_color", &"NavButton", TEXT)
	t.set_color(&"icon_normal_color", &"NavButton", TEXT2)
	t.set_font(&"font", &"NavButton", font(500))
	t.set_constant(&"h_separation", &"NavButton", 12)
	t.set_type_variation(&"TextLink", &"Button")
	_button_type(t, &"TextLink", empty_box(0, 0), empty_box(0, 0), empty_box(0, 0), ACCENT, 0, 0)
	t.set_color(&"font_hover_color", &"TextLink", ACCENT.lightened(0.2))
	t.set_font(&"font", &"TextLink", font(500))
	t.set_font_size(&"font_size", &"TextLink", 12)
	t.set_type_variation(&"CardButton", &"Button")
	_button_type(t, &"CardButton", flat(BAR, 8, LINE, 1), flat(BAR.lightened(0.04), 8, LINE_HI, 1),
			flat(BAR, 8, ACCENT, 1), TEXT, 6, 6)
	t.set_stylebox(&"focus", &"CardButton", flat(Color.TRANSPARENT, 8, ACCENT, 2))

	# Option buttons look like secondary buttons with a chevron.
	_button_type(t, &"OptionButton", flat(CTL, 6), flat(CTL_HI, 6), flat(CTL_HI, 6, ACCENT, 1), TEXT, 10, 6)
	t.set_icon(&"arrow", &"OptionButton", icon("chev_d"))
	t.set_color(&"font_color", &"OptionButton", TEXT)
	t.set_constant(&"arrow_margin", &"OptionButton", 8)
	t.set_font(&"font", &"OptionButton", font(400))
	_button_type(t, &"MenuButton", flat(Color.TRANSPARENT, 6), flat(CTL_HI, 6), flat(CTL_HI, 6), TEXT2, 6, 4)
	_button_type(t, &"CheckBox", empty_box(2, 4), empty_box(2, 4), empty_box(2, 4), TEXT, 2, 4)
	_button_type(t, &"CheckButton", empty_box(0, 4), empty_box(0, 4), empty_box(0, 4), TEXT, 0, 4)
	t.set_icon(&"checked", &"CheckButton", icon("toggle_on"))
	t.set_icon(&"unchecked", &"CheckButton", icon("toggle_off"))
	t.set_constant(&"h_separation", &"CheckButton", 8)
	_button_type(t, &"ColorPickerButton", flat(FIELD, 6, LINE_HI, 1), flat(FIELD, 6, TEXT3, 1), flat(FIELD, 6, ACCENT, 1),
			TEXT, 4, 4)

	# Fields.
	var field: StyleBox = padded(flat(FIELD, 6, LINE_HI, 1), 10, 5)
	var field_focus: StyleBox = padded(flat(FIELD, 6, ACCENT, 1), 10, 5)
	for type: StringName in [&"LineEdit", &"TextEdit"]:
		t.set_stylebox(&"normal", type, field)
		t.set_stylebox(&"focus", type, field_focus)
		t.set_stylebox(&"read_only", type, padded(flat(Color.TRANSPARENT, 6, LINE, 1), 10, 5))
		t.set_color(&"font_color", type, TEXT)
		t.set_color(&"font_placeholder_color", type, TEXT3)
		t.set_color(&"caret_color", type, ACCENT)
		t.set_color(&"selection_color", type, ACCENT_BG)
		t.set_color(&"font_readonly_color", type, TEXT3)
	t.set_icon(&"clear", &"LineEdit", icon("close"))
	t.set_color(&"clear_button_color", &"LineEdit", TEXT3)
	t.set_color(&"clear_button_color_pressed", &"LineEdit", TEXT)

	# Sliders.
	t.set_stylebox(&"slider", &"HSlider", padded(flat(CTL_HI, 2), 0, 2))
	t.set_stylebox(&"grabber_area", &"HSlider", padded(flat(ACCENT, 2), 0, 2))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", padded(flat(ACCENT, 2), 0, 2))
	t.set_icon(&"grabber", &"HSlider", icon("grabber"))
	t.set_icon(&"grabber_highlight", &"HSlider", icon("grabber"))
	t.set_type_variation(&"ChangedSlider", &"HSlider")
	t.set_stylebox(&"grabber_area", &"ChangedSlider", padded(flat(WARN, 2), 0, 2))
	t.set_stylebox(&"grabber_area_highlight", &"ChangedSlider", padded(flat(WARN, 2), 0, 2))

	# Scroll bars: thin, no track.
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", type, empty_box(3, 3))
		t.set_stylebox(&"grabber", type, flat(CTL_HI, 3))
		t.set_stylebox(&"grabber_highlight", type, flat(LINE_HI.lightened(0.1), 3))
		t.set_stylebox(&"grabber_pressed", type, flat(TEXT3, 3))
	t.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox(&"focus", &"ScrollContainer", StyleBoxEmpty.new())

	# Popups and tooltips.
	var popup: StyleBox = padded(flat(POPUP, 8, LINE_HI, 1), 4, 6)
	t.set_stylebox(&"panel", &"PopupMenu", popup)
	t.set_stylebox(&"hover", &"PopupMenu", padded(flat(ACCENT_BG, 5), 8, 4))
	t.set_stylebox(&"separator", &"PopupMenu", _line_box(LINE_HI))
	t.set_color(&"font_color", &"PopupMenu", TEXT)
	t.set_color(&"font_hover_color", &"PopupMenu", Color.WHITE)
	t.set_color(&"font_disabled_color", &"PopupMenu", TEXT3)
	t.set_constant(&"v_separation", &"PopupMenu", 10)
	t.set_constant(&"item_start_padding", &"PopupMenu", 10)
	t.set_constant(&"item_end_padding", &"PopupMenu", 12)
	t.set_icon(&"radio_checked", &"PopupMenu", icon("check"))
	t.set_icon(&"checked", &"PopupMenu", icon("check"))
	t.set_stylebox(&"panel", &"PopupPanel", popup)
	t.set_stylebox(&"panel", &"TooltipPanel", padded(flat(Color("#2B3038"), 6, LINE_HI, 1), 10, 5))
	t.set_color(&"font_color", &"TooltipLabel", TEXT)
	t.set_font_size(&"font_size", &"TooltipLabel", 12)

	# Labels.
	t.set_color(&"font_color", &"Label", TEXT)
	t.set_type_variation(&"Muted", &"Label")
	t.set_color(&"font_color", &"Muted", TEXT2)
	t.set_type_variation(&"Faint", &"Label")
	t.set_color(&"font_color", &"Faint", TEXT3)
	t.set_font_size(&"font_size", &"Faint", 12)
	t.set_type_variation(&"Heading", &"Label")
	t.set_color(&"font_color", &"Heading", TEXT3)
	t.set_font(&"font", &"Heading", heading_font())
	t.set_font_size(&"font_size", &"Heading", 11)
	t.set_type_variation(&"Title", &"Label")
	t.set_font(&"font", &"Title", font(650))
	t.set_font_size(&"font_size", &"Title", 15)
	t.set_type_variation(&"Strong", &"Label")
	t.set_font(&"font", &"Strong", font(600))
	t.set_type_variation(&"Mono", &"Label")
	t.set_font(&"font", &"Mono", mono_font())
	t.set_font_size(&"font_size", &"Mono", 12)
	t.set_color(&"font_color", &"Mono", TEXT2)

	# Panels.
	t.set_stylebox(&"panel", &"PanelContainer", StyleBoxEmpty.new())
	for spec: Array in [
		[&"SidebarPanel", edged(PANEL, LINE, 0, 0, 1, 0)],
		[&"BarPanel", padded(edged(BAR, LINE, 0, 0, 0, 1), 12, 0)],
		[&"TransportPanel", padded(edged(BAR, LINE, 0, 1, 0, 0), 14, 0)],
		[&"InspectorPanel", edged(PANEL, LINE, 1, 0, 0, 0)],
		[&"SaveBarPanel", padded(edged(Color("#1B1E24"), LINE_HI, 0, 1, 0, 0), 16, 14)],
		[&"CardPanel", padded(flat(Color("#171A20"), 10, LINE, 1), 10, 10)],
		[&"OutputPanel", padded(flat(FIELD, 6, LINE, 1), 10, 8)],
		[&"OverlayCard", padded(flat(Color("#1C2027"), 10, LINE_HI, 1), 24, 20)],
		[&"SegmentPanel", padded(flat(FIELD, 7, LINE, 1), 2, 2)],
		[&"EmptyPanel", padded(flat(Color.TRANSPARENT, 8, LINE_HI, 1), 16, 22)],
		[&"DrawerPanel", edged(PANEL, LINE_HI, 1, 0, 0, 0)],
		[&"IssueCard", padded(flat(Color("#1B1F25"), 8, LINE, 1), 12, 10)],
		[&"ToastPanel", padded(flat(POPUP, 8, LINE_HI, 1), 14, 10)],
	]:
		t.set_type_variation(spec[0], &"PanelContainer")
		t.set_stylebox(&"panel", spec[0], spec[1])
	for box: StyleBoxFlat in [t.get_stylebox(&"panel", &"OverlayCard"), t.get_stylebox(&"panel", &"ToastPanel"),
			t.get_stylebox(&"panel", &"DrawerPanel")]:
		box.shadow_color = Color(0, 0, 0, 0.5)
		box.shadow_size = 14
		box.shadow_offset = Vector2(0, 6)

	t.set_stylebox(&"separator", &"HSeparator", _line_box(LINE))
	t.set_constant(&"separation", &"HSeparator", 1)
	t.set_constant(&"separation", &"HBoxContainer", 8)
	t.set_constant(&"separation", &"VBoxContainer", 8)
	t.set_constant(&"h_separation", &"GridContainer", 8)
	t.set_constant(&"v_separation", &"GridContainer", 8)
	t.set_constant(&"h_separation", &"HFlowContainer", 20)
	t.set_constant(&"v_separation", &"HFlowContainer", 20)
	# SpinBoxes are plain right-aligned fields: arrows hidden (keys, wheel and the slider still change them).
	var none: ImageTexture = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for icon_name: StringName in [&"updown", &"up", &"up_hover", &"up_pressed", &"up_disabled", &"down",
			&"down_hover", &"down_pressed", &"down_disabled"]:
		t.set_icon(icon_name, &"SpinBox", none)
	for box_name: StringName in [&"up_background", &"up_background_hovered", &"up_background_pressed",
			&"up_background_disabled", &"down_background", &"down_background_hovered", &"down_background_pressed",
			&"down_background_disabled", &"field_and_buttons_separator", &"up_down_buttons_separator"]:
		t.set_stylebox(box_name, &"SpinBox", StyleBoxEmpty.new())
	t.set_constant(&"buttons_width", &"SpinBox", 0)
	t.set_constant(&"field_and_buttons_separation", &"SpinBox", 0)
	t.set_constant(&"set_min_buttons_width_from_icons", &"SpinBox", 0)
	return t


static func _button_type(t: Theme, type: StringName, normal: StyleBox, hover: StyleBox, pressed: StyleBox, fg: Color,
		horizontal: float, vertical: float) -> void:
	for box: StyleBox in [normal, hover, pressed]:
		padded(box, horizontal, vertical)
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"pressed", type, pressed)
	t.set_stylebox(&"hover_pressed", type, pressed)
	t.set_stylebox(&"disabled", type, padded(normal.duplicate() as StyleBox, horizontal, vertical))
	t.set_stylebox(&"focus", type, flat(Color.TRANSPARENT, 6, ACCENT, 1))
	t.set_color(&"font_color", type, fg)
	t.set_color(&"font_hover_color", type, TEXT if fg != Color.WHITE else Color.WHITE)
	t.set_color(&"font_focus_color", type, fg)
	t.set_color(&"font_pressed_color", type, fg)
	t.set_color(&"font_hover_pressed_color", type, fg)
	t.set_color(&"font_disabled_color", type, TEXT3)
	t.set_color(&"icon_normal_color", type, fg)
	t.set_color(&"icon_hover_color", type, TEXT if fg != Color.WHITE else Color.WHITE)
	t.set_color(&"icon_pressed_color", type, fg)
	t.set_color(&"icon_hover_pressed_color", type, fg)
	t.set_color(&"icon_focus_color", type, fg)
	t.set_color(&"icon_disabled_color", type, TEXT3)


static func _line_box(color: Color) -> StyleBoxLine:
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = color
	line.thickness = 1
	return line
