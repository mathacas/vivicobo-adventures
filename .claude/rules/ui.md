---
paths:
  - "scripts/ui/**"
  - "scenes/test/design_system.tscn"
  - "assets/ui/**"
  - "tools/tests/ui_check.gd"
---

# UI: everything is born from the Design System

`docs/design-system.md` is the source. Read its index and only the section for your task. A new panel starts from
"Panel anatomy" (section 3).

## Always

- **Every UI request names its DS mold** (card, tab strip, list row, parameter row, colour swatch grid, hint bar,
  radial wheel, hold gauge). Missing a mold or rule? It goes into the DS doc, `DSMolds` and the showcase
  (`scenes/test/design_system.tscn`) in the same package, before the feature.
- **Colors only from `HudStyle` tokens.** No hex, no `Color(r, g, b)` literal in UI code (robot colours come from
  `RobotModel.body_options()`). A missing role becomes a new token first.
- **Text only through `HudStyle.title` / `HudStyle.body`** (Kanit titles, Rubik body). Long strings clip with an
  ellipsis; a card never resizes because of content.
- **Layout check before the human sees it:** the screen's molds fit inside the viewport (`SAFE` margin) at 1280x720
  and 1920x1080, card sizes are fixed, parameter values sit in one column, rows have one height. `tools/tests/ui_check.gd`
  runs in the smoke; extend it when you add a mold. The human should not find alignment errors.
- **One frame level at most; tabs only switch content; one selected row; check at the far right.**
- **Icons, not text, for controls and states:** Phosphor icons and Kenney prompt glyphs; no text glyphs like "✓" in
  a UI row. A new icon needs the human's ok to download.
- **Input:** `GameInput` actions only; the hint bar shows the live shortcuts for the device in use. A modal pauses via
  `TimeFlow.hold/release` and consumes its input.
- **Animation:** Disney principles (anticipation, ease, overshoot, settle); no linear tweens on what the player looks at.
- **Player-facing text is pt-BR;** everything written for the AI (code, comments, docs) is English.
- **Screenshots:** small and cropped, saved in `planos/prints/`; checks are by number where possible.
- **Quality bar for every menu and screen** (main menu, save select, Contratos, Loja, results; docs/design-system.md 4b):
  clear at a glance (what you can / cannot do, live button prompts); animated with the Disney feel; results lines arrive one by
  one, totals count up, stars pop, and the screen waits for the player's confirm; a UiSfx sound for every action; one input language
  (plain press = navigation, **hold with a ring = irreversible**: `DSMolds.HoldButton`; a second confirm where it matters); locked things
  show a padlock + the reason (`DSMolds.locked_note`). The currency is "Vivico Tokens" (`DSMolds.token_icon`), never "Brilhos".
- **Focus on pills / chips / tags = a purple outline with a gap (`DSMolds.focus_ring`), never a purple fill** (docs/design-system.md 4a);
  only a primary button (menu_button, "Aceitar contrato") is filled purple when focused.
- Do not edit managed GPC copies (`addons/gpc_*`, `tools/gpc/`).
