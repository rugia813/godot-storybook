extends RefCounted
## The story browser's param edits, with no UI. Node params become session values, keyed by param key and
## re-applied to every new instance of the story. Resource params edit the cached resource itself: edits
## of a .tres file are tracked as unsaved until save() writes them, and edits that cannot be saved
## (sub-resources) are live only. revert_all() puts every unsaved and live edit back.

## The set of unsaved .tres edits changed: a property became unsaved, or saved, reverted or edited back.
signal dirty_changed

const TresPropertyWriter = preload("res://addons/storybook/core/tres_property_writer.gd")

## Params of the open story (the definition's array; instances of one scene share these resources).
var _params: Array[StoryParam] = []
## Session values of node params: param key to value.
var _overrides: Dictionary = {}
## Authored values of node params (read from the first instance): param key to value.
var _authored: Dictionary = {}
## Unsaved .tres edits: resource path to {resource, originals (property to value on disk)}.
var _dirty: Dictionary = {}
## Live-only edits of resources that cannot be saved: resource instance id to {resource, originals}.
var _live_edits: Dictionary = {}


## Starts the session values of a newly opened story (or scenario); resource edits are kept.
func begin(params: Array[StoryParam]) -> void:
	_params = params
	_overrides.clear()
	_authored.clear()


## Forgets the open story's session values; resource edits are kept until saved or reverted.
func end() -> void:
	_params = []
	_overrides.clear()
	_authored.clear()


## Param index to session value, for widgets that show the session value instead of the live one.
func get_overrides() -> Dictionary:
	var by_index: Dictionary = {}
	for index: int in _params.size():
		var param: StoryParam = _params[index]
		if param != null and _overrides.has(param.get_key()):
			by_index[index] = _overrides[param.get_key()]
	return by_index


## Applies the session values to a new instance, before it enters the tree. The first instance's own
## values are remembered as the authored ones (for reset).
func apply_to(story: Node) -> void:
	for param: StoryParam in _params:
		if param == null or param.target_resource != null:
			continue
		var target: Object = param.resolve_target(story)
		if target == null:
			continue
		var param_key: StringName = param.get_key()
		if not _authored.has(param_key):
			_authored[param_key] = target.get(param.property)
		if _overrides.has(param_key):
			target.set(param.property, _overrides[param_key])


## Applies an edit of param `index` to the running `story`. Returns whether the story must replay for the
## edit to show (the param's apply_on_replay).
func set_value(story: Node, index: int, value: Variant) -> bool:
	var param: StoryParam = _get_param(index)
	if param == null:
		return false
	if param.target_resource != null:
		_edit_resource(param, value)
	else:
		_overrides[param.get_key()] = value
		if not param.apply_on_replay:
			var target: Object = param.resolve_target(story)
			if target != null:
				target.set(param.property, value)
	return param.apply_on_replay


## Puts param `index` back to its authored value (node params) or its value on disk (resource params).
## Returns whether the story must replay for it to show.
func reset(story: Node, index: int) -> bool:
	var param: StoryParam = _get_param(index)
	if param == null or not is_changed(index):
		return false
	if param.target_resource != null:
		_edit_resource(param, _get_original(param))
		return param.apply_on_replay
	var param_key: StringName = param.get_key()
	_overrides.erase(param_key)
	if _authored.has(param_key) and not param.apply_on_replay:
		var target: Object = param.resolve_target(story)
		if target != null:
			target.set(param.property, _authored[param_key])
	return param.apply_on_replay


## Resets every param of the open story (for "Authored values"; the caller replays).
func reset_all(story: Node) -> void:
	for index: int in _params.size():
		reset(story, index)


## Sets the params a preset names (param key to value) to its values; the caller replays.
func apply_preset(story: Node, preset: StoryPreset) -> void:
	for index: int in _params.size():
		var param: StoryParam = _params[index]
		if param != null and preset.has_value(param.get_key()):
			set_value(story, index, preset.get_value(param.get_key()))


## Every param's current value (param key to value), in the form StoryPreset.values takes.
func get_values(story: Node) -> Dictionary:
	var values: Dictionary = {}
	for param: StoryParam in _params:
		if param == null:
			continue
		var param_key: StringName = param.get_key()
		if _overrides.has(param_key):
			values[param_key] = _overrides[param_key]
			continue
		var target: Object = param.resolve_target(story)
		if target != null:
			values[param_key] = target.get(param.property)
	return values


## Whether param `index` differs from its authored (or saved) value in this session.
func is_changed(index: int) -> bool:
	var param: StoryParam = _get_param(index)
	if param == null:
		return false
	if param.target_resource == null:
		return _overrides.has(param.get_key())
	if param.is_saveable():
		return _is_prop_dirty(param.target_resource.resource_path, param.property)
	var live: Dictionary = _live_edits.get(param.target_resource.get_instance_id(), {})
	return live.has("originals") and live["originals"].has(param.property)


func has_unsaved() -> bool:
	return not _dirty.is_empty()


func get_dirty_paths() -> PackedStringArray:
	return PackedStringArray(_dirty.keys())


## One line per unsaved file: its path, then the edited property names.
func get_dirty_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for path: String in _dirty:
		var names: PackedStringArray = []
		for property: StringName in _dirty[path]["originals"]:
			names.append(String(property))
		lines.append("%s\n    %s" % [path, ", ".join(names)])
	return lines


## One entry per unsaved file: path and count (the number of edited properties).
func get_dirty_files() -> Array[Dictionary]:
	var files: Array[Dictionary] = []
	for path: String in _dirty:
		files.append({"path": path, "count": (_dirty[path]["originals"] as Dictionary).size()})
	return files


## Writes every unsaved .tres edit to disk. Returns each file path with its Error.
func save() -> Dictionary:
	var results: Dictionary = {}
	for path: String in _dirty.keys():
		var entry: Dictionary = _dirty[path]
		var properties: Array[StringName] = []
		properties.assign(entry["originals"].keys())
		var error: Error = TresPropertyWriter.write(entry["resource"], properties)
		results[path] = error
		if error == OK:
			_dirty.erase(path)
	dirty_changed.emit()
	return results


## Puts unsaved .tres edits and live-only resource edits back to their original values, so cached
## resources do not carry tuning nobody saved into the rest of the game.
func revert_all() -> void:
	var had_dirty: bool = not _dirty.is_empty()
	for entry: Dictionary in _dirty.values() + _live_edits.values():
		var resource: Resource = entry["resource"]
		var originals: Dictionary = entry["originals"]
		for property: StringName in originals:
			resource.set(property, originals[property])
	_dirty.clear()
	_live_edits.clear()
	if had_dirty:
		dirty_changed.emit()


## The value a resource param had before this session's edits.
func _get_original(param: StoryParam) -> Variant:
	var resource: Resource = param.target_resource
	if param.is_saveable():
		return _dirty[resource.resource_path]["originals"][param.property]
	return _live_edits[resource.get_instance_id()]["originals"][param.property]


func _get_param(index: int) -> StoryParam:
	return _params[index] if index >= 0 and index < _params.size() else null


func _edit_resource(param: StoryParam, value: Variant) -> void:
	var resource: Resource = param.target_resource
	var before: Variant = resource.get(param.property)
	resource.set(param.property, value)
	if not param.is_saveable():
		var live: Dictionary = _live_edits.get_or_add(resource.get_instance_id(), {"resource": resource, "originals": {}})
		var live_originals: Dictionary = live["originals"]
		if not live_originals.has(param.property):
			live_originals[param.property] = before
		var live_original: Variant = live_originals[param.property]
		if typeof(live_original) == typeof(value) and live_original == value:
			live_originals.erase(param.property)
			if live_originals.is_empty():
				_live_edits.erase(resource.get_instance_id())
		return
	var path: String = resource.resource_path
	var was_dirty: bool = _is_prop_dirty(path, param.property)
	var entry: Dictionary = _dirty.get(path, {"resource": resource, "originals": {}})
	var originals: Dictionary = entry["originals"]
	if not originals.has(param.property):
		originals[param.property] = before
	var original: Variant = originals[param.property]
	if typeof(original) != typeof(value) or original != value:
		_dirty[path] = entry
	else:
		originals.erase(param.property)
		if originals.is_empty():
			_dirty.erase(path)
	if was_dirty != _is_prop_dirty(path, param.property):
		dirty_changed.emit()


## Whether a property of a tracked file currently differs from disk (a tracked entry always does,
## because unchanged ones are removed as soon as they match again).
func _is_prop_dirty(path: String, property: StringName) -> bool:
	return _dirty.has(path) and _dirty[path]["originals"].has(property)
