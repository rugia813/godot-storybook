extends PanelContainer
## The browser's right column: the story's description, action buttons and their output, param widgets,
## and the unsaved .tres list with Save. It only shows state and reports edits; the host acts.

## A param widget was edited; index is the param's position in the definition's params.
signal param_changed(index: int, value: Variant)
## An action button was pressed; index is the action's position in the definition's actions.
signal action_pressed(index: int)
signal save_pressed
## The reset button of a changed param row was pressed.
signal param_reset(index: int)
## "Copy values as preset" was pressed.
signal copy_values_pressed
## "Add as preset in editor" was pressed (only shown while the editor plugin is listening).
signal add_preset_pressed

const StoryActionList = preload("res://addons/storybook/ui/story_action_list.gd")
const StoryParamEditor = preload("res://addons/storybook/ui/story_param_editor.gd")

## Whether "Add as preset in editor" is offered (for stories with params).
var editor_presets_available: bool = false

@onready var _description_label: Label = %DescriptionLabel
@onready var _actions_header: Label = $Scroll/Column/ActionsHeader
@onready var _action_list: StoryActionList = %ActionList
@onready var _action_output: Label = %ActionOutput
@onready var _params_header: Label = %ParamsHeader
@onready var _param_editor: StoryParamEditor = %ParamEditor
@onready var _copy_values_button: Button = %CopyValuesButton
@onready var _add_preset_button: Button = %AddPresetButton
@onready var _dirty_label: Label = %DirtyLabel
@onready var _save_button: Button = %SaveButton
@onready var _result_label: Label = %ResultLabel


func _ready() -> void:
	_param_editor.value_changed.connect(param_changed.emit)
	_param_editor.reset_requested.connect(param_reset.emit)
	_copy_values_button.pressed.connect(copy_values_pressed.emit)
	_add_preset_button.pressed.connect(add_preset_pressed.emit)
	_action_list.action_pressed.connect(action_pressed.emit)
	_save_button.pressed.connect(save_pressed.emit)


## Builds the widgets for a story's first run. `overrides` maps param index to the session value shown
## instead of the live one.
func show_story(story: Node, definition: StoryDefinition, overrides: Dictionary) -> void:
	_description_label.text = definition.description
	_param_editor.build(story, definition.params, overrides)
	_params_header.visible = not definition.params.is_empty()
	_copy_values_button.visible = not definition.params.is_empty()
	_add_preset_button.visible = editor_presets_available and not definition.params.is_empty()
	_action_list.build(definition.actions)
	_actions_header.visible = _action_list.visible


func clear() -> void:
	_description_label.text = ""
	_param_editor.clear()
	_params_header.visible = false
	_copy_values_button.visible = false
	_add_preset_button.visible = false
	_action_list.clear()
	_actions_header.visible = false
	show_action_output("")


## Highlights the label of a param whose value differs from the story's authored one.
func set_row_changed(index: int, changed: bool) -> void:
	_param_editor.set_row_changed(index, changed)


## Text an action returned, under the buttons; empty hides it.
func show_action_output(text: String) -> void:
	_action_output.text = text
	_action_output.visible = not text.is_empty()


## The unsaved .tres list (one entry per file); empty disables Save.
func set_dirty_lines(lines: PackedStringArray) -> void:
	_save_button.disabled = lines.is_empty()
	_dirty_label.text = "No unsaved .tres changes." if lines.is_empty() else "\n".join(lines)


func set_save_result(text: String) -> void:
	_result_label.text = text
