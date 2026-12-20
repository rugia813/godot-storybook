# Authoring stories

Open `res://addons/storybook/ui/story_host.tscn` and press F6 to run the browser.

1. Save a 2D, 3D, or UI scene as `res://stories/<group>/<name>.story.tscn`. Add a `StoryDefinition` node directly under its root. The scene keeps its own root and script.
2. Set any editable properties, action buttons, alternate scenarios, reference resolution, or 3D orbit camera on the definition.
3. Storybook refreshes the thumbnail each time you open the story and writes it to the Git-ignored `addons/storybook/.thumbnails/` folder in a writable project.

Set `storybook/stories_root` in `project.godot` to choose a different catalog folder.

## What a story may do

- **Spawn into the current scene.** Game code often spawns bullets, debris and effects with `get_tree().current_scene.add_child(...)`. In the browser the current scene is the browser, so Storybook moves each such node, one frame later, into a `SpawnedNodes` container next to the story inside the preview, where it keeps its position, joins the story's 2D world and is freed on replay. To spawn in the right place from the first frame, add to `StoryRunner.spawn_parent_for(self)` instead: it returns that container inside the browser and `current_scene` everywhere else. Turn `catch_spawned_nodes` off on the definition to leave such nodes alone. Nodes added to `get_tree().root` (autoload-style singletons) are never touched.
- **Pause the game.** Pause, speed and mute use the engine-wide switches (`SceneTree.paused`, `Engine.time_scale`, the master bus); the toolbar follows a story that pauses the tree itself, and everything is restored when the browser closes.
- **Not change scenes.** `change_scene_to_*` replaces the browser itself.

Keyboard focus moves to the preview when a story opens, so arrow keys reach the story instead of the story list.

Older stories whose root is a `StoryScene` (3D) or `UIStoryScene` (Control) still work; the browser reads their settings into a `StoryDefinition` when it loads them.
