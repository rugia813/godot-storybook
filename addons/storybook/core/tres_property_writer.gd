class_name TresPropertyWriter
extends RefCounted
## Writes changed top-level properties of a .tres main resource by patching only their
## "key = value" lines in the [resource] section. Every other byte stays untouched, unlike a runtime
## ResourceSaver pass, which can drop uid= attributes from ext_resource lines.

const RESOURCE_HEADER: String = "[resource]"


## Patches the given properties of `resource` (current in-memory values) into its .tres file.
## `path` defaults to resource.resource_path. A value equal to the property default removes its line.
static func write(resource: Resource, properties: Array[StringName], path: String = "") -> Error:
	if path.is_empty():
		path = resource.resource_path
	if not path.ends_with(".tres") or path.contains("::"):
		return _fail(ERR_FILE_UNRECOGNIZED, "%s is not a .tres file" % path)
	var order: Dictionary = _storage_order(resource)
	for property: StringName in properties:
		if not order.has(property):
			return _fail(ERR_INVALID_PARAMETER, "%s has no stored property '%s'" % [resource.get_class(), property])
		var value: Variant = resource.get(property)
		if value is Object or value is Array or value is Dictionary:
			return _fail(ERR_INVALID_DATA, "'%s' holds a resource, array or dictionary; edit it in the editor" % property)
	var text: String = _read_text(path)
	if text.is_empty():
		return _fail(ERR_FILE_CANT_READ, "cannot read %s" % path)
	var lines: PackedStringArray = text.split("\n")
	if not lines[0].begins_with("[gd_resource"):
		return _fail(ERR_FILE_UNRECOGNIZED, "%s is not a text resource" % path)
	var header_line: int = -1
	var depth: int = 0
	var quoted: bool = false
	for i: int in range(1, lines.size()):
		if depth == 0 and not quoted and lines[i].strip_edges() == RESOURCE_HEADER:
			header_line = i
			break
		var state: Vector2i = _scan_value_line(lines[i], depth, quoted)
		depth = state.x
		quoted = state.y != 0
	if header_line < 0:
		return _fail(ERR_FILE_CORRUPT, "%s has no [resource] section" % path)
	var carriage: String = "\r" if lines[0].ends_with("\r") else ""
	for property: StringName in properties:
		_patch_property(lines, header_line, property, resource.get(property), _default_value(resource, property), order, carriage)
	return _write_text(path, "\n".join(lines))


## Where each stored property sits in the file: script first, then property-list order.
static func _storage_order(resource: Resource) -> Dictionary:
	var order: Dictionary = {&"script": 0}
	var index: int = 1
	for info: Dictionary in resource.get_property_list():
		var name: StringName = info["name"]
		if info["usage"] & PROPERTY_USAGE_STORAGE and not order.has(name):
			order[name] = index
			index += 1
	return order


static func _default_value(resource: Resource, property: StringName) -> Variant:
	var script: Script = resource.get_script() as Script
	if script != null:
		var scripted: Variant = script.get_property_default_value(property)
		if scripted != null:
			return scripted
	return ClassDB.class_get_property_default_value(resource.get_class(), property)


static func _patch_property(lines: PackedStringArray, header_line: int, property: StringName, value: Variant,
		default: Variant, order: Dictionary, carriage: String) -> void:
	var entries: Array[Dictionary] = _section_entries(lines, header_line)
	var existing: int = -1
	for i: int in entries.size():
		if entries[i]["key"] == String(property):
			existing = i
			break
	var is_default: bool = typeof(value) == typeof(default) and value == default
	if existing >= 0:
		var entry: Dictionary = entries[existing]
		var removed: int = entry["end"] - entry["start"]
		if is_default:
			_splice(lines, entry["start"], removed, PackedStringArray())
		else:
			_splice(lines, entry["start"], removed, PackedStringArray([_format_line(property, value, carriage)]))
		return
	if is_default:
		return
	# Insert after the last existing line that precedes this property in storage order.
	var insert_at: int = header_line + 1
	var best_rank: int = -1
	for entry: Dictionary in entries:
		var rank: int = order.get(StringName(entry["key"]), -1)
		if rank >= 0 and rank < order[property] and rank > best_rank:
			best_rank = rank
			insert_at = entry["end"]
	_splice(lines, insert_at, 0, PackedStringArray([_format_line(property, value, carriage)]))


## key/start/end (exclusive) of each "key = value" entry in the [resource] section, including the
## continuation lines of multi-line values.
static func _section_entries(lines: PackedStringArray, header_line: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var key_pattern: RegEx = RegEx.create_from_string("^([A-Za-z_][A-Za-z0-9_/]*) = ")
	var i: int = header_line + 1
	while i < lines.size() and not lines[i].begins_with("["):
		var found: RegExMatch = key_pattern.search(lines[i])
		if found != null:
			var end: int = i + 1
			var state: Vector2i = _scan_value_line(lines[i].substr(found.get_end()), 0, false)
			while end < lines.size() and state != Vector2i.ZERO:
				state = _scan_value_line(lines[end], state.x, state.y != 0)
				end += 1
			entries.append({"key": found.get_string(1), "start": i, "end": end})
			i = end
		else:
			i += 1
	return entries


## Tracks bracket depth and open strings across value lines. Comments end at the line break.
static func _scan_value_line(line: String, depth: int, quoted: bool) -> Vector2i:
	var escaped: bool = false
	for i: int in line.length():
		var character: String = line[i]
		if quoted:
			if escaped:
				escaped = false
			elif character == "\\":
				escaped = true
			elif character == "\"":
				quoted = false
		else:
			match character:
				";":
					break
				"\"":
					quoted = true
				"[", "(", "{":
					depth += 1
				"]", ")", "}":
					depth -= 1
	return Vector2i(depth, int(quoted))


static func _format_line(property: StringName, value: Variant, carriage: String) -> String:
	return "%s = %s%s" % [property, var_to_str(value), carriage]


static func _splice(lines: PackedStringArray, start: int, remove_count: int, insert: PackedStringArray) -> void:
	for _i: int in remove_count:
		lines.remove_at(start)
	for i: int in insert.size():
		lines.insert(start + i, insert[i])


static func _read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_buffer(file.get_length()).get_string_from_utf8()


static func _write_text(path: String, text: String) -> Error:
	var temp_path: String = "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return _fail(FileAccess.get_open_error(), "cannot write %s" % temp_path)
	var written: bool = file.store_buffer(text.to_utf8_buffer())
	file.close()
	if not written:
		DirAccess.remove_absolute(temp_path)
		return _fail(ERR_FILE_CANT_WRITE, "cannot write %s" % temp_path)
	var error: Error = DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		DirAccess.remove_absolute(temp_path)
		return _fail(error, "cannot replace %s" % path)
	return OK


static func _fail(error: Error, message: String) -> Error:
	push_error("TresPropertyWriter: " + message)
	return error
