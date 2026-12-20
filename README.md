# Storybook for Godot

A browser for small scenes from your Godot project. Each "story" shows one thing in one state: a menu with a low battery,
a turret firing at a given rate, an enemy's attack. You open it, replay it, change its values while it runs, and save
the values you like back to your `.tres` files.

![Opening a story, picking a preset and changing a value while it runs](docs/images/tour.gif)

- Browse your stories by folder, with thumbnails.
- Edit params live. Node values last for the session; `.tres` values can be saved to disk.
- Buttons that call a method in the story ("Fire now", "Take damage").
- Presets (named sets of values) and scenarios (several scenes under one entry).
- Pixel-perfect preview for pixel art, and pan or orbit cameras.
- A session report: write down what's wrong with each story as you go, then copy it all as Markdown.

It runs as a normal scene of your game, so stories have your autoloads, input map and project settings.

## Install

1. Copy `addons/storybook/` into your project's `addons/` folder.
2. Open `res://addons/storybook/ui/story_host.tscn` and press F6, or run:
   ```
   godot --path . res://addons/storybook/ui/story_host.tscn
   ```
3. Optional: enable **Storybook** in Project Settings > Plugins for New Story… and Run in Storybook in the editor.

Tested with Godot 4.8.

## Make a story

Save a scene as `res://stories/<folder>/<name>.story.tscn` and add a `StoryDefinition` node directly under its root.
That's all it takes to show up in the browser. Add params, actions and presets to the definition when you need them.

The [guide](docs/guide.md) covers everything else: params, presets, scenarios, pixel art, cameras, saving, the
report, keyboard shortcuts and the editor plugin.

## License

MIT, see [LICENSE](LICENSE).
