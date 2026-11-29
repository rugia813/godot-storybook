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

See [Authoring stories](addons/storybook/README.md) to add your own scenes.
