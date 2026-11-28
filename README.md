# Storybook

A story browser for small, self-contained demo scenes ("stories"). Pick a story from the grouped list,
watch it play and replay, tweak its params live, and save `.tres` tuning back to disk.

Open it with `ui/story_host.tscn` (in this project: run `ui/storybook/storybook.tscn`, which
returns to the main menu on Back). Pass `-- --story <res:// or uid://>` to open one story directly.

## Dashboard and issue reports

Home shows clickable story thumbnails under collapsible folders. The dashboard and sidebar use
the same folder hierarchy, including nested folders. The Continue button opens the last story.

With a story open, select **Report**, enter feedback, and select **Add issue**. The report records
the story name and resource path, plus the selected scenario's path when applicable. Open other
stories and repeat as needed. At the end of the session, select **Report → Copy** from any story
or from Home to copy every submitted issue in order. Returning to the game menu ends the session.

## Writing a story

1. Create `<stories_root>/<group>/<name>.story.tscn`. The root is the `storybook/stories_root`
   project setting (default `res://stories`). Folders become groups; other `.tscn` files in the
   tree are treated as supporting scenes and are not listed.
2. Give the root node the `StoryScene` script. Set `duration` (0 = no auto-replay), a
   `description`, and the camera focus. The default orbit camera is used unless the story has its
   own current `Camera3D` (RMB orbit, MMB pan, wheel zoom, F refocus).
3. Keep it minimal: only what is needed to show the one thing, so it loads fast.
4. Add `StoryParam`s:
   - `target_node` + `property`: a node in the story. Edits are live and last for the session,
     re-applied on every replay. Never saved.
   - `target_resource` + `property`: an external `.tres`. Edits are live, and **Save** writes
     them back. Unsaved edits are reverted when the browser closes.
   - `apply_on_replay`: for values read only at start-up; a change replays the story.

   Widgets come from the target property's own hints (`@export_range`, enums). Supported: bool,
   int, float, enum, Vector2, Vector3, Color.
5. Capture a dashboard thumbnail for the story.

### Actions

`StoryScene.actions` (also on `UIStoryScene`) lists `StoryAction` resources, shown as buttons above the
params. Each one calls a method on a node in the story (`target_node`, `method`, `arguments`), so a
story offers "do it now" controls instead of hidden debug keys. A method that returns a `String` has the
text shown under the buttons (a report, a state dump); anything later and asynchronous belongs in the
story's own on-screen feed. Replay is the "reset".

### Capturing thumbnails

The capture tool opens each story through StoryHost and saves its default preview as a WebP.
Collections use their first scenario. Pass catalog scene paths after `--` to refresh individual
thumbnails, or omit them to capture the full catalog. Run with a graphical renderer and isolated
Godot user data because some previews exercise save and profile flows.

```powershell
$previousAppData = $env:APPDATA
$env:APPDATA = (New-Item -ItemType Directory -Force .tmp/storybook-capture-profile).FullName
try {
    godot --path . --resolution 1280x720 --max-fps 60 --script res://addons/storybook/tools/capture_thumbnails.gd -- res://stories/deck/deck_flip.story.tscn
} finally {
    $env:APPDATA = $previousAppData
}
```

Run a Godot editor import afterward. Each project owns its thumbnails alongside its story scenes.
For example, `stories/deck/deck_flip.story.tscn` uses `stories/deck/deck_flip.thumbnail.webp`.
When moving or renaming a story, move or rename its thumbnail with it.

## Saving

`TresPropertyWriter` patches only the `key = value` lines of the edited properties in the file's
`[resource]` section; every other byte stays as is (a runtime `ResourceSaver` pass can drop
`uid=` attributes). Values equal to the default are removed, as the editor does. Resource-typed,
array and dictionary values cannot be saved.

Save while the editor does not have the same resource open with unsaved changes, or the editor's
copy may overwrite the file later.

## UI stories

A story about 2D UI uses a root with the `UIStoryScene` script (a `Control`) instead of `StoryScene`.
Title, description, duration and params work the same; `reference_resolution` is its design resolution
(default 1920x1080) instead of the camera focus.

- The browser fills the root to the viewport, renders the 2D canvas at the design resolution and
  letterboxes it (aspect-correct, centred) in the view area. A toolbar menu, shown only for UI
  stories, overrides the resolution (720p, 1080p, 1440p, Steam Deck); the choice is remembered.
- Without a `Camera3D` of its own the story gets no 3D camera, so its input never reaches the orbit
  camera. Popups and dialogs open inside the story viewport.
- Intended flow is "scripted, then free": build the scenario in `_ready` (replay runs it again), then
  mouse and keyboard reach the UI normally. If the story hosts a game system that grabs the mouse or
  listens to global input, it must switch that off itself.

### Galleries

Use the `scenarios` array of a UI story to offer several interactive setups under one catalog entry.
Add each setup as a supporting `.tscn` with its own UI story root, description, and params. The
Scenario picker opens the first setup by default and starts a fresh setup on each switch.

A UI story that shows one component in several states uses `gallery/story_gallery.tscn`: a scrollable,
wrapping, dark-backed flow (children added to its root land in the flow). Each state is a
`gallery/story_gallery_cell.tscn` with a `caption`, an optional `note` and the content as its children.
Everything is authored as nodes in the story scene; a few reusable driver scripts configured through
exports (and `Timer` nodes for loops) are all the scripting a story needs.
