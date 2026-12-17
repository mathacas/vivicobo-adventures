# Debug Kit

A portable debug toolbox for Godot 4.7 pixel-art games: top menu bar and windows from a
catalog, screen guides and grid, layout tuning for every HUD piece, and the Ctrl+B bug reporter.
Design and rules: GPC World `docs/arquitetura.md`, rules 66 to 68 ("Maleta de debug").

The kit never knows the game. It cites only itself, the Design System (`UI*` classes,
`SavedGroup`) and four core files (`SavedSettings`, `FxConfig`, `ScreenFit`, `TimeFlow`). `arch_check`
enforces it (rule 66).

## What is inside

| File | What |
|---|---|
| `debug_kit.gd` | The `DebugKit` autoload (CanvasLayer). Debug builds only; in release it empties itself and only the layout loader stays. |
| `debug_window_entry.gd`, `debug_window_catalog.gd` | The window catalog (`data/debug/windows.tres`): `id`, `category`, `title`, `scene`, `order`, `header_variant`. |
| `layout/layout_tunable.gd` | `LayoutTunable`: a child node of a HUD piece. Exposes `anchor_point`, `anchor_offset`, `pad_*` of its target to the "HUD Layout" window. |
| `layout/hud_layout_store.gd` | `HudLayoutStore` (`DebugKit.layout`): owner of `data/debug/hud_layout.cfg` and of its `SavedSettings`. Factory = the scene values. |
| `bug_report/bug_report.gd` | `BugReport`: the report data (kind, title, text, assignee, image, scene, when, build). |
| `bug_report/bug_reporter.gd` | `BugReporter`: Ctrl+B, screenshot (the root viewport at the project's base resolution), opens the dialog, adds the context (commit, os, resolution, window, fps, scene + `register_context` from the game) and the log tail, hands the report to the sink, shows the result. The dialog contract is in its header. |
| `bug_report/outbox_sink.gd` | `OutboxSink`: the default sink, one folder per report: `user://bug_reports/<date_time_title>/` with `report.json`, `screenshot.png`, `log.txt` (made to be sent to the team). |
| `bug_report/bug_log_tail.gd` | `BugLogTail` (a `Logger`): the last 50 log lines for the report. |
| `bug_report/bug_report_dialog.tscn` | The dialog (built on `UIModal` + `UISketchPad`, from the Design System). |
| `guides/debug_guides.gd` | `DebugGuides` (`DebugKit.guides`): screen guides (center, sides, safe box), screen grid, the box / center lines of every `LayoutTunable` with guides on, and **flags** for guides the game draws itself (`register_flag(id, title)`, `flag(id)`, follow `changed`). Colour and opacity: `UIPalette.guide_hue` / `guide_opacity`. Per machine in `user://debug_kit.cfg` (ignored when a script runs with `-s`, so tests never see it). |
| `guides/guides_window.tscn` | The "Guides" window content (catalog id `guides`). The one place for every guide: on / off (legend), each guide, the game's flags, colour, opacity; Grid under it. |
| `layout/hud_layout_window.tscn` | The "HUD Layout" window content (catalog id `hud_layout`): the pieces' tree, Anchor, X / Y, padding, the piece's guides; `debug_saved()` = `DebugKit.layout.settings`. |
| `kit_nav.gd` | `DebugKit.nav`: Ctrl+Tab / pad View walks the open kit windows with the DS `UIFocusCursor`; hint bar with the device's prompts (the skin's Kenney icons, else key names). |
| `time/debug_time_bar.gd` | `DebugTimeBar` (`DebugKit.time`): pause / run, one physics tick, 0.25x / 0.5x / 1x / 2x, keys Ctrl+P and ".", `badge_text()`. Asks `TimeFlow` only, reason `&"debug"`. |

## Dependencies (copy these with the folder)

- Design System: `scripts/ui/components/` + `scenes/ui/components/` + `assets/ui/` (the skin), and `scripts/ui/saved_group.gd`.
- Core: `scripts/core/saved_settings.gd`, `scripts/core/fx_config.gd`, `scripts/core/screen_fit.gd`, `scripts/core/time_flow.gd`.
- Autoload: `DebugKit="*res://addons/gpc_debug_kit/debug_kit.gd"` (after `ScreenFit`).

## How to plug in

- **A debug window:** one entry in `data/debug/windows.tres`. The scene is only the content; the
  kit adds the window and the header. A content root with `debug_saved() -> SavedSettings`
  (or `SavedGroup`) gets Default / Revert / Save.
- **A HUD piece:** add a `LayoutTunable` child (`id`, `title`, `parent_id`). The target exposes
  the fields by name: `anchor_point` (0..8), `anchor_offset` (`Vector2i`), `pad_left`,
  `pad_right`, `pad_top`, `pad_bottom`. Missing fields are skipped. A piece whose values are
  saved by its own owner uses `stored = false`.
- **Where bug reports go:** any object with `submit(report) -> Dictionary` (`ok`, `id`,
  `message`, `folder` = "" or the folder to open) and `people() -> PackedStringArray` calls `DebugKit.register_sink(obj)`. With no
  sink the kit uses the outbox (`user://bug_reports/`). GPC World's board registers
  `GpcBug` (addon `gpc_master_tool`, editor only; Assign to = the git authors).
- **Context from the game:** `DebugKit.reporter.register_context(key, provider)` (provider() -> String,
  a method), called when a report is sent. GPC World: `Clock` (game_time) and `Party` (player).

## Game time: pause, one tick, speed

Everything goes through `TimeFlow` (`scripts/core/time_flow.gd`, GPC rules 44 and 70), the only
writer of the tree's pause, `Engine.time_scale` and `Engine.physics_ticks_per_second`. The kit
asks with the reason `&"debug"` and never writes those itself.

- **Pause = the tree's pause** (`TimeFlow.hold`). `Engine.time_scale = 0` is NOT a pause in Godot 4:
  physics keeps ticking with delta 0, and a game that moves by tick keeps moving. Pause reasons
  add up (a screen, a modal, the debug bar); the tree runs when none is left.
- **One tick** (`TimeFlow.step`): lets exactly one physics tick run, counted by the tree's
  `physics_frame`, then holds again. Only while the debug pause is the only one holding.
- **Speed** changes the physics ticks AND `time_scale` together (`ticks = round(60 x speed)`,
  `time_scale = ticks / 60`): every tick is still 1/60 of game time, only fewer or more arrive per
  real second. 0.25x is literally 15 ticks per second on screen.
- **What keeps running:** nodes with `process_mode = ALWAYS` (the kit's layer, the debug menu, the
  game's screens, the bug reporter and its modal) run while paused. Sound plays at normal speed
  (time_scale never touches audio). DS components count interface time on the real clock
  (`UIRealTime`, tweens with `ignore_time_scale`, GPC rule 71), so holding Save takes the same time
  at 0.25x. Dialogue typing, the HUD clock and world pointers follow game time on purpose.
- **Nothing is saved:** it always starts at 1x and free; the bar lets go of its reason when it
  leaves the tree.

## Per machine (not in git)

Open windows, their positions, guides and grid: `user://debug_kit.cfg`.

## Hidden project settings

| Setting | Default | What |
|---|---|---|
| `debug_kit/guides/line_width` | 0 (auto) | Guide line width in base px. Auto: about 2 screen px at 1080 lines, growing with the real screen (4K = 4 px), in whole base px (a small pixel-art base stays at 1, on the pixel grid). Not in the window. |

The game can also hand the Guides window its own switches and numbers: `DebugKit.guides.register_flag(id, title)` (guides it draws itself) and `register_number(id, title, min, max, getter, setter)` (a value it owns and saves, e.g. GPC World's safe zone).

## Keys

| Key | What |
|---|---|
| Ctrl+G | Guides on / off with the last settings (`DebugGuides.TOGGLE_KEY`). |
| Ctrl+B | Bug report (`BugReporter`). |
| Ctrl+Tab / pad View | Navigate the next open kit window with keys / gamepad (`kit_nav.gd`); Esc / B ends it. |
