class_name StoryParamEditor
extends VBoxContainer
## Builds one labelled widget per StoryParam from the target property's own type and hints, and
## reports edits through value_changed. The host owns what happens to the value.

## A widget was edited; index is the param's position in StoryScene.params.
signal value_changed(index: int, value: Variant)

const CHANGED_COLOR: Color = Color(1.0, 0.82, 0.4)
const ABSOLUTE_LIMIT: float = 1.0e9
const DEFAULT_FLOAT_STEP: float = 0.01

var _labels: Array[Label] = []


## Rebuilds the widgets. overrides maps param index to the session value shown instead of the live one.
func build(story_root: Node, params: Array[StoryParam], overrides: Dictionary) -> void:
	clear()
	for index: int in params.size():
		_add_row(index, params[index], story_root, overrides)


func clear() -> void:
	_labels.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## Highlights the label of a param whose value differs from the story's authored one.
func set_row_changed(index: int, changed: bool) -> void:
	if index >= 0 and index < _labels.size() and _labels[index] != null:
		_labels[index].self_modulate = CHANGED_COLOR if changed else Color.WHITE


func _add_row(index: int, param: StoryParam, story_root: Node, overrides: Dictionary) -> void:
	if param == null:
		_labels.append(null)
		return
	var target: Object = param.resolve_target(story_root)
	var info: Dictionary = param.get_property_info(target)
	var label: Label = Label.new()
	label.text = param.get_display_label() + ("  [.tres]" if param.is_saveable() else "")
	label.tooltip_text = _describe_destination(param)
	_labels.append(label)
	add_child(label)
	var control: Control
	if target == null:
		control = _make_read_only("target not found")
	elif info.is_empty():
		control = _make_read_only("no property '%s'" % param.property)
	else:
		var value: Variant = overrides[index] if overrides.has(index) else target.get(param.property)
		control = _make_widget(index, info, value)
	add_child(control)


func _describe_destination(param: StoryParam) -> String:
	if param.target_resource == null:
		return "%s:%s (this session only)" % [param.target_node, param.property]
	if param.is_saveable():
		return "%s : %s (Save writes the file)" % [param.target_resource.resource_path, param.property]
	return "%s (not a standalone .tres; this session only)" % param.property


func _make_widget(index: int, info: Dictionary, value: Variant) -> Control:
	var type: int = info["type"]
	if info["hint"] == PROPERTY_HINT_ENUM and (type == TYPE_INT or type == TYPE_STRING):
		return _make_enum(index, info, value)
	match type:
		TYPE_BOOL:
			return _make_bool(index, value)
		TYPE_INT, TYPE_FLOAT:
			return _make_number(index, info, value)
		TYPE_VECTOR2:
			return _make_vector(index, info, value, 2)
		TYPE_VECTOR3:
			return _make_vector(index, info, value, 3)
		TYPE_COLOR:
			return _make_color(index, value)
	return _make_read_only("%s is not editable here: %s" % [type_string(type), str(value)])


func _make_read_only(reason: String) -> Control:
	var label: Label = Label.new()
	label.text = "(read-only) " + reason
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	return label


func _make_bool(index: int, value: bool) -> Control:
	var box: CheckBox = CheckBox.new()
	box.text = "Enabled"
	box.button_pressed = value
	box.toggled.connect(func(on: bool) -> void: value_changed.emit(index, on))
	return box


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
	else:
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(number: float) -> void:
		if slider != null:
			slider.set_value_no_signal(number)
		value_changed.emit(index, int(number) if is_int else number))
	row.add_child(spin)
	return row


func _make_vector(index: int, info: Dictionary, value: Variant, components: int) -> Control:
	var range_info: Dictionary = _parse_range(info, false)
	range_info["min"] = -ABSOLUTE_LIMIT
	range_info["max"] = ABSOLUTE_LIMIT
	range_info["greater"] = true
	range_info["less"] = true
	var row: HBoxContainer = HBoxContainer.new()
	var spins: Array[SpinBox] = []
	for axis: int in components:
		var spin: SpinBox = _make_spin(range_info)
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.value = value[axis]
		spin.prefix = "xyz"[axis]
		spins.append(spin)
		row.add_child(spin)
	for spin: SpinBox in spins:
		spin.value_changed.connect(func(_number: float) -> void:
			value_changed.emit(index, Vector2(spins[0].value, spins[1].value) if components == 2
					else Vector3(spins[0].value, spins[1].value, spins[2].value)))
	return row


func _make_color(index: int, value: Color) -> Control:
	var picker: ColorPickerButton = ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(0.0, 28.0)
	picker.edit_alpha = true
	picker.color = value
	picker.color_changed.connect(func(color: Color) -> void: value_changed.emit(index, color))
	return picker


func _make_spin(range_info: Dictionary) -> SpinBox:
	var spin: SpinBox = SpinBox.new()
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
