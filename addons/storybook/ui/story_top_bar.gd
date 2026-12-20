extends PanelContainer
## The bar above the stage: a story-list toggle while the list is hidden, the breadcrumb (folder › story),
## "Linked to editor" while the editor plugin listens, the report button while the list is hidden, and the
## inspector toggle. It only shows state and reports presses; the host acts.

signal sidebar_toggled
signal report_pressed
signal inspector_toggled(open: bool)

const Style = preload("res://addons/storybook/ui/storybook_style.gd")

var _sidebar_button: Button
var _folder_label: Label
var _chevron: TextureRect
var _title_label: Label
var _editor_chip: PanelContainer
var _report_button: Button
var _inspector_button: Button


func _ready() -> void:
	theme_type_variation = &"BarPanel"
	custom_minimum_size.y = Style.TOP_BAR_HEIGHT
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_sidebar_button = Style.icon_button("panel_l", "Show the story list (S)")
	_sidebar_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sidebar_button.pressed.connect(sidebar_toggled.emit)
	row.add_child(_sidebar_button)
	var crumbs: HBoxContainer = HBoxContainer.new()
	crumbs.add_theme_constant_override(&"separation", 6)
	crumbs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crumbs.clip_contents = true
	row.add_child(crumbs)
	var lead: Control = Control.new()
	lead.custom_minimum_size.x = 8
	crumbs.add_child(lead)
	_folder_label = Style.label("", &"Faint", 13)
	crumbs.add_child(_folder_label)
	_chevron = Style.icon_rect("chev_r", Style.TEXT3, 14)
	crumbs.add_child(_chevron)
	_title_label = Style.label("", &"Title", 14)
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crumbs.add_child(_title_label)
	Style.own(_title_label, "TitleLabel", self)
	_editor_chip = Style.chip("●  Linked to editor", Style.OK_TEXT, Style.OK_BG, 12)
	_editor_chip.tooltip_text = "The editor with the Storybook plugin is listening: presets and saves reach it."
	_editor_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_editor_chip.visible = false
	row.add_child(_editor_chip)
	_report_button = Style.icon_button("flag", "Session report")
	_report_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_report_button.pressed.connect(report_pressed.emit)
	row.add_child(_report_button)
	_inspector_button = Style.icon_button("panel_r", "Inspector (I)", true)
	_inspector_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inspector_button.toggled.connect(inspector_toggled.emit)
	row.add_child(_inspector_button)
	Style.own(_inspector_button, "InspectorButton", self)
	set_sidebar_hidden(false)


## The breadcrumb: `folder` (may be "") and the story's title.
func set_title(folder: String, title: String) -> void:
	_folder_label.text = folder
	_folder_label.visible = not folder.is_empty()
	_chevron.visible = not folder.is_empty()
	_title_label.text = title


func get_title() -> String:
	return _title_label.text


func set_editor_linked(linked: bool) -> void:
	_editor_chip.visible = linked


## While the story list is hidden, the bar offers it back and takes over the report button.
func set_sidebar_hidden(hidden: bool) -> void:
	_sidebar_button.visible = hidden
	_report_button.visible = hidden


func set_inspector_open(open: bool) -> void:
	_inspector_button.set_pressed_no_signal(open)


## The inspector toggle only applies while a story is open.
func set_inspector_available(available: bool) -> void:
	_inspector_button.visible = available


func set_report_count(count: int) -> void:
	_report_button.tooltip_text = "Session report (%d)" % count
