class_name StoryRoot
extends RefCounted
## Reads a story definition or the metadata on a legacy story root.


static func get_definition(story: Node) -> StoryDefinition:
	if story == null:
		return null
	for child: Node in story.get_children():
		if child is StoryDefinition:
			return child
	return null


static func is_story(node: Node) -> bool:
	return node is StoryScene or node is UIStoryScene or get_definition(node) != null


static func get_params(story: Node) -> Array[StoryParam]:
	if story is StoryScene:
		return (story as StoryScene).params
	if story is UIStoryScene:
		return (story as UIStoryScene).params
	var definition: StoryDefinition = get_definition(story)
	if definition != null:
		return definition.params
	return []

static func get_actions(story: Node) -> Array[StoryAction]:
	if story is StoryScene:
		return (story as StoryScene).actions
	if story is UIStoryScene:
		return (story as UIStoryScene).actions
	var definition: StoryDefinition = get_definition(story)
	if definition != null:
		return definition.actions
	return []

static func get_duration(story: Node) -> float:
	if story is StoryScene:
		return (story as StoryScene).duration
	if story is UIStoryScene:
		return (story as UIStoryScene).duration
	var definition: StoryDefinition = get_definition(story)
	return definition.duration if definition != null else 0.0


static func get_description(story: Node) -> String:
	if story is StoryScene:
		return (story as StoryScene).description
	if story is UIStoryScene:
		return (story as UIStoryScene).description
	var definition: StoryDefinition = get_definition(story)
	return definition.description if definition != null else ""


static func get_title(story: Node) -> String:
	if story is StoryScene:
		return (story as StoryScene).get_title()
	if story is UIStoryScene:
		return (story as UIStoryScene).get_title()
	var definition: StoryDefinition = get_definition(story)
	if definition == null:
		return ""
	if not definition.title.is_empty():
		return definition.title
	return story.scene_file_path.get_file().trim_suffix(".tscn").trim_suffix(".story").capitalize()
