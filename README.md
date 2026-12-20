# Storybook for Godot

Storybook is a runnable catalog of small Godot scenes. Replay 2D and 3D gameplay setups, preview UI states, and adjust them live.

![screenshot](screenshot.png)

## Features

display a collection of isolated minimal scenes to showcase what a thing look like in each states.
- adjusting params and see update in real time, then save back to the connected param resource file.
- action button to trigger a function.
- report system, write down what's wrong in a story, export the full notes when the test session ends, each comment is linked to the viewing story.

## Install

Tested with Godot 4.7. Copy `addons/storybook/` into your project's `addons/` folder. In Godot, open [`res://addons/storybook/ui/story_host.tscn`](addons/storybook/ui/story_host.tscn) and press **F6**.
or run cmd:
```
godot --path . "res://addons/storybook/ui/story_host.tscn"
```

Optionally, enable **Storybook** in Project Settings > Plugins. It adds "New Story…" and "Run in Storybook" to the editor, and keeps the editor's copy of a `.tres` in step when the browser saves it. The browser works the same without it.

See [Authoring stories](addons/storybook/README.md) to add your own scenes.

## Running stories from your own tools

`StoryRunner` (`addons/storybook/core/story_runner.gd`) loads and runs stories in a SubViewport you give it, with no browser UI. Put the viewport and the runner under a node that is the tree's current scene, as the browser does, so stories that spawn into the current scene get their nodes caught into the preview. `addons/storybook/tools/capture_thumbnails.gd` is an example.

## Developing the addon

Tests live in `tests/`, outside the addon, and run headless:
```
godot --headless --path . -s res://tests/run_all.gd
```
`tests/tools/shoot.gd` saves a screenshot of the browser on one story (needs a graphical renderer).
