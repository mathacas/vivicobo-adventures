# Architecture notes

Short design notes, written before a new system or a new kind of interaction between systems lands.
Code is the source of truth; these say why things are split the way they are.

## Scrub, rugs and the dryer (prototype, 2026-12-18)

Spec (pt-BR): `planos/decisoes.md`, "Rodada 18/12/2026: modelagem e tapetes". Prototype to feel the
mechanic: every number is a const at the top of its file.

### Scrub (SQUARE, `GameInput.SCRUB`)
- **Owner:** `Robot` reads the action and sets `scrubbing` (like `mopping` / `mowing`); free, no tank,
  except with Sabão equipped (spends the soap tank at `SCRUB_SOAP_USE` x the mop rate and lays soap).
- **Visual:** `RobotSideBrushes` (`scripts/robot/side_brushes.gd`), a child of the robot's visual pivot
  `_body`: two white side-brush discs on springs (wind-up dip, overshoot, settle), spin eases up and
  coasts down. It also owns where the discs are (`disc_points()`, world space), folding them in when a
  wall is right ahead (short rays), so the brush never pokes through a wall.
- **Floor:** `FloorPatch.scrub(p, radius, vacuum, power, now, product, soap)` at each disc point. One
  new method, no new mask channel: stronger stain lift (`SCRUB_STAIN` x, more when the floor is wet
  with the right product), and it brushes the unreachable band (`_unreach`) inside the disc, because the
  disc physically sticks out past the round body (corners, wall edges). Those texels never count in the
  % (same rule as `REACH_SPILL`).
- **Robot speed** x `SCRUB_SPEED` while held.

### Rug (`Rug`, `scripts/floor/rug.gd`)
- A prop with its **own mask**, not a `FloorPatch` variant: its states (dirt, soap, foam, soak) do not
  map to the floor's channels (B is a wet *time* that dries by itself; a soaked rug only dries with the
  dryer). Mask Image RGBA8: R dirt, G soap, B foam, A soak. Shader `assets/shaders/rug.gdshader`
  (fabric pattern, soap dots, fluffy foam displaced up on a subdivided top, darker when soaked).
- **Shape:** rectangle (runner) or round, `RUG_H` thick; rotation around Y allowed (mask in rug-local XZ).
- **Gate:** a `StaticBody3D` slab on physics layer `Rug.LAYER` (6). The robot collides with that layer (bumps the edge)
  unless it owns the hop upgrade `Robot.items.suspensao` ("Módulo de pulo", ON by default). With it the robot
  auto-hops (`Robot._auto_hop`, rug just ahead while moving) and
  drives through the slab and its visual pivot `_body` springs up by `RUG_H` (climb bounce).
  The level's reach map (`TestRoom._clear_unreachable_dirt`) sees the slab, so the floor under a rug
  is unreachable: no dirt counts there, no stain is placed there.
- **Group** `rug`; `Rug.at(tree, p)` finds the rug under a point. Not in the HUD room % yet (follow-up).
- **Cycle** (calls from `Robot`, all take `now`-free amounts so tests drive them):
  `add_soap` (MOP with Sabão, and scrub with Sabão) -> `scrub` turns soap into foam (`FOAM_GAIN`) ->
  `rinse` (MOP with Água) removes foam, and foam takes dirt with it (`FOAM_CARRY`), soaking the rug ->
  `dry` (Secador) lowers soak. Done = dirt, soap and foam gone and dry: sparkles + `completed`.
- **Soaked rug** -> `Robot`: slower (`RUG_WET_SLOW`) and wet wheels (`wet_load`) that leave two
  fading wheel tracks on the floor (`FloorPatch.wet_trace`) for `RUG_TRACK_M` metres.
- Foam bubbles reuse `Robot.bubbles` (`SoapBubbles`) while foam is being made.

### Secador (dryer, 6th product)
- `DirtKinds.PRODUCTS[&"secador"]`, no tank (`has_tank` false, not a liquid). `Robot.drying` = MOP held
  with it. Dries in front of the robot: `FloorPatch.dry(p, radius, amount, now)` (pushes the wet time
  back, shrinks puddles) and `Rug.dry`. Later: blows leaves.
- VFX `DryerFX` (`scripts/robot/dryer_fx.gd`, `assets/shaders/dryer_air.gdshader`): a warm air cone
  that refracts the screen (heat shimmer), springs out with an overshoot when it starts.
- Audio: `RobotAudio` synthesises a soft blower loop (filtered noise, no file) on the muffled bus and a
  quiet brush swish while scrubbing.

### Control rule, hop and wax polish (round 2)
- (Superseded by round 3 below.) CIRCLE/R2 cleans with the selected tool; SQUARE was "Esfregar" (any
  tool), required only for rug foam and wax polish. `DirtKinds.result()` carries `"scrub"` from
  `KINDS[kind].scrub`, so the scan card shows the square row (`polir`, `tapete`).
- CROSS (`GameInput.ACTION`, pad A / key J; C is the radio) = action. With nothing to use it is the hop:
  `Robot.hop()` (needs `items.suspensao`), a very low crouch/stretch/tumble/land-squash on `_body` only
  (`_tick_hop`, collision never moves). The same hop climbs rugs.
- Wax is two steps in one Image (`FloorPatch`, `FORMAT_RG8`): R = applied (CIRCLE with Cera, milky
  semi-opaque with brush strokes in the shader), G = polished (SQUARE with Cera, only where R exists:
  `G = max(G, min(k, R))`). `wax_fraction()` / `polish_fraction()`; completion (`waxed`, sparkles) only
  on polish. HUD row `__wax` shows "Encerar" and "Polir" sub-bars.

### SQUARE = each tool's second action (round 3, overrides "always Esfregar")
- Table `DirtKinds.ACTIONS[product] = [circle verb, square verb]` (pt-BR; "" = none). Read by the tool
  wheel callout (`ToolWheel._draw_callout`: a bubble out from the pointed slice, SQUARE left, CIRCLE right), the hint bar (`HintBar.product`, set by `CleanHud`)
  and the scan card (`result.scrub` is now the SQUARE verb the dirt needs, "" = none; `KINDS.scrub`
  names the product: tapete -> Sabão "Esfregar", polir -> Cera "Polir").
- `Robot.square` (SCRUB held) splits by product into `suctioning` (Água), `scrubbing` (Sabão, side
  brushes, required on rugs), `polishing` (Cera, side brushes, wax G channel), `blowing` (Cortador),
  `scraping` (Thinner, stub). Secador has no second action.
- Aspirar: `Robot._suck` = `FloorPatch.clean` (vacuum only) over `SUCTION_R` at `SUCTION_RATE` plus
  full strength near the body; `SuctionFX` (`scripts/robot/suction_fx.gd`, MultiMesh motes) spawns
  motes only on real dust (sampled before it is lifted) and spirals them in (ease-in, stretch).
  It also PULLS: `GardenLeaves` reverses the blower push in a 50° front cone (leaves gather at the mouth);
  `SuctionTow` (`scripts/robot/suction_tow.gd`, `robot.tow`, ticked in the physics step) grabs up to 2 light
  `physics_prop` bodies (mass <= 0.15) lying almost against the body on ANY side; each is drawn straight in and
  held tight at that contact point (its real hull extent, `_extent`) in the robot's local frame: its velocity
  tracks the spot plus a capped pull back (walls drag it, never a teleport, nothing winds up or is flung);
  never below its resting height; works on rugs too. Leaves that reach the body cling around it
  (`GardenLeaves._cling`) and ride along until release. Release = they
  stop dead where they are. `Robot._push_props` skips towed bodies; drive speed x0.88 while towing.
- Soprador: `BlowerFX` (`scripts/robot/blower_fx.gd`, reuses `assets/shaders/air_swirl.gdshader`, swirl -1): smoky air
  swirl turning OUT, radius REACH = the push radius, pulsing with each puff; `gust()`/`falloff()` = push. Leaves:
  `GardenLeaves.attach(level)` (`scripts/level/garden_leaves.gd`, hooked in `house.gd`): kinematic
  MultiMesh leaves on the Horta soil, pushed by `robot.blower_fx.gust()` while `robot.blowing`,
  plus a test drain that collects them (`collected`). The blower does not move dust.

### Suds, rinse and wax look (round 4)
- `assets/shaders/suds.gdshaderinc`: shared puffy suds (cellular blob noise, analytic gradient, crease
  AO), used by `rug.gdshader` (foam, with vertex lift) and `floor_clean.gdshader` (floor soap trail).
- Floor suds: `FloorPatch.add_foam / rinse_foam / foam_at / foam_total`, own R8 mask at `FOAM_PX`, made on
  first use, `has_foam` gates the shader. `Robot`: soapy scrub lays it (`FLOOR_FOAM_RATE`), the Água mop
  rinses it (`FLOOR_RINSE_RATE`, radius past the body). Not counted in the clean %.
- Rug rinse: `Rug.rinse` is full strength across the disc (`RINSE_RIM`), snaps small foam/soap to 0 and
  returns the foam removed; `Robot.rinsing_foam` drives the feedback (bubbles, fizz, speech).
  Scanner stages: `espuma` ("Enxaguar (Água)") and `tapete_molhado` ("Secar (Secador)").
- Wax mask is now `FORMAT_RGBAF`: R applied, G polished, B `clock()` of the last polish. The shader
  twinkles stars only for ~1.4 s after a polish (age = now - B); soft brush falloff + noisy filtered edge.
- Rug look: wet (soap or soak) = darker, more saturated, matte; sitting soap bubbles with random life
  cycles; the sonar ring is drawn in the rug shader too (Robot sonar globals).

### Aspirar budget, soap strain, carried wax, dryer (round 5)
- Aspirar no longer runs `FloorPatch.clean` over the wide disc (27.7 ms/frame). `FloorPatch.suck(p, r_in,
  r_out, blocks, amount)` lifts dust at `SUCTION_BLOCKS` random soft 5x5 stamps per frame and returns where
  real dust was lifted; `SuctionFX` (pool of `dust_wisp.gdshader` billboards, thinner-fume technique)
  spawns capped wisps there and swirls them in. Cost: ~0.9 ms/frame (`tools/tests/perf_aspirar.gd`).
- Esfregar speed: `Robot._soap_ahead()` (floor suds / rug soap+foam just past its own suds) blends
  `SCRUB_SPEED` -> `SCRUB_SPEED_BARE`; `scrub_strain` also drives the motor labouring (RobotAudio).
  Ensaboar lays a thin capped suds film (`add_foam(..., cap)`).
- Carried wax: `Robot.wax_carry` fills on polished wax, runs out over `WAX_CARRY_M` of bare wood,
  `FloorPatch.smear_polish` (G only, < 0.5: cosmetic, never progress).
- Secador: whole footprint, small soft rim; floor `dry(..., phase)` does one texel of each 2x2 per frame
  (4x amount). `Rug._brush(..., allow_done)`: water and the dryer still act on a finished rug.
- Aspirar look (replaces the wisps): `assets/shaders/air_swirl.gdshader`, a reusable floor swirl
  (soft smoky log-spiral arms on a flat plane of side 2 * r_out; `swirl` +1 inward / -1 outward,
  `fade`, `dust`, `inner`, `arms`, `twist`, `speed`, `strength`). `SuctionFX` springs its `fade`.
- Hop chain: `Robot.hop()` within `HOP_CHAIN_S` of the last landing adds `HOP_BOOST_STEP` speed
  (cap `HOP_BOOST_MAX` 0.09), eased away after; `_airborne()` skips all floor/rug cleaning.
- Wheel callout: rows stacked (circle, then square), fixed width; pads show a face-button diamond
  (`_draw_face_diamond`, PS shape or Xbox letter in the filled dot), keyboard shows the key glyph.
- Rugs start grimy (dirt >= 0.35) and the shader covers the pattern almost fully until rinsed.
- Soap economy: Sabão + square probes soap just ahead (`Robot._soap_at`); over existing soap it only
  works it into foam (no tank, works empty); new soap is paid in proportion to the bare part.
  `Robot.soap_carry` (like `wax_carry`) spreads soap into small gaps for free, fading over `SOAP_CARRY_M`.
  Floor suds over a spot with nothing to clean pop away (`FloorPatch._foam_evap`, a row band per frame).
- Aspirar cleaning is now `FloorPatch.suck(p, r_in, r_out, amount, phase)`: one texel of each 3x3 per
  frame (phase cycles), smooth radial falloff, no random stamps (even finish).
- Secador: `Robot._dry_r` grows while standing still up to `DRY_GROW_MAX` x RADIUS with a softer rim
  (`dry(..., rim)` on floor and rug), resets when moving. `DryerHeat` (one OmniLight, shadows off, and
  no decal plane: a plane on a rug z-fought) + `RobotModel.set_vent_heat` (has_method guard). DryerHeat runs
  its own _physics_process from `Robot.drying`, so heat always decays when drying stops by any path.
- Wax drag: the deposit equals the eased carried wax (1 at the wax edge -> 0), a continuous ramp.
- Rug foam: a white base layer under the puffs where foam is thick (full cover), fake SSS (backlight,
  wrapped emission, blue-ish creases, rim), tiny round iridescent glints.

### The floor-FX rule (every effect lying on the floor)
Rugs are RUG_H (0.022 m) slabs with foam puffs on top, so a flat effect at floor height is covered where
it spans a rug. Every floor-hugging effect (Aspirar / blower swirl, dryer halo, sonar / scan, soap
bubbles, any new one) MUST:
1. Place itself at `Rug.surface_y_at(tree, p)` (+ a few mm): the floor under p, or the rug top.
2. Draw with the depth lift: `#include "res://assets/shaders/floor_fx.gdshaderinc"`, `render_mode ...
   skip_vertex_transform`, and `FLOOR_FX_VERTEX` in vertex() (billboards: `VERTEX = floor_fx_lift(view_pos,
   PROJECTION_MATRIX)`). It slides vertices toward the camera by FLOOR_FX_LIFT (0.045 m) along their own
   view ray: same pixels, nearer depth, so rug edges and foam never cut it; the robot still covers it.
Applied: SuctionFX (air_swirl), SoapBubbles (soap_bubble). (DryerHeat is a light only, no plane.)

### Robot customization screen (`RobotCustomizer`, 2026-12-18)
Opens at the base (dock), closes with confirm or back. New screen, so the contract first:
- **Scene:** `scripts/ui/customize/robot_customizer.gd`, a `CanvasLayer` (layer 60, over the HUD and the
  pause menu's layer 50), `PROCESS_MODE_ALWAYS`, created by `CleanHud` (it already holds the robot; no
  level edits). Built in code with `HudStyle` (paper card, squircle, Kanit/Rubik). A `SubViewportContainer`
  in the middle shows the robot: its own `World3D`, 3 lights (warm key, cool rim, lavender ambient), a
  turntable `Node3D` that turns slowly, a `RobotModel` instance (the same class the game robot uses, so the
  preview is the real model). Idea and light budget copied from Vivicos Tennis `character_select.gd`
  (viewport + turntable + shadow catcher); nothing else of it (its flow, themes, builder) came along.
- **Data:** read, never copied. Skins = `Robot.SKINS` (id -> colours, 4th entry = baked pattern maps).
  Accessories = `RobotModel.ACCESSORIES` (slot -> ids; slots `antena`, `chapeu`; a new antenna such as a
  flag only has to be added there and get a pt-BR name in `RobotCustomizer.NAMES`; an id without a name
  shows capitalised). Categories = `[Skin] + ACCESSORIES.keys()`; accessories get a "Nenhum" first.
- **When it can open:** `Robot.at_base()` (within the dock's reach, the same test the refill uses), the
  robot not hopping/wheel open, no other screen holding the tree. Key: `GameInput.CUSTOMIZE` (T /
  Triangle-Y). At the base Triangle opens it INSTEAD of scanning (`RobotScanner` skips SCAN there), the
  hint pill swaps "Escanear" for "Customizar" (`HintBar.at_base`, only while at the base).
- **Pause:** `TimeFlow.hold(&"customizer")` while open (rule 44: the only writer of the pause), released
  on close and on `_exit_tree`. The layer runs ALWAYS, so the robot, camera and HUD stop and no gameplay
  input arrives. The screen consumes Esc / Start (back) so the pause menu does not open under it.
- **Input:** left/right = category, up/down = option (keys arrows + A/D/W/S, d-pad, left stick), accept =
  confirm (Enter/Space/A/cross), back = cancel (Esc/Start/Backspace/B). Repeats on hold, with a
  dead zone like `MENU_UP/DOWN`.
- **Preview rule:** picks show only on the preview robot (a small squash/overshoot per change: crouch,
  stretch, settle, plus the accessory's own pop-in). The game robot changes on CONFIRM; BACK leaves it
  untouched, and nothing is saved.
- **Persistence:** `RobotLook` (`scripts/robot/robot_look.gd`, static): `user://robot_look.cfg`
  (ConfigFile, section `look`: skin, antena, chapeu). The skin was not persisted before (L3 cycling still
  is not), so this is the first save. `RobotCustomizer` loads and applies it on `_ready` (the robot
  exists by then) and saves on confirm. Unknown ids on load are ignored (a removed accessory never breaks
  the load).

### Wax and polish masks (soft edges everywhere)
`FloorPatch._wax_img` (RGBAF, WAX_PX 64/m): R = wax (circle, feathered rim), G = polish (the shine
shown), B = clock() of the last polish. The polish brush is a crisp full disc where there is wax and a
soft radial halo (up to POL_HALO_MAX, reaching POL_HALO x the radius) only near wax, so the waxed area's
edges get softly polished past its boundary. Work counts only where R >= WAX_ON and G >= POL_ON
(`texel_polished` / `texel_needs_polish`); the halo and the carried-wax smear never count.

### Contract rugs: shapes, kinds, pile, thinner ruin (2026-12-18)

- **Spawn API (house-gen):** `Rug.footprint(spec) -> Vector2` (width x depth; `spec.size` = the long side, local x; the shape sets the depth via `Rug.ASPECT`), then `Rug.make(spec) -> Rug` (not in the tree: set position / `rotation.y`, add it). `spec` = a `ContractCatalog._rug_set` entry `{id, kind, name, shape, pile, size}`. `rug.task_id = spec.id`; `rug.washed(rug)` fires with `completed`.
- **Shapes** (`Rug.shape`: retangular, quadrado, redondo, oval, s, nuvem, estrela, serpentina, zigzag, coracao, bolha, quebra_cabeca; `footprint()` = the bounding box, rug_check checks the outline fills it). s / serpentina / zigzag are one "band" shape: a centerline (`_build_band`, `bends` 2-4 from the id or `spec.bends`) passed to the shader as `band_pts`. Otherwise: ONE signed edge distance (`Rug._edge_dist`, the same functions in `rug.gdshader edge_dist`) drives the mask's inside texels (dirt, soap, soak), the binding path (`_outline(inset)`), the slab (concave shapes: a triangulated `ConcavePolygonShape3D`, hollow, so tests query it with a small sphere, not a point) and the shader cut. Add a shape = a distance function in both places + an outline case if it is not star-shaped about the centre.
- **Kinds** (`Rug.kind`): procedural patterns in `rug.gdshader kind_col` (pattern id `Rug.PATTERN_ID`), palette + yarn per kind in `Rug.KIND_LOOK`, a small per-rug hue/value shift from the id. Borders follow any outline (they use the edge distance).
- **Pile** (`Rug.pile`: fino / alto / fofo): thickness (`rug.thickness()`: the robot rides up by it, `Rug.surface_y_at`), dry speed (taller dries slower), deeper fabric relief.
- **4.5 m rug:** mask 288 x 192 at 64 texels/m; builds in ~72 ms, a brush step + texture upload ~0.7 ms (rug_check PERF line). The top plane is capped at 180 x 180 subdivisions.
- **Thinner ruins carpet and rugs** (human rule): `Rug.ruin()` / `FloorPatch.ruin()` (carpet floors only, `FloorPatch.is_carpet()`) bleach a permanent patch in their own R8 mask (`ruin_tex` in rug.gdshader / floor_clean.gdshader); nothing cleans it. `ruined_fraction()` (0..1 texels >= 0.5) on both, for the room ledger's penalty. Robot: mopping with thinner on a rug or carpet calls them (`Robot.RUG_RUIN_RATE`).

- **Serpente** (`shape: serpente`, the "exotica" episode): `spec.size` = its LENGTH along the curve (9-14 m), `spec.width` (default 0.06 x length, 0.35-0.7 m). Centerline from `Rug.serpente_path(spec)`: a meander with `bends` (2-4, never tighter than the band allows), or house-gen's route `spec.path` (world xz control points, Catmull-Rom smoothed, resampled to 64 even points). With `spec.path`, `make()` already places the rug (its box centre); `footprint()` is the path's box grown by the width. Band rugs stamp the mask per segment capsule (14 m: build ~70 ms, brush ~0.3 ms/frame). Mask density drops below `TEXELS` only for boxes over 16 m² (min 24 texels/m).
- **Doll rugs** (0.18-0.3 m) need nothing special: mask >= 4 texels a side, one brush covers them; rug_check washes both sizes to done.
- **Designs** (brief: `planos/pesquisa_estampas_tapetes.md`): `KIND_LOOK[kind] = {fabric, palettes}`, 3-4 colourways per kind, 5 roles each (field, main motif, light lines, accent, dark; uniforms base / accent / border / accent2 / accent3_col), fields mid-light so dirt reads. `rug.gdshader`: one `d_<design>()` per kind, every edge anti-aliased to the pixel footprint (`pw`, computed once before any branch; `fill` / `stroke` / `ring` / `detail`), `border_u` = the along-coordinate of a rect / round border. Kinds: persa (medallion, pendants, corner pieces, vine border), indiano (dhurrie), ingles (tartan sett + twill), patinho (one centred duck), banheiro (seigaiha), felpudo (Beni Ourain), pano (chindi rag), kilim (woven-grid bands), quadriculado (gingham), xadrez (checker), geometrico (Bauhaus), organico (suminagashi marbling), memphis, ondas (braided runner), estrela_cruz (star and cross), greca (Andean-inspired). Band rugs get (along, across) from `band_uv` with `band_s` (arc length per centerline point, from Rug), so designs follow the curve.
- **Classic family** (kinds aneis, losangos, bolinhas, listras, ondinha, trelica, florzinha; pattern 20+, `rug.gdshader classic_pat`): the house rugs' look (pattern 0: the menu's white-and-blue rings, the hallway runner's diamonds), a two-colour accent motif plus the same border band and inner line, no baked yarn; colourways `CLASSIC_PALETTES` (white-blue, sage, terracotta, mustard, white-red, pink, slate, mint). Shape `corredor` = a 4:1 runner. The duck rug (patinho) is gone.
- **Wavy runners**: serpentina / serpente = a cosine centreline (equal crests, ends on a crest), zigzag = equal legs (every corner at +-a), resampled evenly and stretched to fill the box. `spec.end`: "reto" (default, square cut across the centreline: `Rug._end_cut`, shader `band_sq`) or "redondo" (round caps).
- **Rug composer** (the human's final direction; `Rug.compose`, `RUG_MATERIALS`, `PRESETS`): a rug is layers over tileable CC0 materials (`assets/textures/rugs/<ambientCG id>/{albedo,normal,rough,ao}.jpg`, `CREDITS.md`). The field's albedo is recoloured by its blurred luminance (mip 3; range = 3rd..97th percentile, linear, cached per material in `Rug._material`) into two colours, fibre detail on top, the material's own normal/roughness for the pile. Layers, each optional: `field {mat, a, b}`, `frame {mat, color, width}` (an offset of the outline, any shape), `filetes` (0-2 pin-lines inset from the frame), `corners` (rect only: square blocks that bite into the field). The shader works on one signed distance into the field (`dfield`), so every layer follows round, oval and band rugs too. `spec.preset` (or the layers in the spec) in `Rug.make`; `menu_azul` / `corredor_salvia` presets bring back the old house looks. Dirt, pile and ruin are unchanged (same mask). Sheet: `tools/gen/render_rug_variants.gd` -> `planos/prints/tapetes/tapetes_v3.png`.
### Rug wash passes
`Rug.wash_passes` (1-3, house data) = full soap + scrub + rinse cycles (dry only after the last). `_d0` keeps each texel's
start dirt; during pass i (passes_done = i) the rinse cannot take a texel below `_d0 * _floor_k()`
(`_floor_k = 1 - (i + 1) / passes`; it never raises a texel). A non-final pass completes right after its rinse,
wet, once PASS_DONE (88%) of its share is lifted; stragglers snap to the floor (what you see = the value),
`pass_completed` fires and the rug says "Etapa completa!". The last pass needs the same lift plus dry.
`Rug.rinse_hint()` is what the robot says when the foam is gone: secar only after the last pass, else
"esfregar mais". Wet look (rug.gdshader, one rule for every rug): cool darkening + saturation, a
sheen, water glints on the fibres (they read on near-black rugs), crisp mask edge; soap/foam add a
translucent pink wash (the Sabão colour; floors too, floor_clean.gdshader). More passes
start dirtier (PASS_START_DIRT; the shader hides the pattern above ~0.72 dirt). The foam turns brown
with the grime it carries (`foam_brown` uniform by passes left, `Rug.FOAM_TINT_BY_LEFT`: 1 left white, 2 light brown, 3 deep brown; the fresnel rim only tints, never lightens). HUD getter:
`Rug.wash_state()` = {total, done, in_pass}. Rectangular rugs have CORNER_R rounded corners in every
outline (mask `_edge_dist`, `contains`, slab convex shape, rim mesh, shader `edge_dist`).

### Tidy on room complete
`PropTidy` (attached by TestRoom) also listens to every FloorPatch.completed and Rug.completed. When all
patches of a room (same display_name) and the rugs on them are done, each node in group
`tidy_on_complete` standing in that room gets `on_room_complete()` once. First user: the crooked
hallway runner (`Rug.crooked`) straightens with an anticipation, overshoot, settle and a dust puff.

### Wax look = wax logic (supersedes the polish halo)
Three states, cut exactly at WAX_ON = POL_ON = 0.5 in both `FloorPatch.texel_*` and floor_clean.gdshader
(smoothstep 0.47..0.53): bare wood, white paste (waxed, unpolished: lumpy, small pad swirls, bump from
screen-space derivatives), deep glossy wood (polished). Wax stamp: round, WAX_STAMP x the robot radius.
Polish: a crisp round disc only on wax; across a wax edge it smudges (3x3 blur of R+G, SMUDGE_KEEP,
pushed outward) with R capped at TAIL_MAX < WAX_ON; far from wax it does nothing. The carried wax
(`smear_polish`) leaves the same capped tail. rug_check verifies per texel that the look matches
`_pol_cov` / `_wax_cov`. `Rug.stage()` gives the HUD the wash step.

### Rug tiers, foam by pass, polish stays on the wax
rug.gdshader: dry / soaked with water (very dark, cool) / soaped (darker still, pink) as three tiers with
crisp edges; the dryer light is low (DryerHeat.LIGHT_E, little specular) so the edge reads while drying.
Grime shown = the remaining fraction (dirt x 1.5); mud blotches fade last. Foam colour by pass
(`Rug._foam_tint`: first pass brown, a middle pass softer, the last white). HUD getters:
`Rug.pass_progress()` {soap, scrub, rinse} and `Rug.step_progress()` (cached coverage).
Polishing never drags wax or shine off the wax (Robot._carry_wax no longer smears); the edge smudge
averages only real wax (r >= WAX_ON), so its tail stays within ~3 cm.

### Wax film strokes, dryer steam
Unpolished wax = a translucent milky film (the first wax look) made of overlapping robot-sized half-circle
sweeps, each with its own milkiness, roughness and whiteness (floor_clean.gdshader, 3x3 cells). The
smudged tail past the wax is drawn as fading polish, never as paste. WAX_STAMP = 1 (the footprint).
DryerHeat also drives a CPUParticles3D of steam wisps: its alpha follows the wetness (rug soak or floor
wet) sampled at 5 points in the dryer's reach, eased; no steam on a dry spot.

### Modular furniture and level palettes (`Furniture`, 2026-12-17)
Pieces are glbs (robot.blend texts `vivi_furn`, `vivi_furn2`): sofa_1 / sofa_2 / sofa_3 / sofa_l, cama_solteiro /
cama_casal / beliche (beds raised: frame underside at `Furniture.BED_LIFT` 0.17 m, the robot drives under them),
plus the older pieces. `scripts/level/furniture.gd` (static helpers, no node): `shapes(id)` = the collision boxes
for `TestRoom._furniture(id, pos, yaw, shapes)` (beds block only at legs, frame and headboard);
`apply_palette(body, palette)` recolours by material ROLE (the glb material name -> estofado, almofada, madeira,
pes, coberta, coberta_clara, travesseiro, colchao), on the prop_pbr_detail `tint` or a tinted copy. A level picks
`Furniture.palette(&"<id>")` or `Furniture.random_palette(its rng)`; the level owns the choice (one palette per
level or per room). Glowing parts are never recoloured. Render: tools/gen/render_furniture_modular.gd.

### Robot accessories with motion (2026-12-17)
RobotModel adds one motion helper per worn instance, under the accessory's pivot (after the glb, so its nodes
are ready): `AntennaSpring` (SpringBoneSimulator3D on a Skeleton3D built from the glb's Seg1>Seg2>Seg3>Tip
chain; poses copied on `skeleton_updated`), `RobotFlag` (flag cloth shader + streaming yaw), `BalloonStrings`
(world verlet balloons), `WingFlap`. Each reads its own mount's world motion; none has collision.

## Economy / unlocks (proposal, 2026-12-18)

Status: **core built (2026-12-18, provisional rules)**: `Economy` autoload (wallet, owned, upgrades + Oficina `SHOP` table, paid ledger, save, `apply_to`; dev keys F9 +500 / F10 buy Thinner), `CleanRewards` (progress steps polled from `clean_fraction()` with a high-water mark instead of a new FloorPatch signal; `PropTidy.room_completed`), `CoinCounter` HUD, Thinner gated (`BUYABLE_TOOLS`), tank sizes `Robot.tank_cap`. Not built: boxes, shop UI, unbox, customizer locks. Spec and open choices (pt-BR): `planos/economia_desbloqueio.md`; open decisions in
`planos/decisoes.md`. Currency name is a placeholder here: `coins` in code whatever the player-facing name is.

### Shape
- **One game autoload `Economy`** (`scripts/core/economy.gd`, Node, first game autoload). Why not static like
  `RobotLook`: it must emit signals (HUD counter, unbox, customizer badges), survive scene changes (levels reload
  on change) and debounce saves; GDScript has no static signals. It owns three small pieces of state, nothing visual:
  - wallet: `coins`, `earned_total`; `earn(key, amount, reason, world_pos) -> int` (paid amount), `spend(n) -> bool`;
  - unlocks: `owns(item_key) -> bool`, `grant(item_key)`, `unseen` set (NEW badge), `mark_seen(item_key)`;
  - paid ledger: per level scene path, the set of unit keys already paid. `earn` with a paid key pays 0 (or the
    repeat rate, if the human picks one). This is the whole anti-farm rule; sources stay dumb.
  - boxes: `open_box(box_id, rng := null) -> Array[StringName]` rolls, grants and **saves before** any animation
    (quitting mid-unbox never loses an item). Box table (price, item count, tier odds, unlock condition) is a const
    in `Economy`. Duplicate rule lives only here.
  - signals: `coins_changed(coins)`, `earned(amount, reason, world_pos)`, `unlocked(item_key)`.
  - save: `user://progress.cfg` (ConfigFile: `wallet`, `unlocks`, `paid`, `boxes`), written debounced (~1 s after
    the last change) and on `NOTIFICATION_WM_CLOSE_REQUEST`. When save slots land it moves into the slot.
  - Tests: pure logic, headless, injectable rng and path.
- **Item key** = `StringName "<kind>:<id>"`, kind in `finish`, `pattern`, `color`, or an accessory slot
  (`antena`, `chapeu`, `frente`, `traseira`, `asas`). Slot prefix is required: `pato` exists in two slots.

### Sources: cleaning -> wallet (new kind of link, one adapter)
Cleaning systems never call `Economy`. A level-attached adapter **`CleanRewards`** (`scripts/level/clean_rewards.gd`,
`CleanRewards.attach(level)` from `TestRoom`/`House`, the `PropTidy` pattern) connects to signals and turns them into
`Economy.earn(unit_key, amount, reason, pos)`. It pays nothing when `Levels.index_of(scene_path) == -1` (gallery, tests).
| Signal | Exists? | Unit key |
|---|---|---|
| `FloorPatch.progress_step(patch, step)` step 1..3 = 25/50/75% of *initial* dirt, high-water mark | **new** (one compare where `_dirt` drops) | `patch:<path>#<step>` |
| `FloorPatch.completed` | yes | `patch:<path>` |
| `FloorPatch.waxed_done` | yes | `wax:<path>` |
| `StuckSpot.scraped_off` | yes (add the spot as arg, or bind it) | `stuck:<path>` |
| `Rug.pass_completed` / `Rug.completed` | yes | `rug:<path>#<n>` / `rug:<path>` |
| `PropTidy.room_completed(area, display_name)` | **new** (PropTidy already computes it) | `room:<area>/<name>` |
| level 100% (every patch + rug done) | computed in `CleanRewards` | `level` |
`<path>` = node path relative to the level root (stable across reloads; levels are hand-placed or built in a fixed
order). Amounts are consts in `CleanRewards`. Progress steps use a high-water mark over the initial dirt, so dirt
added later (wet trace, mud, paint) can never re-trigger a step.

### Rarity data: owned by `RobotModel`
The catalog stays where the items are declared. `RobotModel` exposes, without changing existing entries' shape:
- `const TIERS := [&"gratis", &"comum", &"raro", &"epico", &"lendario"]` (order = rank);
- `const ITEM_TIERS := {&"finish": {id: tier}, &"pattern": {...}, &"antena": {...}, ...}`; missing id = `comum`,
  colours = `gratis`;
- `static func tier(kind, id) -> StringName`;
- `static func item_key(kind, id) -> StringName` and `static func unlockables() -> Array[Dictionary]` =
  `[{key, kind, id, name, tier}]` over finishes, patterns and in-menu accessories (the roll pool = tier != gratis);
- `catalog()` and `body_options()` entries gain a `tier` field.
Tier display (names pt-BR, badge colours, ✦/★ marks) belongs to UI (`HudStyle`); odds belong to `Economy`.
`RobotModel` stays unaware of ownership.

### Unbox scene
`scripts/ui/unbox/unbox_screen.gd`: `CanvasLayer` layer 65 (over the customizer's 60), `PROCESS_MODE_ALWAYS`,
`TimeFlow.hold(&"unbox")` (rule: TimeFlow is the only pause writer). Takes the already-rolled result array; it never
rolls. A `SubViewport` (customizer light rig) with the box glb per box tier, then the item: accessory alone on a
turntable, body items on a `RobotModel` preview. Beats (Disney): drop + squash, 2-3 anticipation wobbles with
tier-coloured light leaking from the seams, flaps pop with overshoot, item rises spinning, card "Você ganhou X" + tier
badge + NOVO, confetti scaled by tier. Multi-item boxes chain; confirm skips a beat. Buttons: Equipar (customizer
opens on that item) / OK.

### Customizer integration
- Shop = the base screen gets tabs Visual (today's `RobotCustomizer`) | Caixas | Oficina (opened at the base as today); buying a box = `Economy.spend` +
  `open_box` -> spawn `UnboxScreen`. A later mailbox prop at the base can open the same shop page.
- Every item is listed; locked ones = desaturated swatch, padlock, tier border. Preview may show a locked item
  (try-on; human to confirm), CONFIRM with any locked item selected is refused with a speech-bubble hint.
  NEW badge from `Economy.unseen`, cleared on hover.
- `RobotLook.apply` swaps any equipped item that is not owned for its slot default (old saves: on first run
  `Economy` grants whatever `robot_look.cfg` currently equips, so nobody loses a look).
- Debug: a DebugKit command to add coins and to unlock all.

### Tools and upgrades (fixed-price shop, same `Economy`)
- Ownership of tools is an item key too: `tool:<DirtKinds.ITEMS id>` (`tool:thinner`, `tool:cortador`). Found tools
  (pickups, story) and bought tools both go through `Economy.grant`, so the gate logic does not care how you got it.
- Leveled upgrades: `Economy.upgrades` = `{id: level}` (`tank_<product>`, `sabao_plus`, `cortador_plus`,
  `secador_turbo`, maybe `cera_plus`). The shop table (id, prices per level, max level, prerequisite tool, effect
  numbers) is a const in `Economy`; the UI only lists it.
- **`Robot` stays the runtime truth and never reads the save.** On `_ready` (and on `Economy.upgraded` /
  `unlocked`) `Economy.apply_to(robot)` writes `robot.items`, per-tank capacity and plain effect fields
  (`stain_lift_mult`, `mow_mult`, `dryer_turbo`). Today `tanks` share `water_max` (100 = full); capacity becomes
  per product (`tank_max[product]`, in ml/g: 500 + 250 x level; cera/thinner 250 + 250 x level). The radial and
  HUD already show "300 / 500 ml" per the spec. Tests keep setting `robot.items` directly.
- **Gate safety rule** (QA checks it per level): a bought gate tool is offered once the scanner has reported a
  kind that needs it (`RobotScanner.scanned` -> `Economy.mark_needed(tool)`), and its price is below what the
  level pays before that gate.
- `Sabão plus`: a multiplier on the floor stain lift for `desengordurante` (`FloorPatch.clean/scrub` take it as an
  arg from Robot, tuned so a common `mancha` clears in one pass); rugs ignore it (`Rug` calls do not pass it).
- `Secador turbo` (owner: rug/dryer code): `DryerHeat` already holds a 0..1 heat; turbo makes it the gameplay
  value too: heat eases in ~3 s while drying, out ~1 s. Dry centre = robot pos + forward x heat x 0.6 x radius;
  radius = `RADIUS * lerp(1.05, 1.8, heat)`; amount falls off radially (soft `rim`, both `FloorPatch.dry` and
  `Rug.dry` already take one). Without turbo: today's behaviour (under the robot, grows when standing still).

## Wall occlusion (design, 2026-12-18; replaces OuterWalls + the wall x-ray hole)

Human: the walls are "bem zoadas": hugging the back wall opens the see-through hole on it. Primary approach
(the human's idea): **orientation, no masking**. Fallback: a per-segment occlusion ray for the few cases
orientation cannot cover. No shader mask, no see-through, no proximity rule anywhere on walls.

### Why the current code fails (what to delete)
- `Robot._update_covered` casts one ray from the robot base toward the camera; any hit in group `low_wall`
  sets ONE global `robot_behind_wall`. Every wall shader (`wall_xray.gdshader`, `outer_wall.gdshader`) then
  discards a dithered disc around the robot on every fragment that is *nearer in view depth* than the robot.
  At pitch -42 deg the upper part of a wall right behind the robot is nearer in depth than the robot
  (depth = d*cos - h*sin), so the back wall gets the hole whenever the flag is on. Global flag + depth test =
  not per segment, not "between camera and robot".
- `OuterWalls` cuts per SIDE (n/s/e/w) by the current camera yaw with a dot-product hysteresis; caps only on
  outer pieces, shown only mid-range. Partitions have a separate lipped cap trim and baseboard sleeves.
- `house.gd _end_overlap` runs partition ends INTO the wall they meet (half or whole wall minus
  `OUTER_INSET`): those are the coplanar overlaps `house_gen_check` counts with `HG_WALLS=1`.

### Decision: orientation primary + ray fallback
- **Outer walls**: built tall. The two sides facing the camera's GOAL yaw (`IsoCamera` is always on a
  diagonal, 45 + k*90) are low; the two far sides are tall. A yaw step swaps them with an eased tween that
  starts when the turn starts (goal yaw, not the mid-turn yaw: no edge-on ambiguity, no threshold, the wall
  move doubles as the turn's anticipation).
- **Interior partitions do NOT follow orientation**: a partition is the front wall of the room behind it and
  the back wall of the room in front, so an orientation rule has no answer per wall; partitions stay low
  (`PART_H` 0.3) always.
- **Orientation alone is not enough** (so a fallback is required):
  1. robot (HEIGHT 0.09, RADIUS 0.17) behind a 0.3 m partition: at -42 deg the sight line rises 0.9 m/m, so the
     robot is hidden within ~0.4 m of the partition's far face and the floor within ~0.33 m;
  2. robot in the yard while the yaw puts the yard behind the house: the front (s) wall is then a far side,
     tall, and stands between camera and robot;
  3. any future tall interior wall.
  The fallback drops ONLY the segment the camera->robot ray actually crosses, with the same cap, never a hole.
- Furniture / props keep their own path (group `xray`, `prop_pbr_detail.gdshader`, the robot's up-ray and
  prop ray): out of scope, unchanged.

### Components and ownership
| File | Owner role | What |
|---|---|---|
| `scripts/level/wall_layout.gd` (new, `class_name WallLayout`, static, pure) | code | lines -> segments + pieces + skirting strips, applying the joint rule. No nodes; headless-testable. |
| `scripts/level/wall_occlusion.gd` (new, `class_name WallOcclusion`, `extends Node`, node `WallOcclusion`) | code | builds the meshes/bodies/caps from `WallLayout` output, owns per-segment state, runs the per-frame algorithm. Replaces `outer_walls.gd`. |
| `assets/shaders/wall_cut.gdshader` (new) | code (vfx reviews look) | plain wall/trim colour + `instance uniform cut_h` discard. Replaces `wall_xray.gdshader` and `outer_wall.gdshader`. |
| `scripts/level/house.gd` | level/code | `_build_house_walls` only declares lines (outer sides, partitions with doors, windows, yard fences) and calls `WallOcclusion.build(...)`. `_end_overlap`, `OUTER_INSET`, `_low_segment`, `_xray_mat` go away. `_unstick_props` reads group `wall`. |
| `scripts/level/casa_gerada.gd` | level/code | `_xray_mat` override -> style colours passed to `WallOcclusion.build`. |
| `scripts/camera/iso_camera.gd` | code | add `func goal_yaw() -> float` (the landed diagonal, `_diagonal(yaw_deg)` before the first frame). Nothing else. |
| `scripts/robot/robot.gd` | code | delete the `low_wall` ray, `_behind`, and the `robot_behind_wall` global set. Keep the `xray` paths. |
| `project.godot` | coordination | remove global shader param `robot_behind_wall` (keep `robot_pos`). |
| `tools/tests/house_gen_check.gd` | qa | wall detection by group `wall`; `HG_WALLS=1` becomes the default (must be 0). |
| `tools/tests/wall_occlusion_check.gd` (new) + line in `smoke_rapido.sh` | qa | the tests below. |
`test_room.gd`'s own `_wall_with_windows` (gallery level) is untouched; `HouseLevel` stops calling it.

### Input: wall lines (house.gd -> WallLayout)
Lines stay explicit (`partitions`, HouseGen's `partitions` already derived from room edges + front door +
yard edges). They are NOT re-derived from room rects in hand levels: some rect edges are open (patch
splits like Cantinho da tinta / da cera, HouseGen "open" sides). One line:
`{a: Vector2, b: Vector2 (axis-aligned), kind: &"outer"|&"part", side: &"n"|&"s"|&"w"|&"e"|&"", offset: float
(centreline shift along the outward normal: +WALL_T/2 for n/w/e, which stand outside the house line; 0 for
the front line and partitions), doors: [centres], door_lintel: bool (outer only), windows: [centres]}`.
`house.gd` classifies: a line on the house rectangle edge -> `outer` with its side; everything else
(interior, yard fences) -> `part`.

### Joint rule (WallLayout, before any mesh)
Footprints are axis-aligned rectangles; after this pass no two wall bodies share volume (touching is fine).
1. For every line end E, find the line J whose footprint contains E (within `T/2 + 1 mm`).
2. **T** (E inside J's span, perpendicular): the stem ends at J's NEAR face (`E -/+ T_J/2`). Same for a
   partition meeting an outer wall: it stops at the outer wall's inner face (no `OUTER_INSET`, no run-in).
3. **L** (E at J's end, perpendicular): one wall runs through to the OUTER corner (end extended by `T_other/2`
   past E, or by the offset geometry for outer walls), the other stops at the through wall's near face.
   Who runs through: `outer` beats `part`; among outer sides `n` > `w` = `e` > `s` (today's layout: back
   wall full width, sides close the front corners, front butts between); among partitions the X-aligned line.
4. **Collinear** (E at J's end, same axis): both end exactly at E, end to end.
5. **Cross** (+): the lower-priority line is split at J into two stems, each a T.
6. Free ends (door jambs, stubs): untouched; they get end skirting.
7. Doors split a line into separate segments. An outer door gets a lintel segment (`DOOR_TOP..WALL_H`) over
   the gap. Windows do not split a segment: they make pieces inside it (below).
**Caps** are flush with the body footprint (no lip): they tile exactly like the bodies, so the joint rule
covers them; a lower cap butts into a taller neighbour's face (no hole, no overlap). The old 1.5 cm lip is
dropped on purpose (a lip at a butt joint either overlaps the neighbour's lip or leaves the hollow strip).
**Skirting** is static (never cut; every cut stays above it), built from the union outline, not per sleeve:
each exposed face (a face of the union of all bodies, not touching another body, not at a door jamb's
inside) gets one strip `BASEBOARD_T` x `BASEBOARD_H` along it; exposed end faces (door jambs, free ends) too.
At a convex corner the strip along the through wall extends `BASEBOARD_T` past the corner; the other strip
stops at its face. At a concave corner the through wall's strip runs into the corner, the other stops at
that strip's face. Strips touch, never overlap.

### Data per segment (RefCounted record inside WallOcclusion)
`id: int`, `kind`, `side`, `rect: Rect2` (xz footprint after joints), `axis: Vector2` (unit along),
`normal: Vector2` (unit across; outward for outer), `half_t: float`, `base_h: float` (WALL_H, PART_H, or
lintel top), `bottom: float` (0, or DOOR_TOP for a lintel), `aabb: AABB` (full built box, for the ray),
`pieces: Array` of `{mesh: MeshInstance3D, bottom: float, top: float, kind: &"body"|&"trim"}` (body boxes:
solid runs, under-sill and over-window boxes; trims: sill, frame), `caps: Array[MeshInstance3D]` (one per
body piece, footprint of that piece x `CAP_H`), `bodies: Array[StaticBody3D]` (collision, full height, never
changes), and state `h` (eased cut top), `v`, `goal`, `facing: bool`, `occluding: bool`, `release_t: float`.
Every wall body: group `wall`, meta `wall_segment = id`. Shadow-only full-height twins per body mesh (as
OuterWalls does today) so room light never changes with the cut.

### Constants (WallOcclusion)
`low_h = PART_H + 0.04` (facing outer walls; never coplanar with partition caps), `OCCLUDE_H = 0.12` (cap
0.09..0.12, skirting 0.08), `MIN_CUT = 0.11` (overshoot clamp), `CAP_H = 0.03`, `R_IN = 0.20`, `R_OUT = 0.30`
(ray radius in/out), `GATE = 0.02`, `RELEASE_S = 0.35`, spring `STIFF = 170`, `DAMP_DROP = 16`
(zeta ~0.6, small overshoot), `DAMP_RISE = 26` (critically damped: no overshoot into the built top),
`ANTICIPATE_V = 0.4` m/s (upward kick when a goal drops by > 0.05 and `v <= 0`).

### Per-frame algorithm (`WallOcclusion._process`, `process_priority = 100`, after the camera moved)
```
cam := viewport camera; robot := first node in group &"robot"; if either is null: return
yaw := cam.goal_yaw() if cam is IsoCamera else cam yaw
back := Vector2(sin(yaw), cos(yaw))            # flat camera-back for the GOAL yaw (matches IsoCamera._place)
p := robot.global_position
for s in segments:
  # 1 orientation (outer only)
  s.facing = s.kind == &"outer" and s.normal.dot(back) > 0.0     # goal yaw is diagonal: |dot| = 0.707
  # 2 fallback occlusion
  hit := _occludes(s, p, cam, s.occluding)
  if hit: s.occluding = true; s.release_t = RELEASE_S
  elif s.occluding: s.release_t -= dt; if s.release_t <= 0: s.occluding = false
  # 3 goal
  g := s.base_h
  if s.facing: g = low_h
  if s.occluding: g = min(g, OCCLUDE_H)
  # 4 ease (snap when not primed)
  if not _primed: s.h = g; s.v = 0
  else:
    if g < s.goal - 0.05 and s.v <= 0: s.v += ANTICIPATE_V
    damp := DAMP_RISE if g > s.h else DAMP_DROP
    2 half steps of: v += (STIFF*(g-h) - damp*v)*hh; h += v*hh      # dt clamped to 1/30
    s.h = clamp(s.h, MIN_CUT, s.base_h)
  s.goal = g
  # 5 apply
  for piece: piece.mesh.set_instance_shader_parameter(&"cut_h", s.h - CAP_H)   # body ends under the cap
  trims: piece.mesh.visible = s.h >= piece.top      # sill/frame: whole or nothing (no hollow tiny boxes)
  caps[i].visible = piece.bottom < s.h <= piece.top + 1e-3 ; caps[i].position.y = s.h - CAP_H/2
_primed = true
```
`_occludes(s, p, cam, was)`:
```
to_cam := (cam.global_position - p) if perspective else cam.global_basis.z * 100     # ortho (C key)
n := s.normal * signf(s.normal.dot(Vector2(to_cam.x, to_cam.z)))                   # normal toward camera
d := (Vector2(p.x, p.z) - s.rect.get_center()).dot(n)
if d > -(s.half_t + (0.0 if was else GATE)): return false       # robot not on the far side: NEVER cut
r := R_OUT if was else R_IN
box := s.aabb grown by r in x and z only
for y in [0.03, Robot.HEIGHT]: if segment_vs_aabb(Vector3(p.x, y, p.z), +to_cam, box): return true
return false
```
- The gate makes "a wall behind the robot is never cut" a hard rule, independent of the radius.
- The ray tests the FULL built box, never the current cut, so cutting cannot feed back into the decision.
- Pure math (slab test), no physics query: runs in `_process`, ~40 segments x 2 rays, negligible.
- Frame 1: `HouseLevel._ready` builds walls and spawns the robot; the camera `_ready` places itself; the first
  `_process` primes (snap). Tests and respawns can call `WallOcclusion.snap()` (sets `_primed = false`).

### Shader `wall_cut.gdshader`
`shader_type spatial; render_mode cull_back;` `uniform vec4 albedo : source_color; uniform float roughness;`
`instance uniform float cut_h = 100.0;` vertex: `world_y = (MODEL_MATRIX * vec4(VERTEX,1)).y`; fragment:
`if (world_y > cut_h) discard;`. No global uniforms, no dither, no robot. One material per colour per level
(wall, trim, cap = trim colour); per-segment height lives in the instance uniform (no per-side materials).
Caps use the same shader with `cut_h` left at default (never cut).

### Migration plan (packages, in order)
1. **code**: `wall_cut.gdshader`, `WallLayout` (+ headless test of the joint rule on the four levels' lines:
   zero overlapping body pairs, zero overlapping skirting pairs).
2. **code**: `WallOcclusion` (build + per-frame); `IsoCamera.goal_yaw()`.
3. **level/code**: `house.gd _build_house_walls` -> lines + `WallOcclusion.build`; delete `_end_overlap`,
   `OUTER_INSET`, `_low_segment`, `_xray_mat`; `_unstick_props` -> group `wall`; `casa_gerada.gd` colours.
   Check Fase 1, Kitnet, Mercadinho, Casa gerada (seeds of `house_gen_check`).
4. **code**: robot cleanup (`low_wall` ray, `robot_behind_wall`); delete `outer_walls.gd`, `wall_xray.gdshader`,
   `outer_wall.gdshader` (+ `.uid`); remove the global param from `project.godot`; grep `low_wall`,
   `robot_behind_wall`, `OuterWalls` must return nothing outside `.gpc/internal`.
5. **qa**: `house_gen_check` on group `wall`, coplanar count must be 0 without `HG_WALLS`; new
   `wall_occlusion_check.gd` in the smoke.
Steps 1-2 land without changing any level; 3-4 are one atomic commit.

### Tests (`tools/tests/wall_occlusion_check.gd`, headless, by number, per level: Fase 1, Kitnet, Mercadinho,
Casa gerada seeds from house_gen_check)
1. **Frame 1**: load, process 1 frame: every segment `h == goal` (no ease-in), facing outer sides at `low_h`,
   far sides at `WALL_H`, partitions at `PART_H`.
2. **Back wall hug**: robot pressed against the inner face of a far outer wall and against the far face of a
   partition seen from behind: after 1 s that segment `occluding == false`, `h == base_h`.
3. **Behind a front wall**: robot 0.2 m behind a front partition (on the far side from the camera): after 1 s
   exactly that segment has `occluding == true` and `h <= OCCLUDE_H + 0.01`; every other segment at its goal
   without the fallback.
4. **Yaw change**: `turn_step(1)`, run 1.5 s: the new facing sides at `low_h`, the old ones at `WALL_H`;
   sample `h` every frame: monotone apart from one overshoot <= 10 % of the drop, no jump > 0.25 m/frame.
5. **Hysteresis**: robot moved back and forth 3 cm across the R_IN edge for 2 s: `occluding` changes at most once.
6. **Yard case**: robot in the yard, yaw with the yard behind the house: the s wall segment between them
   `occluding == true`.
7. **Joints**: `house_gen_check` coplanar count 0 for all seeds (wall bodies, caps at equal heights, skirting).
