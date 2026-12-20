@tool
class_name StoryPreset
extends Resource
## A named set of param values offered in the story browser's preset picker. Choosing it replays the story
## with these values; params it does not name keep their authored values.

## Name shown in the picker.
@export var name: String = ""
## Param key (StoryParam.get_key()) to value.
@export var values: Dictionary = {}


## Whether the preset sets the param with `param_key` (the key may be stored as a String or a StringName).
func has_value(param_key: StringName) -> bool:
	return values.has(param_key) or values.has(String(param_key))


## The value the preset sets for `param_key`.
func get_value(param_key: StringName) -> Variant:
	return values[param_key] if values.has(param_key) else values.get(String(param_key))
