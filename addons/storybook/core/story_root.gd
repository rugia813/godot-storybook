class_name StoryRoot
extends RefCounted
## Deprecated: kept so outside code that called it keeps working. Use StoryDefinition.find_in() and the
## definition's fields; the browser turns legacy roots into definitions when it loads them.

const LegacyStoryRoots = preload("res://addons/storybook/core/story_legacy_roots.gd")


static func get_definition(story: Node) -> StoryDefinition:
	return StoryDefinition.find_in(story)


static func is_story(node: Node) -> bool:
	return LegacyStoryRoots.ensure_definition(node) != null


static func get_params(story: Node) -> Array[StoryParam]:
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(story)
	return definition.params if definition != null else ([] as Array[StoryParam])


static func get_actions(story: Node) -> Array[StoryAction]:
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(story)
	return definition.actions if definition != null else ([] as Array[StoryAction])


static func get_duration(story: Node) -> float:
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(story)
	return definition.duration if definition != null else 0.0


static func get_description(story: Node) -> String:
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(story)
	return definition.description if definition != null else ""


static func get_title(story: Node) -> String:
	var definition: StoryDefinition = LegacyStoryRoots.ensure_definition(story)
	return definition.get_title() if definition != null else ""
