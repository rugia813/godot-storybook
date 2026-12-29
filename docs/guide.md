# Storybook guide

How to set Storybook up in a project, write stories, and use the browser.

- [Setup](#setup)
- [Your first story](#your-first-story)
- [StoryDefinition fields](#storydefinition-fields)
- [Params](#params)
- [Actions](#actions)
- [Presets](#presets)
- [Scenarios, galleries or separate stories](#scenarios-galleries-or-separate-stories)
- [2D, UI and pixel art](#2d-ui-and-pixel-art)
- [Preview cameras](#preview-cameras)
- [The browser](#the-browser)
- [Saving values to files](#saving-values-to-files)
- [Session report](#session-report)
- [What a story may do](#what-a-story-may-do)
- [Running stories from your own tools](#running-stories-from-your-own-tools)
- [Troubleshooting](#troubleshooting)
- [Working on the addon](#working-on-the-addon)

## Setup

Copy `addons/storybook/` into your project's `addons/` folder. Nothing else is required: no autoload, no project
setting, no plugin.

Stories live under `res://stories/` by default. To use another folder, add this to `project.godot`:

```
[storybook]
stories_root="res://my_stories"
```

Open the browser by running `res://addons/storybook/ui/story_host.tscn` (open it and press F6), or from a terminal:

```
godot --path . res://addons/storybook/ui/story_host.tscn
godot --path . res://addons/storybook/ui/story_host.tscn -- --story res://stories/ui/battery.story.tscn
```

`--story` opens one story directly; it takes a `res://` path or a `uid://`.

The browser is a normal scene of your game, not an editor tool. Stories run with your autoloads, input map, physics
layers and project settings, the same as in the game.

### The editor plugin (optional)

Enable **Storybook** in Project Settings > Plugins. It adds:

- **Project > Tools > Storybook: New Story…**, and **Create New > Story…** on a folder in the FileSystem dock. Give a
  title, a folder and a root type (Node2D, Control or Node3D) and it writes a `.story.tscn` with a `StoryDefinition`,
  then opens it.
- **Storybook: Run Storybook** and **Storybook: Run Current Scene in Storybook** in Project > Tools, and **Run in
  Storybook** on a `.story.tscn` in the FileSystem dock.
- While the browser runs from the editor: Save makes the editor reload the `.tres` files it wrote, and **Add as preset
  in editor** adds a preset to the story's definition.

The browser works the same without it.

### Files it writes

- `user://storybook.cfg`: browser settings (last story, auto-replay, resolution, pixel-perfect, inspector open or
  closed) and what it learned about stories (titles, type, scenario and preset counts).
- `res://addons/storybook/.thumbnails/`: a picture of each story, taken when you open it, for the cards on Home. The
  addon's `.gitignore` keeps it out of git. In an exported game `res://` is read-only, so thumbnails aren't saved
  (a warning is printed).

## Your first story

1. Make a scene for the thing you want to look at. It can be any scene: a Node2D level piece, a Control screen, a
   Node3D model. Usually you instance the real game scene inside it and set it up the way you want to see it.
2. Save it as `res://stories/<folder>/<name>.story.tscn`. The `.story.tscn` ending is what the browser looks for; the
   folder becomes a group in the story list.
3. Add a `StoryDefinition` node directly under the scene's root. The root keeps its own type and script.
4. Run the browser. The story is in the list under its folder.

Fill in the definition's **Title** (or leave it empty to use the file name) and **Description** (shown at the top
of the inspector). Then add params, actions and presets as you need them.

The example `stories/gameplay/pixel_turret.story.tscn` uses most features: four params, an action, two presets,
pixel-perfect at 320 × 180 and the pan camera.

## StoryDefinition fields

| Field | What it does |
|---|---|
| Title | Name in the list and the top bar. Empty uses the file name ("pixel_turret" becomes "Pixel Turret"). |
| Description | Text at the top of the inspector. |
| Duration | Seconds the story runs. With Auto on it replays at the end; with Auto off it pauses and offers Replay. 0 runs forever. |
| Params | Values the inspector edits. See [Params](#params). |
| Actions | Buttons in the inspector. See [Actions](#actions). |
| Presets | Named sets of param values. See [Presets](#presets). |
| Scenarios | Other story scenes shown under this entry, as tabs. See [Scenarios](#scenarios-galleries-or-separate-stories). |
| Reference resolution | Design size of a 2D or UI story. 0 × 0 fills the stage. |
| Pixel perfect | Inherit (the view bar's toggle decides), On or Off. |
| Catch spawned nodes | Keeps nodes the story adds to the current scene inside the preview. See [What a story may do](#what-a-story-may-do). |
| Preview camera | Scene (the story's own), Pan 2D or Orbit 3D, with focus fields for where it starts. See [Preview cameras](#preview-cameras). |

The definition shows editor warnings for params, actions and presets that point at nothing.

## Params

![A story with params, one of them changed](images/story.png)

A param is one value the inspector can edit. Add a `StoryParam` to the definition's Params and set:

- **Target node** (a path from the story's root, `.` for the root itself) and **Property**, to edit a node; or
- **Target resource** and **Property**, to edit a resource such as `enemy_stats.tres`.
- **Label**: the name in the inspector. Empty uses the property name.
- **Key**: the name presets use. Set it on any param a preset should change.
- **Apply on replay**: for values the story only reads once at start. A change replays the story instead of setting
  the property on the running one.

The widget comes from the property's own type and export hints:

| Property | Widget |
|---|---|
| `int`, `float` with `@export_range` | Slider and number field, with the range's unit (`suffix:px/s`) |
| `int`, `float` | Number field |
| `bool` | On/off toggle |
| `@export_enum` (int or String) | Dropdown |
| `@export_flags` | One checkbox per flag |
| `String`, `StringName` | Text field (`@export_multiline` gives a text box) |
| `Vector2/3/4`, `Rect2` and their `i` versions | One number field per component |
| `Color` | Colour swatch and hex field |

Anything else is shown read-only.

**Node params** last while the story is open. They survive replays, and go back to the authored values when you
open another story.

**Resource params** edit the resource itself, so every scene using it sees the change. A resource saved as its own
`.tres` file gets a `.tres` tag in the inspector and can be saved back to disk (see
[Saving values to files](#saving-values-to-files)). A sub-resource inside a scene is edited for the session only.
Unsaved changes are put back when the browser closes.

A changed param gets an amber dot and a reset button. Reset goes back to the authored value (for a `.tres`, the value
on disk). **Reset all** resets every param.

## Actions

An action is a button that calls a method in the story, so you don't need hidden debug keys. Add a `StoryAction` to
the definition's Actions and set **Target node**, **Method**, and optional **Arguments** and **Label**.

If the method returns a String, it's shown under the buttons:

```gdscript
func take_hit() -> String:
	health -= 10
	return "Health: %d" % health
```

## Presets

A preset is a named set of param values, like "Low HP" or "Boss phase 2". Picking one in the inspector replays the
story with those values. Params the preset doesn't name keep their authored values.

Add a `StoryPreset` to the definition's Presets, give it a **Name**, and fill **Values** with param keys and values:

```
{ &"fire_interval": 0.1, &"bullet_speed": 240.0 }
```

The keys are the params' **Key** fields, so set a key on each param a preset uses.

You don't have to type values by hand. Tune the params in the browser, then use the inspector's **…** menu:

- **Copy values as preset** copies the current values in the form Values takes. Paste them into the preset.
- **Add as preset in editor** (only when the browser runs from the editor with the plugin on) adds a new preset to
  the story's definition. Rename it in the editor and save the scene.

After picking a preset, editing any param shows an "edited" tag next to the preset's name.

## Scenarios, galleries or separate stories

- **Presets**: the same scene with different values.
- **Scenarios**: different scenes under one entry in the list. Make a story scene whose definition lists the other
  story scenes in **Scenarios**. The browser shows them as tabs above the stage (keys 1–9) and runs the first one.
  Each scenario is a full story with its own definition.
- **A gallery**: several cases side by side in one view, good for UI states. Instance
  `res://addons/storybook/gallery/story_gallery.tscn` in a UI story and add `StoryGalleryCell` children, each with a
  **Caption**, an optional **Note** and the control to show as its child. A `StoryGalleryHeader` (a Label) starts a
  new titled row. Cells flow left to right and wrap.
- **Separate stories**: unrelated things.

## 2D, UI and pixel art

A 2D or UI story with a **Reference resolution** is shown at that size, scaled to fit the stage with its proportions
kept. The view bar's **Resolution** menu overrides it for every story: "Story" uses each story's own, "Project" uses
the project's window size, and there are common sizes (1280 × 720 to 2560 × 1440, Steam Deck).

The chip next to it shows the scale: green for a whole number (2×), grey for a fraction (1.19×), amber with
"downscaled" when the stage is smaller than the story. A downscaled story also gets a note in the inspector.

**Pixel perfect** renders the story at exactly its design size and scales it up by a whole number with nearest
filtering, so every pixel is the same size and sharp. A definition can set it On or Off; with Inherit the view bar's
Pixel-perfect button decides. The button starts on when the project uses integer stretch or nearest texture
filtering. When the story sets it, the button shows a lock. A pixel-perfect story with no reference resolution uses
the project's window size. If the stage is too small for 1×, the story shrinks smoothly and is marked downscaled.

3D stories always fill the stage.

## Preview cameras

Set **Preview camera** on the definition:

- **Scene**: the story's own camera, or none.
- **Pan 2D**: right or middle drag pans, the wheel zooms, F goes back to the start view. It starts at **Focus point
  2D** and **Focus zoom**. When pixel-perfect, zoom moves in whole steps and the camera stays on whole pixels.
- **Orbit 3D**: right drag orbits, middle drag pans, the wheel zooms, F goes back. It starts at **Focus point**,
  **Focus distance**, **Focus pitch** and **Focus yaw**.

The view bar shows which camera a story uses and its controls.

## The browser

![Home](images/home.png)

**Home** shows every story as a card with a thumbnail, grouped by folder, and a Continue card for the story you had
open last (Enter opens it). Thumbnails appear after a story has been opened once.

**The story list** on the left shows each story's type (2D, UI, 3D), its scenario count, and an amber dot while it
has unsaved `.tres` changes. Type and counts are filled in once you've opened the story. Search filters by title
and folder name; Enter opens the first match, Esc clears.

**Above the stage**: the breadcrumb and the inspector toggle, then the view bar (scenario tabs or the camera,
resolution, scale, pixel-perfect).

**Under the stage**, the transport: Replay, Play/Pause, the timeline (a dashed line when the story has no duration),
the time, speed (¼×, ½×, 1×), **Auto** (replay at the end of the duration) and sound. Sound starts
muted; to start with sound on, turn off **Storybook > Start Muted** in Project Settings (listed while the editor plugin
is enabled), or write it in `project.godot`:

```ini
[storybook]

start_muted=false
```

Pause, speed and mute use the engine's own switches (`SceneTree.paused`, `Engine.time_scale`, the master bus). If a
story pauses the tree itself, the play button follows. Everything is set back when the browser closes.

**The inspector** on the right: title and description, the preset picker, params, actions and their output, and a
save bar while there are unsaved files.

When you open a story, keyboard focus goes to the stage, so the story gets its own keys (arrows, space, anything in
your input map). Click outside the stage or press Tab to give the keys to the browser:

| Key | Does |
|---|---|
| Space | Play / pause |
| R | Replay |
| `[` `]` | Slower / faster |
| 1–9 | Pick a scenario |
| F | Reset the pan or orbit camera |
| `/` | Search |
| S | Hide or show the story list |
| I | Hide or show the inspector |
| Enter | On Home: open the Continue story |

Below 1200 pixels wide, the story list becomes a column of icons and the inspector opens over the stage.

The Exit button (top left) leaves the browser. If you run the browser as its own scene it quits; if your game
instances `story_host.tscn`, connect its `exit_requested` signal to decide what happens.

## Saving values to files

![Save bar](images/save-bar.png)

When a param edits a `.tres` file, the change is live but not saved. A save bar appears at the bottom of the
inspector with the files and how many values changed in each:

- **Save** writes only the changed properties into each file. The rest of the file, including comments and uids,
  stays as it is.
- **Revert** puts every unsaved value back.

If the browser runs from the editor with the plugin on, the editor reloads the saved files. Without the plugin, close
those files in the editor before saving, or the editor may later save its old copy over yours.

## Session report

![Session report](images/report.png)

The report is for writing down problems while you go through stories. Open it from **Session report** at the bottom
of the story list. Type what's wrong and press **Add issue** (or Ctrl+Enter); the issue records the story and the
scenario on the stage. Each issue has **Open story** to go back to it.

**Copy as Markdown** copies every issue with its story's file path, ready to paste into a bug tracker or a chat.

The report is kept in memory only. Copy it before you close the browser.

## What a story may do

- **Spawn into the current scene.** Game code often does `get_tree().current_scene.add_child(bullet)`. In the browser
  the current scene is the browser, so Storybook moves each such node, one frame later, next to the story inside
  the preview, where it keeps its position and is freed on replay. To spawn in the right place from the first
  frame, add to `StoryRunner.spawn_parent_for(self)` instead: inside the browser it returns the story's container,
  and in the game it returns `current_scene`. Turn **Catch spawned nodes** off on the definition to leave such
  nodes alone. Nodes added to `get_tree().root` are never touched.
- **Pause the tree.** The browser follows it (see [The browser](#the-browser)).
- **Use autoloads.** They are the real ones, shared with the browser. Reset any state they keep if replays need a
  clean start.
- **Not change scenes.** `change_scene_to_file()` replaces the browser itself.

## Running stories from your own tools

`StoryRunner` (`addons/storybook/core/story_runner.gd`) loads and runs stories in a `SubViewport` you give it,
without the browser UI:

```gdscript
var runner := StoryRunner.new()
add_child(runner)
runner.setup($SubViewport)
runner.story_started.connect(func(story, definition, first_run): print("running ", runner.get_title()))
runner.open("res://stories/gameplay/pixel_turret.story.tscn")
```

It loads in the background, handles scenarios, replay, the duration timer and auto-replay, and frees what each run
leaves behind. Put the runner and the viewport under the tree's current scene, as the browser does, so spawned
nodes are caught.

To refresh every thumbnail at once (needs a window, not `--headless`):

```
godot --path . -s res://addons/storybook/tools/capture_thumbnails.gd
godot --path . -s res://addons/storybook/tools/capture_thumbnails.gd -- res://stories/gameplay/pixel_turret.story.tscn
```

## Troubleshooting

| Problem | Fix |
|---|---|
| "This scene isn't a story yet" | Add a `StoryDefinition` directly under the scene's root (not deeper). |
| A story is missing from the list | The file must end in `.story.tscn` and be under the stories root. Files added while the browser runs show up when you go to Home. |
| A param shows "(not editable)" | Its property type has no widget (see the table in [Params](#params)). |
| A param shows "no property" or "target not found" | Check Target node and Property; the definition's editor warnings say which one is wrong. |
| A preset changes nothing | The param needs a **Key**, and the preset's Values must use that key. |
| Save failed | The file is read-only or locked. The save bar shows the error per file; Retry after fixing it. |
| Keys go to the browser instead of the story | Click the stage to give it focus. |
| Keys go to the story instead of the browser | Click outside the stage or press Tab. |
| No thumbnail on a card | Open the story once, or run `capture_thumbnails.gd`. |

## Working on the addon

Tests are in `tests/`, outside the addon, and run headless:

```
godot --headless --path . -s res://tests/run_all.gd
```

`tests/tools/shoot.gd` saves a screenshot of the browser on one story, and needs a window. The UI mockups and their
spec are in `docs/ui-redesign/`.
