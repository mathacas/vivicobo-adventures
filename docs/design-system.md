# Vivicobô HD Design System

Menus, cards and the HUD of the game. In-game UI only: tool and debug windows use the GPC `ds_hd` kit
(`scripts/ui/ui_palette.gd` etc.), which stays untouched. Everything here is 1920x1080 screen px
(stretch `canvas_items`, `expand`). Code: `scripts/ui/hud/hud_style.gd` (tokens + Squircle),
`scripts/ui/ds/ds_molds.gd` (the molds), showcase `scenes/test/design_system.tscn`, test `tools/tests/ui_check.gd`.

Index: 1 Palette, 2 Typography, 3 Panel anatomy, 4 Molds, 5 Motion, 6 Input, 7 Checklist.

## 1. Palette (semantic tokens, `HudStyle`)

Never write a hex or `Color(...)` for UI outside `HudStyle`. Pick by role:

| Role | Token | Use |
|---|---|---|
| Brand / selection | `PURPLE` `#7a55ee` | selected row, active tab, cursor ring, values, fills |
| Brand deep | `PURPLE_DEEP` | titles on paper, badges, pressed |
| Brand tint | `LAVENDER` | soft highlight behind brand text |
| Surface | `PAPER` (white) → `PAPER_LOW` | card (white fading to PAPER_LOW at the bottom), unselected tab / parameter row |
| Track | `TRACK` | empty part of any bar |
| Text | `INK` / `INK_SOFT` | primary / secondary text; on a `PURPLE` surface text is `PAPER` |
| Scrim / chip | `NIGHT` | veils, hint pills, chips behind glyphs made for dark |
| Good / done | `MINT`, `MINT_SOFT` | success, "all owned" |
| Water / progress | `WATER` | tank, cleaning bars |
| Warm / missing | `PEACH` | missing item, warning |
| Safe margin | `SAFE` = 32 | distance from the screen edge |

A missing role becomes a new token in `HudStyle` before the feature. Swatches of the robot's own colours are
data (`RobotModel.body_options()`), not UI tokens.

## 2. Typography (from `ds_hd`, in `assets/skins/hd/fonts`)

- **Title:** Kanit ExtraBold Italic: `HudStyle.title(text, size, color)`. Card titles 26, tab pills 20, big labels 32.
- **Body:** Rubik variable, weight 500 normal / 600 secondary / 700 emphasis: `HudStyle.body(text, size, color, weight)`.
  Row text 27, parameter name 23–25, value 25–27, caption 18–20.
- Never pick a font or a raw size outside these two helpers. Long text clips with an ellipsis (`clip_text` +
  `OVERRUN_TRIM_ELLIPSIS`); a card never grows because of a string.
- Player-facing text is pt-BR.

## 3. Panel anatomy

Three levels, three weights; never skip or repeat a level, and the name above is not repeated below.

1. **Window**: the card (`DSMolds.card`): paper squircle, drop shadow, title line. One per screen area.
2. **Section**: a titled group inside the window (a tab's content, or "Ajustar · Bola 2"). Only when the window has 2+ groups.
3. **Subgroup**: dimmed caption text (`INK_SOFT`), no frame, no divider; only with 3+ controls.

Rules:
- **At most one frame level.** A row may be a rounded chip, but there is no frame around a frame.
- **Tabs are only for switching** content. Never a tab as a title; a tab strip shows a window of at most 5 tabs and scrolls with the selection.
- **Parameter rows are columns:** `name (expands) | value`; values right-aligned in one column, never glued to the label.
- **Fixed size.** A card has a fixed width and height; content changes never resize it (the list area has a fixed minimum height); nothing leaves the screen (`SAFE` margin). Rows are a fixed height with clipped labels.
- **One selection.** The selected row is a `PURPLE` chip with `PAPER` text, pops in with a back-ease scale (0.94 → 1).
- Worn / chosen state is a check icon at the far right of the row (`check`, Phosphor); the optional text in parentheses sits just to its left.

## 4. Molds (`scripts/ui/ds/ds_molds.gd`, class `DSMolds`)

Every UI request names its mold. All are shown, with their states, in `scenes/test/design_system.tscn`.

| Mold | Factory | States / notes |
|---|---|---|
| Card | `DSMolds.card(w, h)` | fixed size, paper, shadow |
| Tab strip | `DSMolds.tab_pill(text, on)` | active = `PURPLE` pill; the strip clips and windows |
| List row with ✓ | `DSMolds.list_row(text, {selected, worn, swatch, badge, suffix})` | selected / worn / special badge (`estrela4`) / colour dot |
| Parameter row | `DSMolds.param_row(name, value, selected)` | selected shows `◂ value ▸`; one value column |
| Colour swatch grid | `DSMolds.swatch_grid(colors, cursor, worn, cols, extra_first)` | cursor ring + check on the worn one; `extra_first` = "= same as" cell |
| Hint bar | `HintBar` | device-aware glyphs (KEYS / XBOX / PS), dark pill; entries are `[[glyphs], "label"]`, label is an action verb |
| Radial wheel | `ToolWheel` | product pick; owns its own input; not rebuilt per screen |
| Hold gauge | `DSMolds.hold_gauge()` | hold-to-confirm fill above the hint bar |
| Vivico Token icon | `DSMolds.token_icon(px)` | the gold coin (`assets/ui/icons/vivico_token.png`, cropped to the coin), never tinted; the currency everywhere (wallet, prices, payouts) is "Vivico Tokens" |
| Price tag | `DSMolds.price_tag(n, affordable, selected)` | token + number; faded when the wallet cannot pay |
| Menu button | `DSMolds.menu_button(text, selected, disabled, note)` | big Kanit row of the main / hub menus |
| Hold button | `DSMolds.HoldButton` | **irreversible actions** (buy, erase a save, finish a contract): hold accept, a ring fills, `confirmed` fires once; released early it drains. `active` while selected |
| Slider row / toggle | `DSMolds.slider_row(name, f, selected)`, `param_row` | options: volume bars (left / right = 5%), toggles show Ligada / Desligada |
| Save slot row | `DSMolds.slot_row(entry, selected)` | "Jogo N", date or "Vazio", progress % and Tokens |
| Shop row | `DSMolds.shop_row({icon, name, detail, state, price, note, selected})` | states buy / poor / owned / max / locked (padlock note); product icons are coloured art, untinted |
| Box card | `DSMolds.box_card(art, name, count, odds, price, affordable, selected, note)` | gacha box with its odds by rarity |
| Rarity chip | `DSMolds.rarity_chip(rarity, text)` | `HudStyle.RARITY` colours: comum / raro / épico / lendário |
| Chip | `DSMolds.chip(text, bg, ink)` | size P/M/G, modifiers, NOVO (MINT) |
| Locked note | `DSMolds.locked_note(text, tint)` | **padlock icon + the reason**; a locked thing always says what unlocks it ("sem Cera: não chega a 100%") |
| Contract row / task row | `DSMolds.contract_row(c, selected, is_new)`, `task_row({text, icon, required, lock})` | Contratos list and card; required vs bonus tag, padlock on the missing tool |
| Result row | `DSMolds.result_row(label, amount, kind, note)` | one ledger line: status glyph (gain ✓ / partial half circle / loss ✗), label, optional one-line note, amount column (number, then coin); ônus in the warning colour |
| Primary button | `DSMolds.primary_button(text, focused, w)` | the only filled-when-focused shape (lavender, PURPLE focused) |
| Focus ring | `DSMolds.focus_ring(pill)` | squircle outline, radius = element radius + RING_GAP + RING_W (concentric); follows the element |
| Robot glyph / half glyph | `DSMolds.RobotGlyph`, `DSMolds.HalfGlyph` | the Vivicobô icon on every contract row; the partial-room mark |
| Amount cell / cross | `DSMolds.amount_cell(amount, font, ink, signed)`, `DSMolds.cross(px, tint)` | right-aligned number then coin; the ✗ stroke icon |
| Wallet | `CoinCounter` | THE wallet of every screen (HUD, contracts, shop, results, hub, customizer): anchors itself top-right at SAFE; **number first, coin on the right edge**; the pill grows LEFT up to 5 digits (99999), past that the width stops and the text shrinks. Same rule for every token amount (`price_tag`, `amount_cell`, "+N" chip): number, then coin. "+N" chip pops under the pill (dip, back ease, drift, fade), pill squashes, number rolls up. In the HUD it shows only where cleaning pays. ui_check sweeps 1 / 5 / 7 digits |

Icons: Phosphor (MIT) in `assets/skins/hd/icons` and `assets/ui/icons`, white art tinted by `modulate`; prompt glyphs
(Kenney, CC0) in `assets/ui/prompts`, drawn for the dark hint pill (on white they need a dark chip).

## 4a. Focus on pills and buttons (human, 18/12/2026)
- A focused or hovered **pill** (chip, tag, tab pill) gets a **purple outline with a small gap** around it (`DSMolds.focus_ring(pill)`,
  RING_GAP / RING_W), never a purple fill: the fill reads as "selected" and hides which pill it is.
- Exception: a **primary button** (`DSMolds.primary_button`, e.g. "Aceitar contrato") is always a filled shape (lavender) and filled purple when focused.
- NOVO is a chip of the list rows only; a card shows the tag ("Cliente novo") with its hint as a balloon.

- **Concentric:** the ring's corner radius = the element's radius + RING_GAP + RING_W (pills stay pills, rounded tags stay tags).

## 4a-2. Locked things (human, 18/12/2026)
- A locked item (radial wheel, shop / Oficina row, customizer row, contract task) **keeps its own colours at `HudStyle.LOCKED_ALPHA` (~38%)**
  plus a small **padlock**; it stays readable on idle and on focus backgrounds. Radial wheel: the name / capacity / % become "···".
- Locked ≠ disabled-grey: never swap the item's colours for a flat grey. A reason is still shown where there is room (`locked_note`).

## 4a-3. Layout tokens
- `HudStyle.SAFE` (32) screen margin; `MENU_INSET` main-menu card inset; `TAB_TOP`; `PANEL_GAP` between two cards; `ROW_GAP`. A card has ONE fixed
  size across pages / tabs / content (pause 520x640, main menu 520x640, Contratos 780x760, Oficina fixed rows); content scrolls or clips.

## 4a-4. HUD (human, 18/12/2026)
- **Left: ONE objective panel** (`CleanHud.card`): "OBJETIVO · <contract>" + overall %, the contract's rules (`CleanHud.RULE_TEXT`, one line each, only
  the twists that change play), then a one-line summary of the room. **D-pad down (ROOMS) expands** the full list of what is left in the room by dirt kind;
  again, folds. **Top-right: the wallet only. Bottom-right: the radio.** Everything inside SAFE at 1280x720 and 1920x1080.

## 4b. Quality bar for every menu and screen (human, 18/12/2026)
Main menu, save select, Contratos, Loja, results, and whatever comes next:
- **Clear at a glance:** what you can and cannot do is visible at once (disabled rows are faded with a reason, locked things show a padlock + why), and the live button prompts are in the hint bar.
- **Animated, Disney feel:** the card rises stretched and settles, rows arrive one after another with overshoot, the selected row swells, a press squashes, leaving anticipates.
- **Results timing:** the lines arrive one by one, the totals count up, the stars pop in, and the screen WAITS for the player's confirm (confirm while it plays only skips to the end).
- **A sound for every action** (`UiSfx`): nav, tab, confirm, back, locked, purchase, hold ring, count ticks, star(i), tada, gacha. A missing cue goes to the audio session.
- **One input language:** navigation = a plain press; **irreversible = press-and-hold with a ring (`DSMolds.HoldButton`)**; a second confirm only where it matters (erasing a used slot asks, then needs the hold).
- Layout is checked by number at 1280x720 and 1920x1080 (`tools/tests/screens_check.gd`, `menu_check.gd`, `shop_check.gd`) and every screen has a print in `planos/prints/telas/`.

## 5. Motion

Disney principles everywhere the player looks (see CLAUDE.md): anticipation, ease in/out, overshoot and settle. Rows pop
with a back ease; cards slide with a spring; no linear tweens. A tool or test never animates.

## 6. Input

Menus run on `GameInput` actions only (keyboard, mouse where it makes sense, pad). D-pad / stick = move, ✕ = confirm,
◯ = back, L1/R1 = tabs, hold gestures (Triangle, L3+R3) show a hold gauge. A menu that pauses the game goes through
`TimeFlow.hold/release`. The hint bar always lists the live shortcuts, with icons, never text keys.

## 7. Checklist before it goes to the human

1. The request names its mold (or the mold is added here and to the showcase first).
2. Only tokens, helpers and molds; no hex, no raw fonts.
3. `bash tools/tests/smoke_rapido.sh` (it runs `ui_check`): everything inside the screen at 1280x720 and 1920x1080, fixed card size, value column aligned.
4. For the human: a small cropped print in `planos/prints/` (the AI checks by number, not by looking).
