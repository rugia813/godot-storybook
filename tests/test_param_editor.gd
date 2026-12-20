extends RefCounted
## The param editor builds the right widget for each type and emits values of the property's own type.

const StoryParamEditor = preload("res://addons/storybook/ui/story_param_editor.gd")
const PROPERTIES: Array[StringName] = [&"text", &"notes", &"tag", &"cell", &"offset3", &"area", &"area_i",
		&"elements", &"level", &"tint"]

var _emitted: Dictionary = {}


func run(t: SceneTree) -> void:
	var target: Node2D = Node2D.new()
	target.set_script(load("res://tests/fixtures/param_types.gd"))
	var params: Array[StoryParam] = []
	for property: StringName in PROPERTIES:
		var param: StoryParam = StoryParam.new()
		param.target_node = NodePath(".")
		param.property = property
		params.append(param)
	var editor: StoryParamEditor = StoryParamEditor.new()
	t.root.add_child(editor)
	editor.value_changed.connect(func(index: int, value: Variant) -> void: _emitted[PROPERTIES[index]] = value)
	editor.build(target, params, {})
	# Each param is a header row followed by its widget.
	var widgets: Array[Node] = []
	for i: int in range(1, editor.get_child_count(), 2):
		widgets.append(editor.get_child(i))
	t.check_eq(widgets.size(), PROPERTIES.size(), "one widget per param")
	t.check(widgets[0] is LineEdit, "String: line edit")
	t.check(widgets[1] is TextEdit, "multiline String: text edit")
	t.check(widgets[2] is LineEdit, "StringName: line edit")
	t.check_eq(widgets[3].get_child_count(), 2, "Vector2i: two spin boxes")
	t.check_eq(widgets[5].get_child_count(), 4, "Rect2: four spin boxes")
	t.check_eq(widgets[7].get_child_count(), 3, "flags: one checkbox per flag")
	t.check((widgets[7].get_child(0) as CheckBox).button_pressed and not (widgets[7].get_child(1) as CheckBox).button_pressed
			and (widgets[7].get_child(2) as CheckBox).button_pressed, "flags reflect the value")

	(widgets[0] as LineEdit).text_changed.emit("bye")
	t.check_eq(_emitted.get(&"text"), "bye", "String value")
	(widgets[2] as LineEdit).text_changed.emit("other")
	t.check_eq(_emitted.get(&"tag"), &"other", "StringName value keeps its type")
	(widgets[3].get_child(1) as SpinBox).value = 9
	t.check_eq(_emitted.get(&"cell"), Vector2i(2, 9), "Vector2i value")
	(widgets[5].get_child(3) as SpinBox).value = 8.5
	t.check_eq(_emitted.get(&"area"), Rect2(1, 2, 3, 8.5), "Rect2 value")
	(widgets[6].get_child(0) as SpinBox).value = 7
	t.check_eq(_emitted.get(&"area_i"), Rect2i(7, 2, 3, 4), "Rect2i value")
	(widgets[7].get_child(1) as CheckBox).button_pressed = true
	t.check_eq(_emitted.get(&"elements"), 7, "flags value")

	editor.set_row_changed(3, true)
	var reset: Button = editor.get_reset_button(3)
	t.check(reset.visible, "changed row shows its reset button")
	t.check(editor.is_row_changed(3) and not editor.is_row_changed(2), "changed row is marked")
	var resets: Array[int] = []
	editor.reset_requested.connect(func(index: int) -> void: resets.append(index))
	reset.pressed.emit()
	t.check_eq(resets, [3] as Array[int], "reset button reports its row")
	editor.queue_free()
	target.free()
