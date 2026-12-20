extends GridContainer
## One button per StoryAction, two to a row (one full-width button when there is a single action). Reports
## presses through action_pressed; the host runs the action.

## A button was pressed; index is the action's position in the story's actions.
signal action_pressed(index: int)


## Rebuilds the buttons; the list hides itself when there are no actions.
func build(actions: Array[StoryAction]) -> void:
	clear()
	for index: int in actions.size():
		var action: StoryAction = actions[index]
		if action == null:
			continue
		var button: Button = Button.new()
		button.text = action.get_display_label()
		button.tooltip_text = "%s.%s()" % [action.target_node, action.method]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size.y = 30
		button.pressed.connect(action_pressed.emit.bind(index))
		add_child(button)
	columns = 1 if get_child_count() < 2 else 2
	visible = get_child_count() > 0


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	visible = false
