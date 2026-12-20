# Authoring stories

Open `res://addons/storybook/ui/story_host.tscn` and press F6 to run the browser, or pass `-- --story <path or uid>` to open one story directly.

1. Save a 2D, 3D, or UI scene as `res://stories/<group>/<name>.story.tscn`. Add a `StoryDefinition` node directly under its root. The scene keeps its own root and script. The definition shows editor warnings for params, actions and presets that point at nothing.
2. Fill in the definition:
   - **Params**: values the inspector edits, on a node of the story (`target_node`, `property`) or on a resource (`target_resource`). The widget comes from the property's own type and hints (numbers, ranges, enums, flags, bool, text, vectors, rects, colours). Edits of a `.tres` file can be saved back to it; node edits last for the session and survive replays. Each changed row gets a reset button.
   - **Actions**: buttons that call a method on a node of the story. A returned String is shown under them.
   - **Presets**: named sets of param values (`StoryPreset`), offered in the preset picker; choosing one replays the story with them. Give the params presets use a `key`. "Copy values as preset" copies the current values in the form `values` takes.
   - **Scenarios**: other story scenes listed under this one catalog entry.
   - **Reference resolution** and **pixel perfect** for 2D and UI stories (below), and the **preview camera**.
3. Storybook refreshes the thumbnail each time you open the story and writes it to the Git-ignored `addons/storybook/.thumbnails/` folder in a writable project.

Set `storybook/stories_root` in `project.godot` to choose a different catalog folder.

## Editor plugin (optional)

Enable **Storybook** in Project Settings > Plugins. Nothing else in the addon needs it.

- **Project > Tools > Storybook: New Story…**, or **Create New > Story…** on a folder in the FileSystem dock: a title, a folder and a root type (Node2D, Control or Node3D) give a `.story.tscn` with a `StoryDefinition`, opened in the editor.
- **Storybook: Run Storybook** plays the browser. **Run Current Scene in Storybook**, or **Run in Storybook** on a `.story.tscn` in the FileSystem dock, plays it on that story.
- When the browser was started from the editor, Save makes the editor reload the `.tres` files it wrote, so the editor's copy can't later be saved over them.
- **Add as preset in editor** (in the browser's inspector, only when started from the editor) adds the current param values as a new preset of the story's `StoryDefinition`, as an undoable edit. Rename it there and save the scene.

## Presets, scenarios, galleries or separate stories?

- **Presets**: the same scene with different values ("low HP", "boss phase 2").
- **Scenarios**: different scenes under one catalog entry (variants that differ in structure).
- **A gallery** (`StoryGallery` with `StoryGalleryCell`s): several cases side by side in one view.
- **Separate story files**: unrelated subjects.

## 2D, UI and pixel art

The preview keeps a 2D or UI story at its design resolution, letterboxed: the definition's `reference_resolution`, or the size chosen in the view bar's resolution menu ("Project" is the project's window size).

**Pixel perfect** renders the story at exactly its design resolution and scales it up by a whole number with nearest filtering, so every pixel is the same size and sharp. A definition can force it on or off; otherwise the view bar's Pixel-perfect toggle decides, and it starts on when the project uses integer stretch or nearest texture filtering. A pixel-perfect story without a reference resolution uses the project's window size. If the window is too small for 1×, the preview shrinks smoothly, and the scale chip and the inspector say "downscaled".

**Preview camera**: `SCENE` uses the story's own camera. `PAN_2D` adds a pan-and-zoom camera (right or middle drag, wheel, F to refocus; whole zoom steps and whole-pixel positions when pixel-perfect), framed on `focus_point_2d` at `focus_zoom`. `ORBIT_3D` adds an orbit camera for 3D (right drag orbits, middle drag pans, wheel zooms, F refocuses), framed by the 3D focus fields.

## What a story may do

- **Spawn into the current scene.** Game code often spawns bullets, debris and effects with `get_tree().current_scene.add_child(...)`. In the browser the current scene is the browser, so Storybook moves each such node, one frame later, into a `SpawnedNodes` container next to the story inside the preview, where it keeps its position, joins the story's 2D world and is freed on replay. To spawn in the right place from the first frame, add to `StoryRunner.spawn_parent_for(self)` instead: it returns that container inside the browser and `current_scene` everywhere else. Turn `catch_spawned_nodes` off on the definition to leave such nodes alone. Nodes added to `get_tree().root` (autoload-style singletons) are never touched.
- **Pause the game.** Pause, speed and mute use the engine-wide switches (`SceneTree.paused`, `Engine.time_scale`, the master bus); the play button follows a story that pauses the tree itself, and everything is restored when the browser closes.
- **Not change scenes.** `change_scene_to_*` replaces the browser itself.

Keyboard focus moves to the preview when a story opens, so arrow keys reach the story instead of the story list.

## Browser keys

While the stage does not have focus (click outside it, or Tab away): Space plays and pauses, R replays, `[` and `]`
change speed, 1–9 pick a scenario, F refocuses the pan or orbit camera, `/` searches (Enter opens the first match,
Esc clears), S and I hide or show the story list and inspector, Enter on Home opens Continue. In the session report,
Ctrl+Enter adds the issue. With auto-replay off, a story with a `duration` pauses when it ends and offers Replay.
Below 1200 px wide the story list becomes an icon rail and the inspector a sheet over the stage.

Older stories whose root is a `StoryScene` (3D) or `UIStoryScene` (Control) still work; the browser reads their settings into a `StoryDefinition` when it loads them.
