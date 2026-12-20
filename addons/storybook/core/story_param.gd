@tool
class_name StoryParam
extends Resource
## One value the story browser can edit. Targets either a node inside the story (relative to the
## StoryScene root) or an external resource. The widget type and its range come from the target's
## own property hints.

## Name shown next to the widget; empty uses the property name.
@export var label: String = ""
## Name presets use for this param. Empty uses "<target_node>:<property>" (or "<resource path>:<property>"),
## so set one for params that presets refer to.
@export var key: StringName = &""
## Node to edit, relative to the StoryScene root. Ignored when target_resource is set.
@export var target_node: NodePath = NodePath()
## Resource to edit instead of a node. Only external .tres files can be saved back to disk.
@export var target_resource: Resource
## Property on the target to edit.
@export var property: StringName = &""
## A change replays the story instead of being applied live (for values read once at start-up).
@export var apply_on_replay: bool = false


## The object this param edits, or null when the node is missing or freed.
func resolve_target(story_root: Node) -> Object:
	if target_resource != null:
		return target_resource
	if story_root == null or target_node.is_empty():
		return null
	return story_root.get_node_or_null(target_node)


## Whether the value can be written to a .tres file (an external resource, not a sub-resource).
func is_saveable() -> bool:
	if target_resource == null:
		return false
	var path: String = target_resource.resource_path
	return path.ends_with(".tres") and not path.contains("::")


## The name presets and the browser's session values use for this param.
func get_key() -> StringName:
	if not key.is_empty():
		return key
	if target_resource != null:
		return StringName("%s:%s" % [target_resource.resource_path, property])
	return StringName("%s:%s" % [target_node, property])


## What is wrong with this param in the scene under `story_root`, or "".
func describe_problem(story_root: Node) -> String:
	if property.is_empty():
		return "no property set."
	if target_resource == null and story_root.get_node_or_null(target_node) == null:
		return "no node at '%s'." % target_node
	var target: Object = resolve_target(story_root)
	if target != null and get_property_info(target).is_empty():
		return "%s has no property '%s'." % [target.get_class(), property]
	return ""


func get_display_label() -> String:
	return label if not label.is_empty() else String(property).capitalize()


## The target's property_list entry for the edited property, or an empty dictionary.
func get_property_info(target: Object) -> Dictionary:
	if target == null:
		return {}
	for info: Dictionary in target.get_property_list():
		if info["name"] == property:
			return info
	return {}
