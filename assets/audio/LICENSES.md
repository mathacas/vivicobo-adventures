# Audio licences

Every sound file in `assets/audio/`. Played by `scripts/audio/robot_audio.gd`.

## Credits required (show in the game credits)

- **Case Portman Audio** — "Cute & Cozy UI Audio" (free sample). Credit "Case Portman Audio" is REQUIRED.
- **Alex McCulloch (Pro Sensory)**: music "Chill (Loopable)". CC0, but the author asks: "please include my name in your project's credits".
- **Purrple Cat**: album "Cat Nap" (10 tracks), CC BY 4.0. Credit (TASL): "Music: Cat Nap by Purrple Cat (https://purrplecat.itch.io/cat-nap), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/)". Files unmodified.
- **Nihilore**: "Nihilore ogg loop collection" (51 tracks), CC BY 4.0. Credit (TASL): "Music by Nihilore (https://www.nihilore.com/), from the Nihilore ogg loop collection (https://nihilore.itch.io/nihilore-ogg-loop-collection), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/)". Files unmodified.

## Files

| Files | Source | Author | Licence | Notes |
|---|---|---|---|---|
| `ui/caseportman/Menu_Open.wav`, `Menu_Close.wav`, `Highlight.wav`, `Confirm.wav`, `Success.wav`, `Currency.wav` | "Cute & Cozy UI Audio Free Sample" (copied from `vivicos-golf/assets/audio/third_party/caseportman_cute_cozy_ui`) | Case Portman | Royalty-free, **attribution required** ("Case Portman Audio"); may be edited; no resale/redistribution as standalone sounds or as an asset pack | Unmodified. Tool wheel open/close/hover/pick, floor 100% (`Success`), floor waxed (`Currency`). |
| `sfx/kenney/impactSoft_medium_000..002.ogg`, `impactGeneric_light_000..002.ogg` | Kenney "Impact Sounds" (from `vivicos-golf/assets/kenney/impact_sounds`) | Kenney (kenney.nl) | CC0 1.0 (`sfx/kenney/Kenney_License.txt`) | Unmodified. Bump into furniture / pushable props hitting things. |
| `sfx/kenney/glass_002.ogg` | Kenney "Interface Sounds" (from `vivicos-golf/assets/kenney/interface_sounds`) | Kenney (kenney.nl) | CC0 1.0 | Unmodified. Tanks full at the water base. |
| `sfx/robot/motor_loop.wav` | Sonniss #GameAudioGDC 2024, bundle 1: InMotionAudio - Broken Hair Dryer, `OBJMisc_HairDryerOnOff04_InMotionAudio_BrokenHairDryer.wav` | InMotionAudio | Sonniss GDC bundle licence (below) | 2 s steady stretch (8.0 s in), band-limited 90 Hz–6.5 kHz, seamless loop. Vacuum motor. |
| `sfx/robot/mop_swish_01..04.wav` | Sonniss GDC 2024, bundle 2: Justsoundeffects - Water in Motion, `WATRMvmt_Soft Movement 01_JSE_WIM.wav` | Justsoundeffects | Sonniss GDC bundle licence | First 4 gestures sliced (onset detection), 1.4 s, fades, 120 Hz–5 kHz. Mop swish. |
| `sfx/robot/waxer_hum_loop.wav` | Sonniss GDC 2024, bundle 2: Jake Fielding - Fridge Hums, `MACHAppl_Water Cooler, Fridge, Electrical Appliance,_Jake Fielding_Fridge Hums_02.wav` | Jake Fielding | Sonniss GDC bundle licence | 3 s loop (38.6 s in), 50 Hz–3 kHz. Waxer hum. |
| `music/purrple_cat/01..10_*.mp3` (Cat Nap, Treat Time, Purr Box, Cat Nip Daze, Cardboard Box Adventure, Empty Food Bowl, Bird Watching, The Red Dot, Ball of Yarn, Wispy Whiskers) | Album "Cat Nap" (2019), free download from the artist's itch.io page https://purrplecat.itch.io/cat-nap (asset licence field: CC BY 4.0; same licence on https://purrplecat.bandcamp.com/album/cat-nap), checked 2026-12-17 | Purrple Cat | CC BY 4.0, **attribution required** (credit line above) | Unmodified MP3 (no converter on this machine). Rádio Purrple Cat. |
| `music/nihilore/*.ogg` (51 files, names = track titles in snake_case) | "Nihilore ogg loop collection", free download https://nihilore.itch.io/nihilore-ogg-loop-collection (asset licence field and description: CC BY 4.0), checked 2026-12-17 | Nihilore | CC BY 4.0, **attribution required** (credit line above) | Unmodified OGG. Rádio Synthwave (28 tracks); 21 intense ones parked since 2026-12-18 (`PARKED_TRACKS` in `scripts/audio/radio.gd`); two alternate edits kept on disk. |
| `music/chill_lofi_inspired.ogg` | OpenGameArt "Chill lofi inspired", https://opengameart.org/content/chill-lofi-inspired (file ChillLofi.ogg) | omfgdude | CC0 1.0 (checked on the page 2026-12-17) | Unmodified. Rádio Cozy. |
| `music/lofi_hip_hop_loop.ogg` | OpenGameArt "Lofi Hip Hop Loop", https://opengameart.org/content/lofi-hip-hop-loop (file LofiLoop_2.ogg) | omfgdude | CC0 1.0 (checked 2026-12-17) | Unmodified. Rádio Cozy (plays twice in a row). |
| `music/chill_loopable.mp3` | OpenGameArt "Chill (Loopable)", https://opengameart.org/content/chill-loopable (file chillloopable_0.mp3) | Pro Sensory (Alex McCulloch) | CC0 1.0 (checked 2026-12-17); credit requested: "Alex McCulloch" | Unmodified. Rádio Cozy (plays twice in a row). |
| `sfx/robot/bubble_pop_01..04.wav`, `paint_stick_01..03.wav`, `sonar_ping.wav`, `refill_loop.wav` (gentle pour: water bubbles + soft flow), `mower_loop.wav` (blade whir), `grass_snip_01..05.wav`, `vacuum_grit_01..06.wav`, `vacuum_grit_low_01..04.wav`, `rag_squeak_01..04.wav`, `hop_boing_01..03.wav`, `hop_land_01..03.wav`, `tank_empty.wav` (dry sputter + falling boop) | Synthesised (own work) | Vivicobô project | Own work | `tools/audio/build_robot_audio.gd` (sine chirps, filtered noise); no third-party material. |
| `ui/sfx/*.wav` (nav, tab, confirm, back, hold_loop, hold_done, locked, purchase, coin_tick, star_1..5, tada, gacha_shake, gacha_open, rarity_common/rare/epic/legendary, token) | Synthesised (own work) | Vivicobô project | Own work | `tools/audio/build_ui_audio.gd` (marimba/bell voices, filtered noise); no third-party material. Played via `scripts/audio/ui_sfx.gd`. |

All derived files: 44.1 kHz mono 16-bit, RMS-levelled, peak <= -1 dBFS, loops with an equal-power
crossfade seam and a `smpl` loop chunk. Rebuild: unzip the Sonniss files (the fizz is no longer used) listed above into a
folder, then `godot --headless --path . -s res://tools/audio/build_robot_audio.gd -- src=<folder>`.

## Sonniss #GameAudioGDC 2024 bundle

Licence (`License - GDC Game Audio.pdf` in the bundle zips; same terms already approved by the human
for vivicos-chibi, see `vivicos-chibi/assets/audio/LICENSES.md`): worldwide, non-exclusive,
royalty-free; unlimited personal and commercial projects; may be modified; NO attribution required.
Restrictions: do not resell or redistribute the sounds on their own (only inside the project), do not
claim authorship of the original recordings, and NO use for training or enhancing AI systems. Raw
source files are NOT kept in the project; only the derived files above.
