# Authoring stories

Open `res://addons/storybook/ui/story_host.tscn` and press F6 to run the browser.

1. Save a 2D, 3D, or UI scene as `res://stories/<group>/<name>.story.tscn`. Add a `StoryDefinition` node directly under its root. The scene keeps its own root and script.
2. Set any editable properties, action buttons, alternate scenarios, reference resolution, or 3D orbit camera on the definition.
3. Storybook refreshes the thumbnail each time you open the story and writes it to the Git-ignored `addons/storybook/.thumbnails/` folder in a writable project.

Set `storybook/stories_root` in `project.godot` to choose a different catalog folder.
