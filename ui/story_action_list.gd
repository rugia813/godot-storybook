class_name StoryActionList
extends VBoxContainer
## One button per StoryAction. Reports presses through action_pressed; the host runs the action.

## A button was pressed; index is the action's position in the story's actions.
signal action_pressed(index: int)


## Rebuilds the buttons; the list hides itself when there are no actions.
func build(actions: Array[StoryAction]) -> void:
	clear()
	for index: int in actions.size():
		var button: Button = Button.new()
		button.text = actions[index].get_display_label()
		button.tooltip_text = "%s.%s()" % [actions[index].target_node, actions[index].method]
		button.pressed.connect(action_pressed.emit.bind(index))
		add_child(button)
	visible = not actions.is_empty()


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	visible = false
