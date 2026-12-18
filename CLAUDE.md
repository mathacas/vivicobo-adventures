# Vivicobô Adventures

Fourth game of the GPC Guild (after GPC World, Vivicos Golf, Cabritinho). Godot 4.7, GDScript.

## Project facts

- **Pitch:** cozy cleaning game. You are Vivicobô, a tiny Roomba-like robot vacuum (he IS a robot, never a person turned into one). Vacuum is always on; hold MOP to wet and scrub stains, spending water from a tank refilled at a water station; the wet floor dries over time. Later: Metroidvania-lite house where dirt types gate rooms (oil needs degreaser, etc.), Zelda-like bottles/tanks, upgrades (rubber wheels for carpet, solar charge in sunbeams). Design and open decisions (pt-BR): `planos/decisoes.md`.
- **Art:** PBR floors (CC0, ambientCG + Poly Haven, 1K JPG, `assets/textures/floors/<id>/{albedo,normal,rough,ao}.jpg`, list in `CREDITS.md` there). HD, 1920x1080, stretch `canvas_items` / `expand`. Forward+, Jolt. Robot is a plain cylinder for now (eyes like Vivico's later, Blender model later).
- **Boot:** `scenes/levels/test_room.tscn` (main scene): gallery of all 15 floors, 5 x 3 patches of 2 x 2 m, built in code by `scripts/level/test_room.gd` (add a floor = one line in `FLOORS`).
- **Cleaning system:** `scripts/floor/floor_patch.gd` (`FloorPatch`, group `floor_patch`): per-patch mask Image RGBAF (R dust, G stain, B time when wetted, -1000 = never), uploaded only when brushed. `assets/shaders/floor_clean.gdshader` blends dust/stain/wet over any PBR set in WORLD space; wetness is computed in the shader from `now` (drying costs nothing on CPU) with hand-filtered gather (no stair steps). Clock = `FloorPatch.clock()`; `clean()`/`sample()` take `now` explicitly for tests.
- **Look (art direction in `planos/decisoes.md`):** cozy diorama on a purple stage (`test_room.gd` `_build_environment`): golden low sun through back-wall windows + volumetric shafts, lavender ambient, SDFGI + SSIL, SSR + interior ReflectionProbe (wet floor reflects the room), AgX, IsoCamera tilt-shift DOF. Wet changes the material by `porosity` (darken/saturate, mirror film that leaves high spots first). Grass: `scripts/floor/grass_field.gd` + `assets/shaders/grass_blades.gdshader` (from Vivicos Golf; world-up normals on every card; height = patch mask A, the robot mows it).
- **Animation feel (the human asked for it everywhere):** every animation follows the Disney principles: anticipation, ease in/out, overshoot and settle, follow-through, squash and stretch. No linear `move_toward` tweens for anything the player looks at. Examples: `Robot._glance_curve` (visor eyes), `Robot._animate_body` (spring lean/roll/squash on a visual pivot `_body`, collision never moves). Visor = LED pixel screen `assets/shaders/visor_eyes.gdshader` (4x7 rounded eyes, cartoon blink, scanning bars when the scanner is on). Reusable materials in `assets/materials/` (plastico_brilhante, plastico_macio, vidro + `assets/shaders/glass_cover.gdshader`).
- **Dirt and items (Metroidvania gates):** `scripts/floor/dirt_kinds.gd` (`DirtKinds`: poeira, mancha, oleo, grama -> items needed; pt-BR names). `FloorPatch.stain_kind` (`&"oleo"` needs `Robot.items.desengordurante`). Scanner: `scripts/robot/robot_scanner.gd` (`RobotScanner`, SCAN = F / pad X; cone sample -> `scanned(result)`; VFX `assets/shaders/scan_pulse.gdshader`, green = all owned, coral = missing) -> `CleanHud.show_scan()` (`scripts/ui/hud/scan_card.gd`, "?" per missing item). Robot body: lathe-rounded shell, front visor folding over the top edge, back water gauge (`assets/shaders/water_gauge.gdshader`), skins `Robot.SKINS` (V / R3).
- **Code map:** `scripts/robot/robot.gd` (`Robot`: camera-relative steering with Roomba-like turning, clean-floor speed bonus, slide on wet floor, `speed_mult` per floor, water tank + group `water_station`; `forced_input`/`forced_mop` for tests), `scripts/camera/iso_camera.gd` (fixed 45° yaw, low-FOV perspective, C toggles orthographic, Q/E + wheel zoom), `scripts/ui/hud/clean_hud.gd` (water, room %, floor under robot), `scripts/core/game_input.gd` (actions registered in code).
- **Screenshots:** `tools/gen/render_room.gd` (`bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_room.gd -- dir=<abs folder>`), prints in `planos/prints/`.
- **Reuse:** Kanit/Rubik fonts and HD skin come from the GPC Tools `ds_hd` package. Vivicos Golf / Cabritinho code may be reused with the human's ok; never copy GPC World game code or art.
- **GPC tools** (`addons/gpc_*`, `tools/gpc/`) come from GPC-Guild/gpc-tools via the GPC Toolkit, pinned in `gpc_tools.lock.json` (1.8.1: `master_tool`, `debug_kit`, `qa`, `ds_hd`, `ai_team`). Do not edit managed copies here; `tools/gpc/toolkit.sh verify` (in the smoke) fails if one changed.
- **Autoloads:** `DebugKit`, `GpcBug` (tools). Game autoloads go through architecture first.
- **Player-facing text:** pt-BR for now.


**Language (configurable):** the human's language is pt-BR. Talk to the human in it (short, organized); chats reply in it. Everything written FOR the AI is in English: CLAUDE.md, `.claude/agents`, `.claude/rules`, `docs/`, code, comments, logs, commits, tool UI. In the human's language: what the human reads and decides (conversation, reports, plans, decisions, checklists) and player/end-user-facing text.

## AI team (one fixed chat per area)

Each role (except coordination, which is the main chat) has a definition in `.claude/agents/<name>.md` (model, effort, area rules). Coordination calls it as a subagent (`Agent` with `subagent_type: "<name>"`) or uses the file as a briefing when opening a session.

**Direction**
- 🧠 **Coordination**: receives requests, splits them among the chats, keeps two chats from touching the same file at once, and does commit and push (only with the human's ok).
- 🎬 **Producer** (`producer`): keeps the human's pending DECISIONS in `planos/decisoes.md`.
- 📋 **Backlog** (`backlog`): maintains the TASKS (`.gpc/tasks`, GPC Tasks dock of the `gpc_master_tool` addon).

**Production** (delete what you do not use)
- 🎨 **Art** (`arte`), ✨ **UI/UX** (`ui`), 🔮 **VFX** (`vfx`), 🏗️ **Level design** (`level`), 🎵 **Audio** (`audio`).
- 🏛️ **Architecture** (`arquitetura`): defines the architecture (`docs/arquitetura.md` (to be written when the first real system lands)). Designs beforehand every new system and **every interaction of a new kind between systems**. Reviews code only when the task touches the framework or creates a new pattern.
- 💻 **Code** (`codigo`): implements following the architecture. If the change starts a larger system or links two systems in a new way, it hands back to architecture (via coordination).

**Quality**
- 🐞 **QA** (`qa`): tests and approves before it reaches the human; maintains the tests.
- ⚡ **Optimization** (`otimizacao`): performance, organization and the economy rules.

Flow: an idea that is not for now → backlog. An open decision → producer. Code: implements → tests → commit. In the report, code writes an "arquitetura:" line with what it created that is new or "nada novo".

## Tests

**Day to day:** `bash tools/tests/smoke_rapido.sh` (~20 s). **Before commit (milestone):** `bash tools/tests/smoke_rapido.sh` (no separate battery yet). The last line says `N REGRESSÕES NOVAS`: only the new ones matter (old failures stay in a list of known ones).

## Credit economy

What costs most is **waking a big chat** (each message rereads the whole history). So:
- **Batches:** coordination groups small requests and sends one package per chat.
- **Parallel:** at most 2 or 3 chats working at the same time.
- **Tests:** whoever changes runs only the minimum test. The full battery runs once per milestone.
- **Messages:** a chat only sends a message when it finishes or is blocked. No "ok, received".
- **Screenshots for the AI:** small and cropped (reading an image costs per pixel). Better: the test checks by number.
- **One owner per file:** tasks on the same files go to the SAME chat, in sequence.
- **Small coordination:** a 1–3 command thing coordination does alone.
- **On-demand chats:** only an area that has a task has an active chat.
- **Read little:** grep and excerpts instead of opening a huge file; show only the end of the output (`tail`).
- **Short report:** max ~6 lines: what changed, test, what is missing.
- **Models:** routine (backlog, producer) on a cheaper model; architecture on a strong model with high effort.

## Chat renewal

Renew when the conversation was already summarized once, passed 2–3 hours, or is about to change subject:
1. Finish what it is doing.
2. Write a short summary in `.gpc/internal/handoff/<name>.md` (role, decisions, files, pending, what is uncommitted).
3. Tell coordination: "ready to renew". Coordination archives it and, when a task shows up, opens a new chat that reads the handoff.

## Git

- Commit and push only when the human approves.
- **Atomic commits:** one commit per logical change, which compiles and passes the tests on its own.
