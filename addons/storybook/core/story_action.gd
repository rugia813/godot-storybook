@tool
class_name StoryAction
extends Resource
## One button the story browser lists in its inspector. Pressing it calls a method on a node inside
## the story, so a story can offer "do the thing now" controls instead of hidden debug keys.
## A method that returns a String has the text shown below the buttons.

## Text on the button; empty uses the method name.
@export var label: String = ""
## Node to call, relative to the StoryScene root.
@export var target_node: NodePath = NodePath()
## Method called on the target.
@export var method: StringName = &""
## Arguments passed to the method.
@export var arguments: Array = []


func get_display_label() -> String:
	return label if not label.is_empty() else String(method).capitalize()


## Calls the method on the target inside `story_root`. Returns the method's result, or null when the
## target or the method is missing.
func invoke(story_root: Node) -> Variant:
	if story_root == null or target_node.is_empty():
		return null
	var target: Node = story_root.get_node_or_null(target_node)
	if target == null or not target.has_method(method):
		return null
	return target.callv(method, arguments)
