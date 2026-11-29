# Storybook for Godot

Storybook is a runnable catalog of small Godot scenes. Replay 2D and 3D gameplay setups, preview UI states, and adjust them live.

![screenshot](screenshot.png)

## Features

- Searchable, grouped catalog with thumbnails and a shortcut to the last story.
- 2D resolution presets, 3D orbit controls, and playback speed, pause, and replay.
- Live parameters, action buttons, and copyable issue reports.
- Save selected parameter edits to writable external `.tres` files in a local source project.

## Install

Tested with Godot 4.7. Copy `addons/storybook/` into your project's `addons/` folder. In Godot, open [`res://addons/storybook/ui/story_host.tscn`](addons/storybook/ui/story_host.tscn) and press **F6**.
or run cmd:
```
godot --path . "res://addons/storybook/ui/story_host.tscn"
```

See [Authoring stories](addons/storybook/README.md) to add your own scenes.
