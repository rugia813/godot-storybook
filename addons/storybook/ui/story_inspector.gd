extends PanelContainer
## The browser's right column: the story's title and description, the preset picker and its menu, the params,
## the actions with their output, and a save bar pinned to the bottom while .tres files have unsaved changes
## (or right after a save). Also the loading skeleton and the empty state. It only shows state and reports
## edits; the host acts.

## A param widget was edited; index is the param's position in the definition's params.
signal param_changed(index: int, value: Variant)
## An action button was pressed; index is the action's position in the definition's actions.
signal action_pressed(index: int)
signal save_pressed
signal revert_pressed
## The reset button of a changed param row was pressed.
signal param_reset(index: int)
signal reset_all_pressed
## Item of the preset picker: 0 is the authored values, then the definition's presets.
signal preset_chosen(item: int)
## "Copy values as preset" was picked in a … menu.
signal copy_values_pressed
## "Add as preset in editor" was picked (only offered while the editor plugin is listening).
signal add_preset_pressed

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const StoryActionList = preload("res://addons/storybook/ui/story_action_list.gd")
const StoryParamEditor = preload("res://addons/storybook/ui/story_param_editor.gd")
const MENU_COPY: int = 100
const MENU_ADD: int = 101
const SAVED_SECONDS: float = 4.0

## Whether "Add as preset in editor" is offered (for stories with params).
var editor_presets_available: bool = false

var _column: VBoxContainer
var _title: Label
var _description: Label
var _note: Label
var _preset_section: VBoxContainer
var _preset_option: OptionButton
var _edited_tag: PanelContainer
var _params_section: VBoxContainer
var _params_heading: Label
var _reset_all: Button
var _params_menu: MenuButton
var _preset_menu: MenuButton
var _param_editor: StoryParamEditor
var _no_params: Label
var _actions_section: VBoxContainer
var _actions_heading: Label
var _action_list: StoryActionList
var _action_output: PanelContainer
var _action_output_label: Label
var _empty: PanelContainer
var _skeleton: Control
var _save_bar: PanelContainer
var _save_title: Label
var _save_dot: Control
var _save_icon: TextureRect
var _save_files: VBoxContainer
var _save_buttons: HBoxContainer
var _save_button: Button
var _save_note: Label
var _save_timer: SceneTreeTimer
var _dirty_files: Array[Dictionary] = []
var _param_count: int = 0


func _ready() -> void:
	theme_type_variation = &"InspectorPanel"
	custom_minimum_size.x = Style.INSPECTOR_WIDTH
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 0)
	add_child(outer)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var margin: MarginContainer = _margin(16, 16, 16, 20)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", 6)
	margin.add_child(_column)

	_title = Style.label("", &"Strong", 14)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_title)
	_description = Style.label("", &"Muted")
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_description)
	Style.own(_description, "DescriptionLabel", self)
	_note = Style.label("", &"")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_color_override(&"font_color", Style.WARN)
	_note.add_theme_stylebox_override(&"normal", Style.padded(Style.flat(Style.WARN_BG, 6), 10, 8))
	_note.add_theme_font_size_override(&"font_size", 12)
	_column.add_child(_note)

	_preset_section = _section()
	_preset_menu = _more_menu()
	_preset_section.add_child(_heading_row(Style.heading("Preset"), _preset_menu))
	_preset_option = OptionButton.new()
	_preset_option.tooltip_text = "Replay the story with a named set of param values"
	_preset_option.custom_minimum_size.y = 32
	_preset_option.clip_text = true
	_preset_option.item_selected.connect(preset_chosen.emit)
	_preset_section.add_child(_preset_option)
	Style.own(_preset_option, "PresetOption", self)
	var tag_overlay: HBoxContainer = HBoxContainer.new()
	tag_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag_overlay.offset_right = -34
	tag_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_overlay.add_child(Style.spacer())
	_edited_tag = Style.chip("edited", Style.WARN, Style.WARN_BG, 10)
	_edited_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edited_tag.visible = false
	tag_overlay.add_child(_edited_tag)
	_preset_option.add_child(tag_overlay)

	_params_section = _section()
	_params_heading = Style.heading("Params")
	_reset_all = Style.text_button("Reset all", &"TextLink")
	_reset_all.visible = false
	_reset_all.pressed.connect(reset_all_pressed.emit)
	_params_menu = _more_menu()
	_params_section.add_child(_heading_row(_params_heading, _reset_all, _params_menu))
	_param_editor = StoryParamEditor.new()
	_param_editor.value_changed.connect(param_changed.emit)
	_param_editor.reset_requested.connect(param_reset.emit)
	_params_section.add_child(_param_editor)
	Style.own(_param_editor, "ParamEditor", self)
	_no_params = Style.label("This story has no params.", &"Faint")
	_column.add_child(_no_params)

	_actions_section = _section()
	_actions_heading = Style.heading("Actions")
	_actions_section.add_child(_heading_row(_actions_heading))
	_action_list = StoryActionList.new()
	_action_list.action_pressed.connect(action_pressed.emit)
	_actions_section.add_child(_action_list)
	Style.own(_action_list, "ActionList", self)
	_action_output = PanelContainer.new()
	_action_output.theme_type_variation = &"OutputPanel"
	_action_output_label = Style.label("", &"Mono")
	_action_output_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_action_output.add_child(_action_output_label)
	_actions_section.add_child(_action_output)
	Style.own(_action_output_label, "ActionOutput", self)

	_empty = PanelContainer.new()
	_empty.theme_type_variation = &"EmptyPanel"
	var empty_column: VBoxContainer = VBoxContainer.new()
	empty_column.add_theme_constant_override(&"separation", 4)
	_empty.add_child(empty_column)
	var empty_title: Label = Style.label("Nothing to inspect", &"Strong")
	empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_column.add_child(empty_title)
	var empty_text: Label = Style.label("Params and actions appear once the story opens.", &"Faint")
	empty_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_column.add_child(empty_text)
	_column.add_child(_empty)
	_skeleton = Skeleton.new()
	_column.add_child(_skeleton)

	_build_save_bar(outer)
	clear()


## Builds the widgets for a story's first run. `overrides` maps param index to the session value shown
## instead of the live one.
func show_story(story: Node, definition: StoryDefinition, overrides: Dictionary, title: String) -> void:
	_empty.visible = false
	_skeleton.visible = false
	_title.text = title
	_title.visible = true
	_description.text = definition.description
	_description.visible = not definition.description.is_empty()
	_param_editor.build(story, definition.params, overrides)
	_param_count = definition.params.filter(func(param: StoryParam) -> bool: return param != null).size()
	_params_heading.text = "PARAMS  %d" % _param_count
	_params_section.visible = _param_count > 0
	_no_params.visible = _param_count == 0
	_action_list.build(definition.actions)
	_actions_heading.text = "ACTIONS  %d" % _action_list.get_child_count()
	_actions_section.visible = _action_list.visible
	_update_menus()


## The loading skeleton.
func show_loading(title: String) -> void:
	clear()
	_title.text = title
	_title.visible = not title.is_empty()
	_empty.visible = false
	_skeleton.visible = true


func clear() -> void:
	_title.text = ""
	_title.visible = false
	_description.text = ""
	_description.visible = false
	_param_editor.clear()
	_param_count = 0
	_preset_section.visible = false
	_params_section.visible = false
	_no_params.visible = false
	_reset_all.visible = false
	_action_list.clear()
	_actions_section.visible = false
	_skeleton.visible = false
	_empty.visible = true
	set_note("")
	show_action_output("")


## Shows the preset picker with "Authored values" first; no names hides it.
func show_presets(names: PackedStringArray) -> void:
	_preset_option.clear()
	_preset_section.visible = not names.is_empty()
	_edited_tag.visible = false
	if names.is_empty():
		_update_menus()
		return
	_preset_option.add_item("Authored values")
	for preset_name: String in names:
		_preset_option.add_item(preset_name)
	_preset_option.select(0)
	_update_menus()


func select_preset(item: int) -> void:
	if item >= 0 and item < _preset_option.item_count:
		_preset_option.select(item)
	_edited_tag.visible = false


## The "edited" tag: params differ from the chosen preset.
func set_preset_edited(edited: bool) -> void:
	_edited_tag.visible = edited and _preset_option.selected > 0


## Marks a param whose value differs from the story's authored one; Reset all shows while any does.
func set_row_changed(index: int, changed: bool) -> void:
	_param_editor.set_row_changed(index, changed)
	var any: bool = false
	for row: int in _param_editor.get_row_count():
		if _param_editor.is_row_changed(row):
			any = true
			break
	_reset_all.visible = any


## Text an action returned, under the buttons; empty hides it.
func show_action_output(text: String) -> void:
	_action_output_label.text = text
	_action_output.visible = not text.is_empty()


## A warning line under the description ("" hides it), such as a downscaled preview.
func set_note(text: String) -> void:
	_note.text = text
	_note.visible = not text.is_empty()


## The unsaved .tres files (path and count); none hides the save bar unless a save result shows.
func set_dirty_files(files: Array[Dictionary], editor_linked: bool) -> void:
	_dirty_files = files
	if files.is_empty():
		if _save_buttons.visible:
			_save_bar.visible = false
		return
	_save_timer = null
	_save_bar.visible = true
	_save_dot.visible = true
	_save_icon.visible = false
	_save_title.text = "%d unsaved file%s" % [files.size(), "" if files.size() == 1 else "s"]
	_save_title.remove_theme_color_override(&"font_color")
	_fill_files(files.map(func(file: Dictionary) -> Array:
		return [file["path"], "%d value%s" % [file["count"], "" if file["count"] == 1 else "s"], Style.TEXT3]))
	_save_buttons.visible = true
	_save_button.text = "Save"
	_save_note.text = "The editor reloads saved files." if editor_linked else "Close these files in the editor before saving."


func get_dirty_count() -> int:
	return _dirty_files.size()


## After Save: "Saved" with the files (fades after a few seconds), or the error per file and Retry.
func set_save_result(results: Dictionary, reloaded: bool) -> void:
	var failed: Array = results.keys().filter(func(path: String) -> bool: return results[path] != OK)
	_save_bar.visible = true
	_save_dot.visible = false
	_save_icon.visible = true
	if failed.is_empty():
		_save_icon.texture = Style.icon("check")
		_save_icon.modulate = Style.OK
		_save_title.text = "Saved"
		_save_title.add_theme_color_override(&"font_color", Style.TEXT)
		var rows: Array = results.keys().map(func(path: String) -> Array: return [path, "", Style.TEXT3])
		_fill_files(rows)
		_save_buttons.visible = false
		_save_note.text = "Reloaded in the editor" if reloaded else ""
		var timer: SceneTreeTimer = get_tree().create_timer(SAVED_SECONDS, true, false, true)
		_save_timer = timer
		timer.timeout.connect(func() -> void:
			if _save_timer == timer and _dirty_files.is_empty():
				_save_bar.visible = false)
		return
	_save_icon.texture = Style.icon("warn")
	_save_icon.modulate = Style.BAD
	_save_title.text = "Couldn't save %d file%s" % [failed.size(), "" if failed.size() == 1 else "s"]
	_save_title.add_theme_color_override(&"font_color", Style.BAD)
	_fill_files(failed.map(func(path: String) -> Array: return [path, error_string(results[path]), Style.BAD]))
	_save_buttons.visible = true
	_save_button.text = "Retry"
	_save_note.text = "The files may be read-only or open elsewhere."


func is_save_bar_visible() -> bool:
	return _save_bar.visible


## Narrow windows: the inspector floats over the stage as a sheet, with a shadow.
func set_sheet(sheet: bool) -> void:
	if not sheet:
		remove_theme_stylebox_override(&"panel")
		return
	var box: StyleBoxFlat = Style.edged(Style.PANEL, Style.LINE_HI, 1, 0, 0, 0)
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = 18
	add_theme_stylebox_override(&"panel", box)


func get_preset_option() -> OptionButton:
	return _preset_option


func _build_save_bar(outer: VBoxContainer) -> void:
	_save_bar = PanelContainer.new()
	_save_bar.theme_type_variation = &"SaveBarPanel"
	_save_bar.visible = false
	outer.add_child(_save_bar)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	_save_bar.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	_save_dot = StoryParamEditor.Dot.new()
	_save_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_save_dot)
	_save_icon = Style.icon_rect("check", Style.OK)
	header.add_child(_save_icon)
	_save_title = Style.label("", &"Strong")
	header.add_child(_save_title)
	header.add_child(Style.spacer())
	var info: TextureRect = Style.icon_rect("info", Style.TEXT3)
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	info.tooltip_text = "Save writes the changed properties into each .tres file. Revert puts the values back."
	header.add_child(info)
	_save_files = VBoxContainer.new()
	_save_files.add_theme_constant_override(&"separation", 4)
	column.add_child(_save_files)
	_save_buttons = HBoxContainer.new()
	_save_buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(_save_buttons)
	var revert: Button = Style.text_button("Revert", &"OutlineButton")
	revert.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	revert.custom_minimum_size.y = 32
	revert.tooltip_text = "Put every unsaved value back to the one on disk"
	revert.pressed.connect(revert_pressed.emit)
	_save_buttons.add_child(revert)
	Style.own(revert, "RevertButton", self)
	_save_button = Style.text_button("Save", &"PrimaryButton")
	_save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_button.custom_minimum_size.y = 32
	_save_button.pressed.connect(save_pressed.emit)
	_save_buttons.add_child(_save_button)
	Style.own(_save_button, "SaveButton", self)
	_save_note = Style.label("", &"Faint", 11)
	_save_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_save_note)


## One row per file: [path, right text, right colour].
func _fill_files(rows: Array) -> void:
	for child: Node in _save_files.get_children():
		child.queue_free()
	for entry: Array in rows:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		row.add_child(Style.icon_rect("save", Style.TEXT3, 14))
		var file: Label = Style.label(String(entry[0]).get_file(), &"Mono")
		file.tooltip_text = entry[0]
		file.mouse_filter = Control.MOUSE_FILTER_PASS
		file.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		file.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(file)
		var right: Label = Style.label(entry[1], &"Faint")
		right.add_theme_color_override(&"font_color", entry[2])
		row.add_child(right)
		_save_files.add_child(row)


func _update_menus() -> void:
	var has_params: bool = _param_count > 0
	for menu: MenuButton in [_preset_menu, _params_menu]:
		var popup: PopupMenu = menu.get_popup()
		popup.clear()
		popup.add_icon_item(Style.icon("copy"), "Copy values as preset", MENU_COPY)
		if editor_presets_available:
			popup.add_icon_item(Style.icon("editor"), "Add as preset in editor", MENU_ADD)
	# One … menu: on the preset heading when there are presets, else on the params heading.
	_preset_menu.visible = has_params
	_params_menu.visible = has_params and not _preset_section.visible


func _more_menu() -> MenuButton:
	var menu: MenuButton = MenuButton.new()
	menu.icon = Style.icon("more")
	menu.flat = true
	menu.tooltip_text = "More"
	menu.custom_minimum_size = Vector2(26, 22)
	menu.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_theme_color_override(&"icon_normal_color", Style.TEXT2)
	menu.get_popup().id_pressed.connect(func(id: int) -> void:
		if id == MENU_COPY:
			copy_values_pressed.emit()
		elif id == MENU_ADD:
			add_preset_pressed.emit())
	return menu


func _section() -> VBoxContainer:
	var section: VBoxContainer = VBoxContainer.new()
	section.add_theme_constant_override(&"separation", 6)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 8
	section.add_child(gap)
	_column.add_child(section)
	return section


func _heading_row(heading: Label, right: Control = null, menu: Control = null) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size.y = 22
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	for control: Control in [right, menu]:
		if control != null:
			control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(control)
	return row


func _margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", left)
	margin.add_theme_constant_override(&"margin_top", top)
	margin.add_theme_constant_override(&"margin_right", right)
	margin.add_theme_constant_override(&"margin_bottom", bottom)
	return margin


## Grey bars where the params will be, while the story loads.
class Skeleton extends Control:
	const BARS: Array = [[0.0, 0.9, 12], [22.0, 0.7, 12], [58.0, 0.3, 10], [78.0, 1.0, 30], [124.0, 0.3, 10],
			[144.0, 1.0, 30], [190.0, 0.3, 10], [210.0, 0.6, 30]]

	func _init() -> void:
		custom_minimum_size.y = 250
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var box: StyleBoxFlat = Style.flat(Style.CTL, 5)
		for bar: Array in BARS:
			draw_style_box(box, Rect2(0, bar[0], size.x * bar[1], bar[2]))
