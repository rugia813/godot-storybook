extends VBoxContainer
## Builds one labelled widget per StoryParam from the target property's own type and hints, and
## reports edits through value_changed. Each param is a header row (dot, label, .tres tag, reset) followed by
## its widget. A changed row gets an amber dot, an amber slider and a reset button. The host owns what
## happens to the value.

## A widget was edited; index is the param's position in the definition's params.
signal value_changed(index: int, value: Variant)
## The reset button of a changed row was pressed.
signal reset_requested(index: int)

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const ABSOLUTE_LIMIT: float = 1.0e9
const DEFAULT_FLOAT_STEP: float = 0.01
const MULTILINE_HEIGHT: float = 84.0
const SPIN_WITH_SLIDER_WIDTH: float = 104.0
## Vector and rect types: component count, whether components are integers, and their labels.
const COMPOSITE_TYPES: Dictionary = {
	TYPE_VECTOR2: [2, false, "xy"], TYPE_VECTOR2I: [2, true, "xy"],
	TYPE_VECTOR3: [3, false, "xyz"], TYPE_VECTOR3I: [3, true, "xyz"],
	TYPE_VECTOR4: [4, false, "xyzw"], TYPE_VECTOR4I: [4, true, "xyzw"],
	TYPE_RECT2: [4, false, "xywh"], TYPE_RECT2I: [4, true, "xywh"],
}

var _labels: Array[Label] = []
var _resets: Array[Button] = []
var _dots: Array[Control] = []
## Param index to the row's slider, for the changed colour.
var _sliders: Dictionary = {}


func _init() -> void:
	add_theme_constant_override(&"separation", 6)


## Rebuilds the widgets. overrides maps param index to the session value shown instead of the live one.
func build(story_root: Node, params: Array[StoryParam], overrides: Dictionary) -> void:
	clear()
	for index: int in params.size():
		_add_row(index, params[index], story_root, overrides)


func clear() -> void:
	_labels.clear()
	_resets.clear()
	_dots.clear()
	_sliders.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## Marks a param whose value differs from the story's authored one: amber dot and slider, and its reset.
func set_row_changed(index: int, changed: bool) -> void:
	if index >= 0 and index < _labels.size() and _labels[index] != null:
		_dots[index].visible = changed
		_resets[index].visible = changed
		if _sliders.has(index):
			(_sliders[index] as HSlider).theme_type_variation = &"ChangedSlider" if changed else &""


## The reset button of param `index`, or null.
func get_reset_button(index: int) -> Button:
	return _resets[index] if index >= 0 and index < _resets.size() else null


func get_row_count() -> int:
	return _dots.size()


func is_row_changed(index: int) -> bool:
	return index >= 0 and index < _dots.size() and _dots[index] != null and _dots[index].visible


func _add_row(index: int, param: StoryParam, story_root: Node, overrides: Dictionary) -> void:
	if param == null:
		_labels.append(null)
		_resets.append(null)
		_dots.append(null)
		return
	var target: Object = param.resolve_target(story_root)
	var info: Dictionary = param.get_property_info(target)
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 6)
	header.custom_minimum_size.y = 24
	if get_child_count() > 0:
		# Room between a widget and the next param's header.
		header.custom_minimum_size.y = 34
	var dot: Dot = Dot.new()
	dot.visible = false
	header.add_child(dot)
	var label: Label = Style.label(param.get_display_label(), &"Strong")
	label.tooltip_text = _describe_destination(param)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(label)
	if param.is_saveable():
		var tag: PanelContainer = Style.chip(".tres", Style.TEXT2, Style.CTL, 10)
		tag.tooltip_text = label.tooltip_text
		tag.mouse_filter = Control.MOUSE_FILTER_PASS
		tag.size_flags_vertical = Control.SIZE_SHRINK_END
		header.add_child(tag)
	header.add_child(Style.spacer())
	var original: String = ""
	if target != null and not info.is_empty() and param.target_resource == null:
		original = _short_value(target.get(param.property))
	var reset: Button = Style.icon_button("reset", "Reset to the authored value" if param.target_resource == null
			else "Reset to the value on disk", false, 24)
	if not original.is_empty():
		reset.tooltip_text += " (%s)" % original
	reset.visible = false
	reset.size_flags_vertical = Control.SIZE_SHRINK_END
	reset.pressed.connect(reset_requested.emit.bind(index))
	header.add_child(reset)
	_labels.append(label)
	_resets.append(reset)
	_dots.append(dot)
	add_child(header)
	var control: Control
	if target == null:
		control = _make_read_only("target not found")
	elif info.is_empty():
		control = _make_read_only("no property '%s'" % param.property)
	else:
		var value: Variant = overrides[index] if overrides.has(index) else target.get(param.property)
		control = _make_widget(index, info, value)
	add_child(control)


static func _short_value(value: Variant) -> String:
	var text: String = str(value)
	return text if text.length() <= 24 else text.substr(0, 23) + "…"


## The amber dot before a changed param's label.
class Dot extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(8, 20)
		size_flags_vertical = Control.SIZE_SHRINK_END
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(size * 0.5, 3.0, Style.WARN, true, -1.0, true)


func _describe_destination(param: StoryParam) -> String:
	if param.target_resource == null:
		return "%s:%s (this session only)" % [param.target_node, param.property]
	if param.is_saveable():
		return "%s : %s (Save writes the file)" % [param.target_resource.resource_path, param.property]
	return "%s (not a standalone .tres; this session only)" % param.property


func _make_widget(index: int, info: Dictionary, value: Variant) -> Control:
	var type: int = info["type"]
	var hint: int = info["hint"]
	if hint == PROPERTY_HINT_ENUM and (type == TYPE_INT or type == TYPE_STRING):
		return _make_enum(index, info, value)
	if hint == PROPERTY_HINT_FLAGS and type == TYPE_INT:
		return _make_flags(index, info, value)
	if COMPOSITE_TYPES.has(type):
		return _make_composite(index, info, value, type)
	match type:
		TYPE_BOOL:
			return _make_bool(index, value)
		TYPE_INT, TYPE_FLOAT:
			return _make_number(index, info, value)
		TYPE_STRING, TYPE_STRING_NAME:
			return _make_text(index, value, type == TYPE_STRING_NAME, hint == PROPERTY_HINT_MULTILINE_TEXT)
		TYPE_COLOR:
			return _make_color(index, value)
	return _make_read_only("%s is not editable here: %s" % [type_string(type), str(value)])


func _make_read_only(reason: String) -> Control:
	var label: Label = Style.label(reason + "  (not editable)", &"Mono")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override(&"font_color", Style.TEXT3)
	label.add_theme_stylebox_override(&"normal", Style.padded(Style.flat(Color.TRANSPARENT, 6, Style.LINE, 1), 10, 6))
	return label


func _make_bool(index: int, value: bool) -> Control:
	var toggle: CheckButton = CheckButton.new()
	toggle.text = "On" if value else "Off"
	toggle.button_pressed = value
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.toggled.connect(func(on: bool) -> void:
		toggle.text = "On" if on else "Off"
		value_changed.emit(index, on))
	return toggle


func _make_text(index: int, value: Variant, is_name: bool, multiline: bool) -> Control:
	if multiline:
		var area: TextEdit = TextEdit.new()
		area.text = str(value)
		area.custom_minimum_size = Vector2(0.0, MULTILINE_HEIGHT)
		area.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		area.text_changed.connect(func() -> void: value_changed.emit(index, area.text))
		return area
	var line: LineEdit = LineEdit.new()
	line.text = str(value)
	line.text_changed.connect(func(text: String) -> void:
		value_changed.emit(index, StringName(text) if is_name else text))
	return line


func _make_enum(index: int, info: Dictionary, value: Variant) -> Control:
	var options: OptionButton = OptionButton.new()
	var is_text: bool = info["type"] == TYPE_STRING
	var next_id: int = 0
	for entry: String in String(info["hint_string"]).split(","):
		var parts: PackedStringArray = entry.rsplit(":", true, 1)
		if parts.size() == 2 and parts[1].is_valid_int() and not is_text:
			next_id = parts[1].to_int()
			options.add_item(parts[0], next_id)
		else:
			options.add_item(entry, options.item_count if is_text else next_id)
		next_id += 1
	var selected: int = options.get_item_index(int(value)) if not is_text else _find_item_by_text(options, str(value))
	if selected >= 0:
		options.select(selected)
	options.item_selected.connect(func(item: int) -> void:
		value_changed.emit(index, options.get_item_text(item) if is_text else options.get_item_id(item)))
	return options


func _find_item_by_text(options: OptionButton, text: String) -> int:
	for item: int in options.item_count:
		if options.get_item_text(item) == text:
			return item
	return -1


## One checkbox per flag of a PROPERTY_HINT_FLAGS int ("A,B,C" or "A:1,B:4").
func _make_flags(index: int, info: Dictionary, value: Variant) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	var boxes: Array[CheckBox] = []
	var bits: Array[int] = []
	var next_bit: int = 1
	for entry: String in String(info["hint_string"]).split(",", false):
		var parts: PackedStringArray = entry.rsplit(":", true, 1)
		var bit: int = parts[1].to_int() if parts.size() == 2 and parts[1].is_valid_int() else next_bit
		next_bit = bit << 1
		var box: CheckBox = CheckBox.new()
		box.text = parts[0]
		box.button_pressed = (int(value) & bit) != 0
		boxes.append(box)
		bits.append(bit)
		column.add_child(box)
	for box: CheckBox in boxes:
		box.toggled.connect(func(_on: bool) -> void:
			var flags: int = 0
			for i: int in boxes.size():
				if boxes[i].button_pressed:
					flags |= bits[i]
			value_changed.emit(index, flags))
	return column


func _make_number(index: int, info: Dictionary, value: Variant) -> Control:
	var is_int: bool = info["type"] == TYPE_INT
	var range_info: Dictionary = _parse_range(info, is_int)
	var row: HBoxContainer = HBoxContainer.new()
	var spin: SpinBox = _make_spin(range_info)
	spin.value = float(value)
	var slider: HSlider = null
	if range_info["bounded"]:
		slider = HSlider.new()
		slider.min_value = range_info["min"]
		slider.max_value = range_info["max"]
		slider.step = range_info["step"]
		slider.value = float(value)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(number: float) -> void:
			spin.set_value_no_signal(number)
			value_changed.emit(index, int(number) if is_int else number))
		row.add_child(slider)
		_sliders[index] = slider
		# Next to a slider the spin box keeps room for its value and suffix.
		spin.custom_minimum_size.x = SPIN_WITH_SLIDER_WIDTH
	else:
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(number: float) -> void:
		if slider != null:
			slider.set_value_no_signal(number)
		value_changed.emit(index, int(number) if is_int else number))
	row.add_child(spin)
	return row


## Vectors and rects: one spin box per component.
func _make_composite(index: int, info: Dictionary, value: Variant, type: int) -> Control:
	var spec: Array = COMPOSITE_TYPES[type]
	var count: int = spec[0]
	var is_int: bool = spec[1]
	var names: String = spec[2]
	var range_info: Dictionary = _parse_range(info, is_int)
	range_info["min"] = -ABSOLUTE_LIMIT
	range_info["max"] = ABSOLUTE_LIMIT
	range_info["greater"] = true
	range_info["less"] = true
	var components: Array[float] = _split_components(value, type)
	var row: HBoxContainer = HBoxContainer.new()
	var spins: Array[SpinBox] = []
	for axis: int in count:
		var spin: SpinBox = _make_spin(range_info)
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.value = components[axis]
		spin.prefix = names[axis]
		spins.append(spin)
		row.add_child(spin)
	for spin: SpinBox in spins:
		spin.value_changed.connect(func(_number: float) -> void:
			var values: Array[float] = []
			for each: SpinBox in spins:
				values.append(each.value)
			value_changed.emit(index, _join_components(values, type)))
	return row


func _split_components(value: Variant, type: int) -> Array[float]:
	var components: Array[float] = []
	match type:
		TYPE_RECT2, TYPE_RECT2I:
			components.assign([value.position.x, value.position.y, value.size.x, value.size.y])
		_:
			for axis: int in COMPOSITE_TYPES[type][0]:
				components.append(float(value[axis]))
	return components


func _join_components(c: Array[float], type: int) -> Variant:
	match type:
		TYPE_VECTOR2:
			return Vector2(c[0], c[1])
		TYPE_VECTOR2I:
			return Vector2i(roundi(c[0]), roundi(c[1]))
		TYPE_VECTOR3:
			return Vector3(c[0], c[1], c[2])
		TYPE_VECTOR3I:
			return Vector3i(roundi(c[0]), roundi(c[1]), roundi(c[2]))
		TYPE_VECTOR4:
			return Vector4(c[0], c[1], c[2], c[3])
		TYPE_VECTOR4I:
			return Vector4i(roundi(c[0]), roundi(c[1]), roundi(c[2]), roundi(c[3]))
		TYPE_RECT2:
			return Rect2(c[0], c[1], c[2], c[3])
		TYPE_RECT2I:
			return Rect2i(roundi(c[0]), roundi(c[1]), roundi(c[2]), roundi(c[3]))
	return null


func _make_color(index: int, value: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	var picker: ColorPickerButton = ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(44.0, 30.0)
	picker.edit_alpha = true
	picker.color = value
	row.add_child(picker)
	var hex: LineEdit = LineEdit.new()
	hex.text = value.to_html(true).to_upper()
	hex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex.add_theme_font_override(&"font", Style.mono_font())
	hex.add_theme_font_size_override(&"font_size", 12)
	row.add_child(hex)
	picker.color_changed.connect(func(color: Color) -> void:
		hex.text = color.to_html(true).to_upper()
		value_changed.emit(index, color))
	hex.text_submitted.connect(func(text: String) -> void:
		if Color.html_is_valid(text):
			picker.color = Color.html(text)
			value_changed.emit(index, picker.color)
		hex.text = picker.color.to_html(true).to_upper())
	hex.focus_exited.connect(func() -> void: hex.text_submitted.emit(hex.text))
	return row


func _make_spin(range_info: Dictionary) -> SpinBox:
	var spin: SpinBox = SpinBox.new()
	spin.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	spin.min_value = range_info["min"]
	spin.max_value = range_info["max"]
	spin.step = range_info["step"]
	spin.allow_greater = range_info["greater"]
	spin.allow_lesser = range_info["less"]
	spin.suffix = range_info["suffix"]
	return spin


## min/max/step/suffix from a PROPERTY_HINT_RANGE string; bounded means a slider fits.
func _parse_range(info: Dictionary, is_int: bool) -> Dictionary:
	var result: Dictionary = {
		"min": -ABSOLUTE_LIMIT, "max": ABSOLUTE_LIMIT, "step": 1.0 if is_int else DEFAULT_FLOAT_STEP,
		"greater": true, "less": true, "suffix": "", "bounded": false,
	}
	if info["hint"] != PROPERTY_HINT_RANGE:
		return result
	var parts: PackedStringArray = String(info["hint_string"]).split(",")
	if parts.size() < 2 or not parts[0].is_valid_float() or not parts[1].is_valid_float():
		return result
	result["min"] = parts[0].to_float()
	result["max"] = parts[1].to_float()
	if parts.size() > 2 and parts[2].is_valid_float() and parts[2].to_float() > 0.0:
		result["step"] = parts[2].to_float()
	result["greater"] = false
	result["less"] = false
	for flag: String in parts.slice(2):
		if flag == "or_greater":
			result["greater"] = true
		elif flag == "or_less":
			result["less"] = true
		elif flag.begins_with("suffix:"):
			result["suffix"] = flag.trim_prefix("suffix:")
	result["bounded"] = not (result["greater"] or result["less"])
	return result
