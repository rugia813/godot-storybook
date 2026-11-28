class_name StoryRoot
extends RefCounted
## Reads the shared story metadata from either root type, StoryScene (3D) or UIStoryScene (2D).


static func is_story(node: Node) -> bool:
	return node is StoryScene or node is UIStoryScene


static func get_params(story: Node) -> Array[StoryParam]:
	if story is StoryScene:
		return (story as StoryScene).params
	if story is UIStoryScene:
		return (story as UIStoryScene).params
	return []

static func get_actions(story: Node) -> Array[StoryAction]:
	if story is StoryScene:
		return (story as StoryScene).actions
	if story is UIStoryScene:
		return (story as UIStoryScene).actions
	return []

static func get_duration(story: Node) -> float:
	if story is StoryScene:
		return (story as StoryScene).duration
	if story is UIStoryScene:
		return (story as UIStoryScene).duration
	return 0.0


static func get_description(story: Node) -> String:
	if story is StoryScene:
		return (story as StoryScene).description
	if story is UIStoryScene:
		return (story as UIStoryScene).description
	return ""


static func get_title(story: Node) -> String:
	if story is StoryScene:
		return (story as StoryScene).get_title()
	if story is UIStoryScene:
		return (story as UIStoryScene).get_title()
	return ""
