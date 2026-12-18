# Pesquisa: estampas de tapete (matemática + tradições culturais)

## Resumo (pt-BR, para o humano)

- **O que achei:** quase toda estampa bonita de tapete segue uma **gramática de layout** (campo + medalhão + cantoneiras + borda principal com faixas-guarda finas) e uma **simetria matemática** (os 17 grupos de papel de parede, simetria radial de n pontas, grades quadradas/hexagonais). As nossas estampas atuais parecem "toscas" porque não têm essa hierarquia, usam bordas com serrilhado (bordas fixas de 4 mm em vez de antialiasing por pixel) e cores sem estrutura de valor (claro/médio/escuro).
- **Base matemática:** dobrar coordenadas (espelho/rotação) para obter simetria, SDFs (formas por distância, artigos do Inigo Quilez) combinadas, repetição de domínio, Truchet, estrelas islâmicas (método "polígonos em contato" de Hankin/Kaplan), guilloché (espirógrafo), marmorizado matemático (suminagashi, fórmulas fechadas do Jaffer), xadrez escocês de verdade (sett = contagem de fios + sarja 2/2).
- **Tradições pesquisadas:** persa, turco/Ushak, caucasiano (Kazak), kilim anatoliano, marroquino (Beni Ourain/Azilal), navajo, mapuche/andino, dhurrie indiano, rya escandinavo, japonês (seigaiha, asanoha, shippo, kikko). Para cada uma: layout, motivos, paletas com hex e como fazer no shader. Tudo como "inspirado em", com cuidados de respeito (ex.: não usar nicho de oração nem caligrafia num jogo de sujar/limpar tapete).
- **Cores:** cada tapete com 3–5 cores e 3–4 "colorways"; regra principal: **trocar o matiz mas manter o valor** (claro/escuro), contraste de valor forte entre motivo e fundo, 60-30-10, e evitar fundos muito escuros porque a sujeira do jogo precisa aparecer.
- **Conjunto recomendado (13):** 1 Persa Medalhão, 2 Estrela Islâmica (estrela-e-cruz), 3 Kilim Anatoliano, 4 Beni Ourain (losangos), 5 Greca Andina/Mapuche, 6 Seigaiha (ondas japonesas), 7 Xadrez Escocês (tartan de verdade), 8 Quadriculado (vichy/buffalo), 9 Patinho (um pato só, ilustrado), 10 Corredor Sinuoso (ondas que seguem a curva, com trança), 11 Bauhaus (geométrico), 12 Memphis (geométrico-orgânico, formas sobrepostas aleatórias), 13 Suminagashi (orgânico, marmorizado). Extras: Navajo-inspirado, Kazak, Asanoha/Kikko, Dhurrie listrado, Rya, espinha-de-peixe.
- **Próximo passo sugerido:** primeiro trocar o antialiasing e o sistema de paleta (base comum), depois reescrever as estampas uma a uma (cada uma é independente).

---

## 0. How to read this (for the implementing AI)

Context: `assets/shaders/rug.gdshader`, function `kind_col(vec2 p, float ed)`.
- `p` = rug-local position in metres (x = the long side), origin at rug centre.
- `ed` = distance to the rug outline in metres (>0 inside), so borders follow any outline (rect, round, oval, band, cloud, star, heart, blob, puzzle).
- Palette is currently 4 uniforms: `base_col`, `accent_col`, `border_col`, `accent2_col` (`Rug.KIND_LOOK`).
- `size_m` = rug size; `s = min(size_m)/2` is used to scale motifs with the rug.
- Shape 3 (band/serpentina/zigzag) has a centerline in `band_pts[64]`, `band_n`, half-width `band_hw`.
- After `kind_col`, the fabric texture multiplies brightness by 0.86..1.16, then dirt, mud, bleach, wet, soap, foam layer on top. **The pattern must leave room for dirt to read** (see §3.5).

Diagnosis of the current 8 patterns (why they look crude):
1. **No layout grammar.** Real rugs are hierarchical: field, a focal element, corner pieces, a main border framed by thin guard stripes. Ours are mostly "one motif tiled + one stripe at the edge".
2. **Aliasing.** `band()` uses fixed 4 mm soft edges and the SDF thresholds use constants (`smoothstep(0.1, 0.13, ...)`). At game distance one pixel is ~5–10 mm, so edges either shimmer or blur depending on zoom. Use pixel-footprint AA (§4.1).
3. **No value structure.** Colours fight because adjacent elements often have similar lightness. Design in value first (§3).
4. **Motif scale mismatch.** Some details (eye of the duck: 6 mm; kilim at 9 steps per cell) are sub-pixel; others are huge. Use at most three scales of detail (§3.4).
5. **Repetition without symmetry.** `fract(p*k)` alone gives p1 symmetry (translation only); traditional patterns almost always have mirrors (pmm, cmm, p4m, p6m) which look "designed".

---

## 1. Mathematics of patterns usable in shaders

### 1.1 The 17 wallpaper groups and UV folding

Every repeating 2D pattern belongs to one of 17 plane symmetry groups (Fedorov 1891, Pólya 1924). In a shader the recipe is always: **reduce the point into the fundamental domain (fold), then draw only the motif there.** Draw the motif once; symmetry is free.

Notation (IUC): p = primitive cell, c = centred cell, digit = highest rotation order, m = mirror, g = glide reflection.

Fold cookbook (q = local cell coordinates in [-0.5, 0.5]², `cell = floor(p/L)`, `q = fract(p/L) - 0.5`):

| Group | Fold | Look / use |
|---|---|---|
| p1 | `q = fract(u)-0.5` | plain repeat (what we have now) |
| p2 | if `mod(cell.x+cell.y,2)==1` then `q = -q` | 180° turns, Truchet-like |
| pm | `q.x = abs(q.x)` | mirrored stripes, ikat-like |
| pg | if `mod(cell.y,2)==1` then `q.x = -q.x` | glide: herringbone-ish rows |
| pmm | `q = abs(q)` | most rug fields; kilim cells |
| pmg | `q.x = abs(q.x)`; glide on y by row parity | |
| pgg | glide both axes by parity | |
| cmm | rotate 45° (`u = mat2(1,-1,1,1)*p/(L*√2)`) then pmm | diamond/lozenge lattices (Beni Ourain, herati, kilim) |
| p4 | rotate `q` by 90°·`mod(cell.x+2*cell.y,4)` | pinwheels |
| p4m | `q = abs(q); if (q.y > q.x) q = q.yx;` | Islamic 8-fold star lattices, tiles |
| p4g | p4 + mirror on the diagonal of a sub-cell | basket weave |
| p3 / p3m1 / p31m | hex grid, then fold the angle by 120° (with/without mirror) | |
| p6 | hex grid, polar fold 60° (no mirror) | |
| p6m | hex grid, polar fold 60° then `a = abs(a)` (30-60-90 triangle) | asanoha, kikko, hexagonal Islamic stars |

Hex grid cell (well-known two-lattice trick; returns local offset and cell id):
```glsl
vec4 hex_cell(vec2 p) {                       // p in units of the hex size
    const vec2 S = vec2(1.0, 1.7320508);
    vec2 a = mod(p, S) - S * 0.5;
    vec2 b = mod(p - S * 0.5, S) - S * 0.5;
    vec2 g = dot(a, a) < dot(b, b) ? a : b;   // offset from nearest hex centre
    return vec4(g, p - g);                     // .xy local, .zw centre (use as id/hash seed)
}
```

### 1.2 Rosettes and medallions: polar folding (n-fold dihedral symmetry)

```glsl
vec2 polar_fold(vec2 q, float n, bool mirror) {  // n petals
    float r = length(q);
    float a = atan(q.y, q.x);
    float sec = 6.2831853 / n;
    a = mod(a + sec * 0.5, sec) - sec * 0.5;      // into one sector
    if (mirror) a = abs(a);                       // dihedral D_n
    return r * vec2(cos(a), sin(a));              // draw the motif pointing along +x
}
```
Draw one petal (ellipse/teardrop SDF) at `x = R`, and you get a rosette. Stack several rings with different n (e.g. 8 outer lobes, 16 small petals, 8-point star core) for a medallion. Use `n` = 8 or 16 for Persian/Islamic feel, 6/12 for Japanese/hex, 4 for Caucasian/kilim (which are usually square-ish, not round).

Lobed outline (no fold needed): `r_edge(a) = R * (1 + k1*cos(n*a) + k2*cos(2n*a))`, `d = (r - r_edge(a)) / sqrt(1 + (dr_edge/da / r)^2)` (gradient correction keeps the AA width even).

### 1.3 SDF primitives and boolean composition

Inigo Quilez's 2D distance library is the reference: circle, box, rounded box, rhombus, segment, triangle, ellipse, arc, star, heart, vesica, egg, moon, etc. Operators:
- union `min(a,b)`, intersection `max(a,b)`, subtraction `max(a,-b)`
- smooth union (organic blends) `smin(a,b,k)`
- outline/stroke `abs(d) - w` (this is how to turn any filled motif into a woven outline; doubling it `abs(abs(d)-w1)-w2` gives a double line — a hallmark of rug drawing)
- rounding `d - r`, onion/rings `abs(fract(d/w)-0.5)*w` (concentric contour bands, gives instant "medallion with many rings")

Approximate ellipse (cheap, fine for fills with fwidth AA): `d = (length(q/r) - 1.0) * min(r.x, r.y)`.

### 1.4 Domain repetition

`q = p - L*round(p/L)` repeats a motif. Pitfall (from IQ's Domain Repetition article): if the motif crosses its cell or the cells are not identical (random size/rotation per cell), you must evaluate **neighbouring cells** too (3×3 for 2D) and take the min, otherwise shapes get cut at cell edges. Limited repetition: `q = p - L*clamp(round(p/L), -N, N)` (exact count of motifs, e.g. exactly 3 medallions along a Kazak rug).

### 1.5 Islamic geometric patterns

- **Grid basis.** Every Islamic geometric composition starts from a construction grid (Broug): 4-fold patterns live on a square grid, 6-fold on a hexagonal grid; 5/10-fold need special tilings.
- **Polygons-in-contact (Hankin, formalised by Kaplan).** Start from a tiling (squares, hexagons, 4.8.8 octagon+square, 3.12.12, ...). At each edge midpoint, emit two rays at a **contact angle θ** to the edge, one leaning each way; extend each ray until it meets a ray from a neighbouring midpoint of the same tile. The resulting segments are the star pattern; varying θ morphs the design (Kaplan: vary θ across the surface → "parquet deformation"). Shader version: inside each tile (after folding to the tile's fundamental triangle), the pattern is a small fixed set of line segments, so `d = min(segment distances)`, stroke with `abs(d)-w`. Typical: 4.8.8 tiling + θ≈67.5° → classic 8-point stars with crosses; hexagonal tiling + θ≈60° → 6-point stars.
- **Star-and-cross (khatam).** Easiest and very elegant: the 8-pointed star = union of two squares rotated 45°. Placed on a square grid at the right size, the gaps between stars are crosses. With p4m folding the whole thing costs two box SDFs.
- **Interlace (strapwork).** Draw the lines as bands (`abs(d)-w`), add a thin dark outline on both sides, and at crossings let one band hide the other (over/under alternates; a cheap approximation is to decide by the parity of the crossing's cell or by the sign of a sine along the line).
- **Girih tiles** (five tiles: decagon, pentagon, hexagon-bowtie, rhombus, bowtie, decorated with lines) give 10-fold patterns but need a non-periodic layout; too complex for this game. Mention only.

### 1.6 Truchet and Smith tiles

Truchet (1704): a square split by its diagonal, two colours, four orientations chosen per cell. Smith (1987) variant: two quarter-circle arcs joining edge midpoints; random rotation per cell gives meandering continuous paths.
```glsl
vec2 c = floor(u); vec2 q = fract(u);
if (hash(c) > 0.5) q.x = 1.0 - q.x;                         // one of 2 orientations
float d = min(abs(length(q) - 0.5), abs(length(q - 1.0) - 0.5)); // distance to the 2 arcs
```
Colour the two sides of the arcs alternately (checker parity of the cell flips which side is which) for a two-colour maze. Multi-scale Truchet (subdivide some cells by hash) reads less mechanical. Good for a modern "labirinto" rug; cheap.

### 1.7 Aperiodic hints (Penrose)

De Bruijn pentagrid: five families of parallel lines (directions `e_k = (cos 2πk/5, sin 2πk/5)`); the integer vector `floor(dot(p, e_k) + γ_k)` identifies the Penrose rhomb under p. 5 dot products, but getting the tile shape needs extra work. Not recommended for this game (heavy to get right, small payoff at 60 px); a 10-fold rosette (polar fold n=10) gives the "Penrose/girih" feeling much more cheaply.

### 1.8 L-systems, spirographs, guilloché

- **L-systems** are sequential string rewriting; not shader-friendly. If ever needed (vines, ferns), bake to a texture offline.
- **Spirograph / guilloché**: hypotrochoid = point on a circle of radius r rolling inside R, pen at distance d: `x = (R-r)cosθ + d cos((R-r)θ/r)`, `y = (R-r)sinθ - d sin((R-r)θ/r)`; it has `R/gcd(R,r)` lobes. Parametric curves are awkward in a fragment shader; use the **implicit polar version** instead: several bands `r = R0 + A*cos(nθ + φ_k)` for k = 0..K-1 with evenly spaced phases. Distance to each band ≈ `abs(r - r_k(θ)) / sqrt(1 + (A n sin(...)/r)^2)`. 4–6 bands crossing each other = a guilloché ring. Superb as the inner ring of a medallion or a round rug's border.

### 1.9 Noise-based organic motifs

- **Value/gradient noise** (already in the shader: `vnoise`, `gnoise`). Thresholding gnoise gives blobs; `abs(gnoise - 0.5) < w` gives meandering squiggly lines (Memphis "Bacterio"-like texture, very cheap).
- **Voronoi / cellular** (`F1`, `F2-F1` with 3×3 neighbour search): terrazzo chips (fill cells whose `F2-F1 > gap`, random colour per cell), stone mosaics, leaf veins (`F2-F1` small = veins).
- **Domain warping** `p + k*vec2(noise(p), noise(p+off))` before any pattern gives hand-made irregularity (Beni Ourain lines, abrash, marbling).
- **Mathematical marbling (suminagashi / ebru)** — Jaffer, Lu & Jin, "Mathematical Marbling" (IEEE CG&A 2012): each marbling operation is a closed-form homeomorphism, so its inverse can be applied per pixel:
  - **Ink drop** of radius r at C pushes every point outward: `P' = C + (P - C) * sqrt(1 + r²/|P-C|²)`. Inverse (for |P'-C| > r): `P = C + (P' - C) * sqrt(1 - r²/|P'-C|²)`; points with |P'-C| ≤ r are inside the new drop.
  - **Tine line** (comb stroke) through point B with unit direction M, normal N: `P' = P + z * u^d * M`, with `d = |(P-B)·N|`, `z` = stroke length, `u` in (0,1) controls sharpness. Inverse = same with `-z` (approximately, exact when d is unchanged, which holds because the displacement is along M).
  - Per pixel: start at the pixel, walk the operation list **backwards** applying inverses; the first drop that contains the point gives its colour; if none, the paper's base colour. O(number of operations): ~16 drops + 2 tine strokes is cheap.
- **Abrash**: hand-dyed wool batches give soft horizontal colour bands across the width, varying along the length. `col *= 1.0 + 0.05*(vnoise(vec2(p.x*1.5, 0.0)) - 0.5)` — tiny cost, big "real rug" payoff for every traditional design.

### 1.10 Memphis / Bauhaus random overlapping geometry (seeded layout)

- **Bauhaus tile grid**: a coarse grid (3–5 cells across the short side). Each cell picks, by hash of (cell, seed), a tile type (quarter circle in corner k, half circle on edge k, full circle, diagonal split, three stripes, concentric rings) and a rotation 90°·k, and two palette indices with `fg != bg`. Strict geometry + random choice = "designed" look.
- **Memphis confetti**: jittered grid (one shape per cell, random offset, size, rotation, shape type), evaluated with a 3×3 neighbour loop so shapes may overlap cell borders; painter's order by per-cell hash (keep the shape with the highest hash among those covering the pixel). Shapes: squiggle (sine capsule), triangle outline, dot cluster, half-moon, solid circle, ring, short hatch block. Black + 3 brights on a pastel ground.
- **Seed**: add a per-rug `uniform float seed` set by `Rug.gd` (from position or an explicit value) so two rugs of the same kind are not identical.

### 1.11 Woven checks: tartan, gingham, houndstooth, herringbone

- **Tartan sett**: the thread count lists stripes as colour + number of threads, e.g. `K/4 R24 K24 Y/4`. A slash marks a **pivot**: symmetric setts are mirrored at both pivots (repeat = 2×sum minus nothing, the pivots are not doubled in the Scottish Register notation); asymmetric setts just repeat. Counts are even (2/2 twill). The same sequence is used in warp and weft.
- **2/2 twill**: at thread cell (i, j), the warp (vertical) thread is on top when `mod(i + j, 4) < 2`, otherwise the weft. Colour of that cell = colour of whichever thread is on top. This produces the real tartan look: solid colours where like stripes cross, a fine **diagonal hatched mix** where different stripes cross, plus the diagonal twill line. Far more convincing than `max(stripe_x, stripe_y)` blending.
- **Houndstooth for free**: the same twill function with a sett of 4 dark + 4 light threads in both directions *is* houndstooth.
- **Gingham (vichy)**: white + one colour, equal stripes; where two coloured stripes cross = full colour, one = mid tone (50% mix), none = white. Buffalo check: same with two strong colours (red/black).
- **Herringbone (textile)**: a broken twill. In column k = `floor(u.x / W)`, diagonal stripes with direction `s = (mod(k,2) < 1 ? 1 : -1)`: `stripe = fract((u.y + s*u.x) * f)`; columns meet in a V.

### 1.12 Anti-aliasing and band-limiting (essential)

- IQ "Filterable procedurals" / "Checkerboard filtering": stripes, grids, checkers can be **box-filtered analytically** over the pixel footprint (`fwidth`), which removes moiré completely.
- IQ "Band-limiting": any periodic detail finer than ~2 pixels should fade to its **average colour** instead of shimmering: `k = smoothstep(0.5, 0.25, fwidth(u))` multiplies the detail.
- GPU Gems ch. 25: same principle; slightly over-blurring far details is much less objectionable than aliasing.

---

## 2. Cultural rug traditions: structure, motifs, palettes, shader mapping

General respect rules:
- Name it "inspired by <tradition>" in code comments and in any player-facing text; never claim authenticity.
- **Do not use**: prayer-rug layouts (mihrab/niche pointing one way), Arabic calligraphy, Navajo Yei/Yeibichai figures or sandpainting imagery, or any figure with explicit religious meaning — the game is about dirtying and washing rugs, so religious imagery would be disrespectful. Stick to geometric vocabulary, which every tradition below also uses widely.
- Meanings vary by region and weaver and are often lost or reinterpreted (many published "meanings" come from dealers); keep comments neutral ("motif often read as ...").

### 2.1 Persian (Iranian city and village rugs)

**Layout grammar (the canonical one):**
1. Outer **guard stripes** (2–3 thin lines, sometimes a small repeating "reciprocal" or running motif).
2. **Main border**: widest band; a continuous meander vine with rosettes/palmettes at the turns, or a herati border. Corners are "resolved" (motif turns the corner) or simply mitred — imperfect corners are authentic.
3. Inner guard stripes.
4. **Field** in the dominant colour, often with an allover small-motif repeat.
5. **Central medallion** (round, oval, 8-pointed star or drooping diamond), frequently with **pendants** (small cartouches) on the long axis.
6. **Spandrels / corner pieces**: in the four field corners, often a quarter of the central medallion.

**Key motifs:**
- **Herati** (fish pattern): a rosette inside a diamond lattice, flanked by four lancet leaves. → cmm lattice + rosette at the centre + 4 ellipses along the diagonals.
- **Boteh** (paisley teardrop with a curled tip). → egg/vesica SDF with a smooth-unioned curl circle, arranged in rows facing alternate directions (pg glide).
- **Mina khani**: a lattice of daisy-like flowers joined by vine diamonds. → p4m: flowers at cell corners and centres, curved vine (arc SDF) linking them.
- **Palmette, rosette, shah abbasi**: polar-folded petals (n = 6–8).
- **Eslimi** (arabesque spiral vines): hard; approximate with arcs.

**Palettes (hex):**
| Colourway | Field 60% | Medallion/border 30% | Light lines | Accent 10% |
|---|---|---|---|---|
| Madder classic | #8E2A24 | #1E2D4A | #E8DCC2 | #C08A2E |
| Indigo ground | #1B2A44 | #A3362C | #E6D7B8 | #7A8C6E |
| Faded / washed (modern "vintage") | #C27B69 | #5B6E8C | #F0E4CF | #B99A5E |
| Ivory ground (Tabriz feel) | #E9DDC5 | #7E2B2B | #2A2F45 | #6F8466 |

**Shader mapping:** see recipe 4.3. Layers driven by `ed` (borders) and `p` (field/medallion), plus abrash.

### 2.2 Turkish / Anatolian pile (Ushak, Lotto, Holbein)

**Layout:** two main families: (a) **star Ushak**: large 8-lobed star medallions alternating with smaller lozenges, in an **infinite repeat cut by the border** (the field is a window onto an endless pattern; the border crops the motifs); (b) **medallion Ushak**: one big medallion with quarter medallions at the field edges. Lotto: yellow arabesque lattice on red; small-pattern Holbein: rows of small octagons.

**Key motifs:** 8-lobed star, octagon, yellow arabesque lattice, cloud band, "chintamani" (three balls + two wavy lines; avoid if unsure).

**Palette:** rich red, dark blue, yellow (the Met's description).
| Colourway | Field | Motif | Outline | Accent |
|---|---|---|---|---|
| Ushak | #A3282A | #1C2A5A | #E9D9B5 | #D9A82E |
| Lotto | #9C2425 | #D9A82E | #1C2A5A | #3E6B4F |
| Soft | #C9574B | #2F4470 | #F1E5CC | #E2B85A |

**Shader mapping:** "cut by border" is the key idea: compute the field pattern as an infinite repeat in `p` (no relation to rug size), then just overlay borders by `ed`. Star: polar fold n=8 with lobes; lozenge: rhombus SDF in the half-offset lattice (cmm). Note: avoid the prayer-rug (niche) layout.

### 2.3 Caucasian (Kazak, Shirvan, Kuba)

**Layout:** 1–3 **large bold geometric medallions** stacked along the long axis (octagons, hooked diamonds, stepped zigzag medallions, "memling gul"), field with scattered small filler motifs (stars, combs, S-shapes, little animals), a strong border (often "crab" or "wine-glass" border, or a stepped "running dog").

**Key motifs:** hooked diamond/medallion with **latch hooks** (small hooks on every step), 8-pointed star, octagon, S-motif, comb, running-dog border.

**Palette:** bold and saturated with high value contrast.
| Colourway | Field | Medallions | Outline | Accents |
|---|---|---|---|---|
| Kazak red | #A8402F | #22305A | #EDE3CC | #2F7F86, #D6A23C |
| Kazak indigo | #22305A | #A8402F | #EDE3CC | #4E7A4C, #D6A23C |
| Green Kazak | #4E7A4C | #A8402F | #F0E6CF | #22305A |

**Shader mapping:** limited domain repetition along x (exactly N = 2 or 3 medallions: `cx = clamp(round(p.x/L), -1, 1)*L`). Medallion = Chebyshev/L1 stepped shapes on a woven pixel grid (see §4.1 "woven grid quantisation") plus latch hooks from a bitmask. Filler stars at hashed positions in the field.

### 2.4 Kilim (Anatolian flatweave)

**Layout:** usually **horizontal bands** across the width (repeated along the length) alternating wide motif bands with narrow stripe/hook bands; or an allover field of stacked lozenges in columns. Slit-tapestry technique means colour boundaries are **stepped diagonals** (never smooth curves) and vertical boundaries have tiny slits.

**Key motifs (meanings as commonly reported; vary by village):**
- **Elibelinde** ("hands on hips"; stylised female figure; fertility). Geometric, mirror-symmetric.
- **Koçboynuzu** (ram's horn; strength) — spiral hooks.
- **Göz** (eye; protection against the evil eye) — small diamond with a contrasting core.
- **Çengel** (hook) — small hooks on diamond edges.
- **Stepped diamond / lozenge** with hooked outline; **running dog**; **water** (zigzag).

**Palette:**
| Colourway | Ground | Main | Light | Accents |
|---|---|---|---|---|
| Madder & indigo | #B23A2E | #243A5E | #EFE3CB | #D9A23A, #4A2335 |
| Golden steppe | #D9A23A | #8A2E25 | #F2E8D2 | #2C3E5C, #5E7A4A |
| Faded | #C98A70 | #6A7A94 | #F1E6D1 | #D9B96A |

**Shader mapping:** recipe 4.4. Woven-grid quantisation (`floor(p/step)`), L1 (diamond) distance = stepped automatically, hooks from abs-folded small boxes, bands by `floor(p.x / bandLength)`.

### 2.5 Moroccan Berber: Beni Ourain and Azilal

**Beni Ourain:** thick shaggy undyed wool, **cream/ivory ground with dark brown-black lines** forming an irregular **lozenge (diamond) lattice**; lines are hand-drawn, uneven in width, cells not identical; some cells contain smaller diamonds, X's or dots; usually **no formal border**, pattern just runs off the edge. Very minimal, very elegant.

**Azilal:** same cream ground, but **colourful, free, abstract** motifs (pink, orange, blue, green) — asymmetric, irregular lozenges, zigzags, scattered symbols, sometimes "drips".

**Palettes:**
| Colourway | Ground | Lines | Second | Accent |
|---|---|---|---|---|
| Beni Ourain classic | #EFE8DA | #2E2A27 | #5A4636 | — |
| Warm grey | #E6E0D4 | #4A4642 | #8C857C | — |
| Azilal sunset | #F1E9DB | #2E2A27 | #E5527A | #F08A3B, #2F6FB5 |
| Azilal soft | #EFE6D8 | #6B4E3D | #D98B8B | #7FA3C7 |

**Shader mapping:** recipe 4.5: cmm lattice in a warped domain, variable line width by noise, per-cell hashed inner motif, `pile_k` high (shag). Cheap and the most "interior design" look of the whole set.

### 2.6 Navajo (Diné) weaving

**Layout families (well documented by the US Indian Arts and Crafts Board and collectors' guides):**
- **Two Grey Hills**: natural undyed wool (white, greys, browns, black); one or two **central serrated/stepped diamonds** plus **four corner blocks**, fine dense detail, a dark border.
- **Ganado**: deep red ground with black, white and grey central diamond(s).
- **Storm pattern**: a central rectangle connected by **zigzag "lightning" lines** to four corner rectangles, with stepped "water bug"/terrace motifs.
- **Stepped terraces**, serrated diamonds (eye-dazzler era: many nested serrated diamonds), banded chief blankets (stripes + blocks).

**Respect:** the weaving tradition is living and commercially important to Navajo weavers. Use only generic stepped/serrated geometry; never Yei figures or sandpainting imagery; call it "terraços (inspirado em tecelagem navajo)".

**Palette:**
| Colourway | Ground | Main | Dark | Accent |
|---|---|---|---|---|
| Natural (Two Grey Hills-like) | #EDE6D8 | #9A958C | #1E1B19 | #5B4636 |
| Red (Ganado-like) | #9B1E1E | #1E1B19 | #EDE6D8 | #8E8A84 |
| Storm muted | #D8CBB3 | #3B3B3B | #8E2A22 | #6E7B8C |

**Shader mapping:** serrated diamond = L1 distance on the woven grid with a saw-tooth added to the outline: `d1 = |x|+|y|` quantised; serration = the stepping itself at step size ~2 cm. Nested diamonds = onion `fract(d1/w)`. Corner blocks = boxes at `±(hx-a, hy-b)`. Lightning = zigzag polyline SDF (`segment` min over 4–6 segments) between centre box and corner boxes.

### 2.7 Mapuche (Chile/Argentina) and Andean textiles

**Mapuche weaving:** done on vertical looms, with techniques such as **ñimin** (design produced by crossing warp and weft — a technique, not a motif) and **trarün** (ikat-like resist dyeing). Characteristic visual vocabulary: **stepped rhombuses and stepped crosses**, nested rhombuses, zigzags, all in vertical bands or columns; strong palette of **black, white, red**, sometimes natural browns, indigo or green. The **lukutuwe** motif (often described as a kneeling figure, linked to the religious sphere and the first human being) has religious meaning — **do not use it as decoration**; use the generic stepped rhombus/cross instead.

**Andean step-fret (greca / xicalcoliuhqui in Mesoamerica):** a staircase of 3+ steps joined to a hook or spiral; read variously as water, waves, terraces. Used as continuous borders. Pre-Columbian Peruvian examples exist (e.g. Inka-attributed fragment, Carlos Museum).

**Palette:**
| Colourway | Ground | Main | Light | Accent |
|---|---|---|---|---|
| Mapuche classic | #1C1A1A | #9E1F24 | #EEE8DC | — |
| Natural | #EEE8DC | #3A2C24 | #8A6A50 | #9E1F24 |
| Andean bright | #9E1F24 | #1F3A5F | #F0E6D2 | #E2A72E, #3F7A4A |

**Shader mapping:** recipe 4.6: **bitmask motifs on the woven grid** (the motif is literally a small pixel-art grid, like the loom), mirrored with pmm to save bits; step-fret border repeated along the border's along-coordinate.

### 2.8 Indian dhurrie (cotton flatweave)

**Layout:** **stripes** are by far the most common (bands across the width, varied widths, sometimes with small geometric bands inside); then simple geometrics (lozenges, chevrons, medallion on striped ground). Flat, matte, reversible. Panja = the claw-shaped beater.

**Palette:** historical red, orange, indigo, green; modern indigo + white.
| Colourway | Colours |
|---|---|
| Indigo & white | #2B3F73, #F2EEE4, #6F86B5 |
| Rajasthan | #B5452E, #D9752B, #2B3F73, #F2EEE4, #4F7A4A |
| Pastel modern | #E8A8A0, #F2E2C4, #9CB8C9, #F7F3EA |

**Shader mapping:** stripe sequence like a 1-D sett (array of (width, colour)), mirrored; optional thin chevron band. Cheapest of all; ideal replacement for current "pano" when a calmer rug is wanted, and great on runners.

### 2.9 Scandinavian rya (and röllakan flatweave)

**Rya:** long-pile knotted rugs from Sweden/Finland; originally utilitarian (boat covers), later Baroque-floral, then mid-century modern abstract (1950s–70s: EGE Rya, Märta Måås-Fjetterström): **large soft colour fields**, concentric organic forms, sunbursts, colour gradients made by mixing yarn colours in each knot.
**Röllakan:** flatweave, crisp geometric (diamonds, stepped bands) — Måås-Fjetterström revived it.

**Palette (mid-century):** #D8A23A mustard, #C9622F burnt orange, #6E7B3A olive, #2F6B6B teal, #4A3426 brown, #E9DFC9 cream.

**Shader mapping:** the existing `felpudo` (shag melange) becomes rya: low-frequency domain-warped contour bands (`fract(gnoise(p*0.8)*5)` quantised into 4–5 colour levels) + per-fibre yarn mixing (high-frequency hash picks between two neighbouring palette colours near band edges → the characteristic soft dithered transition). `pile_k = 1`.

### 2.10 Japanese patterns (wagara)

- **Seigaiha** (blue sea waves): overlapping fans of concentric semicircles in offset rows. Wish for calm, continuity.
- **Asanoha** (hemp leaf): six-pointed star lattice built on a triangle/hex grid; wish for healthy growth (children's clothes).
- **Shippo** (seven treasures): same-size overlapping circles, offset by half a cell; lens-shaped petals.
- **Kikko** (tortoiseshell): hexagon tessellation, often double-lined with a small flower inside; longevity.
- Also: **ichimatsu** (checker), **yagasuri** (arrow feathers), **uroko** (triangle scales), **sayagata** (interlocking fret).

**Palette (aizome indigo + accents):**
| Colourway | Ground | Line | Light | Accent |
|---|---|---|---|---|
| Aizome | #233A5E | #F2EFE6 | #3E5F8A | — |
| Bengara | #A2402E | #F2E9DA | #C99A3A | — |
| Matcha | #8A9A5B | #F4F0E4 | #4F5E37 | #C8452D |
| Sakura bath | #F3D9D6 | #FFFFFF | #C98C94 | #6E8CA8 |

**Shader mapping:** seigaiha = recipe 4.7; asanoha = triangle grid lines + lines from each triangle's centroid to its three vertices (p6m fold → just 2 segments in the fundamental triangle); shippo = `min` over the 4 nearest lattice points of `abs(length(q-c) - L/√2)` (circles through the cell centres → lens petals); kikko = hex grid `hex_cell`, hexagon SDF outline doubled, optional 6-petal flower.

---

## 3. Colour

### 3.1 Value first, hue second

At 40–80 px on screen, a pattern is read by its **value (lightness) structure**, not its hues. Rules:
- Design every rug as a **3-value map**: dark (OKLab L ≈ 0.30–0.42), mid (≈ 0.50–0.65), light (≈ 0.80–0.92). Assign every layer (field, medallion, border, outline, accent) to one of these before choosing hues.
- **Motif vs. its immediate ground: ΔL ≥ 0.20** (OKLab) for anything that must read; ≤ 0.08 for "tone-on-tone" texture that should be felt, not seen (e.g. Beni Ourain inner marks, abrash).
- **Outlines**: traditional rugs outline motifs in a contrasting value (ivory line around a navy medallion on red). A 1.5–2 px light or dark outline is the single most effective readability trick.
- Test: render the rug in greyscale (`dot(col, vec3(0.299,0.587,0.114))`). If the pattern disappears, the palette is wrong.

### 3.2 Proportions and saturation

- **60-30-10** (from interior design; visual weight, not pixel count): field 60%, secondary structure 30%, accent 10%.
- **Saturation inversely to area**: big areas muted (chroma low-mid), small accents saturated. Natural-dye palettes are naturally like this; neon fields look cheap.
- **Hue shift along value**: darks slightly cooler/bluer, lights slightly warmer (ivory, not white). This is what makes natural-dye palettes feel harmonious. Pure white `#FFFFFF` and pure black are avoided (use #F2EEE4-ish and #1E1B19-ish).

### 3.3 Colourways (3–4 per design)

- Keep the **same value map**, rotate hues: e.g. Persian madder (red field / navy medallion / ivory / gold) → indigo ground (navy field / red medallion / ivory / sage) → faded (rose / slate / cream / straw).
- One "faded/vintage" colourway per traditional design: raise L by ~0.1, cut chroma by ~40%. Very fashionable in real interiors and reads cozy.
- Harmony schemes that work for rugs: **analogous + one complement accent** (Persian, Ushak), **two-colour + neutral** (aizome, Beni Ourain, gingham), **triad muted** (Kazak, kilim, rya).
- Store palettes per kind in `Rug.KIND_LOOK` as arrays; pick colourway by an index or by seed.

### 3.4 Scale for readability (isometric, ~40–80 px motifs)

- Measure `px_per_m` (≈ 1 / pw, see §4.1) at the default zoom and design for it. At most **three scales** of detail per rug:
  1. structure (medallion, bands, lattice): 25–60% of the short side;
  2. motifs: ≥ 40 px (≈ 0.2–0.35 m on a 1.4 m rug at typical zoom);
  3. details (outlines, guard stripes, dots): **≥ 2 px** (≈ 1.5–2 cm). Anything smaller must fade to average (band-limit).
- Borders: guard stripes ≥ 2 px each; main border 8–14% of the short side.

### 3.5 Game-specific constraints

- **Dirt must read on the rug.** The shader darkens toward brown-grey and paints mud blotches (L ≈ 0.25–0.35). Fields darker than OKLab L ≈ 0.35 hide dirt; prefer mid-light fields, keep dark colours for motifs/borders. For dark-field colourways (indigo ground, Mapuche black) accept that dirt reads mainly on the light motifs, or lighten the field slightly (#1B2A44 → #263955).
- **Wet**: the wet tier multiplies by ~0.32 and saturates; very saturated reds go almost black when wet — fine, but check that wet/dry edge still reads on the field colour.
- **Stage lighting**: lavender ambient + golden low sun + AgX. Purple fields merge with the stage; strongly saturated oranges get pushed by the golden light. Slightly cooler, slightly muted palettes survive best.
- **Soap pink** (`rich * vec3(0.32, 0.13, 0.22)`): avoid pink/rose fields as the only colour on bathroom rugs, or soap won't read; give "Sakura bath" a white/blue motif.

### 3.6 Optional: OKLab/OKLCH for palette math

Mix and generate colourways in OKLab (Ottosson) rather than RGB: perceptually even lightness, so "same value, new hue" is literally `L` fixed, `h` rotated. Can be done offline (GDScript) when building `KIND_LOOK`; no shader cost.

---

## 4. Practical shader recipes

### 4.1 Shared infrastructure (do this first)

```glsl
// in fragment(), ONCE, before any branch (derivatives must be in uniform control flow):
float pw = max(length(fwidth(lp)) * 0.7071, 1e-5);   // metres per pixel (footprint)

// coverage of a filled SDF (d<0 inside), d in metres: box-filtered step
float fill(float d, float pw) { return clamp(0.5 - d / pw, 0.0, 1.0); }
// stroke of half-width w around the zero line
float stroke(float d, float w, float pw) { return fill(abs(d) - w, pw); }
// for fields not in metres (angles, warped coords), let the GPU measure them:
float fill_auto(float d) { float w = max(fwidth(d), 1e-6); return clamp(0.5 - d / w, 0.0, 1.0); }
// band-limit: fade detail of period `period_m` when it gets under ~3 px
float detail(float period_m, float pw) { return smoothstep(0.33, 0.15, pw / period_m); }
// border bands from ed with pixel AA (replaces band())
float ring(float ed, float a, float b, float pw) { return fill(max(a - ed, ed - b), pw); }
```
Notes:
- `pattern` is a uniform, so `if (pattern == k)` branches are uniform: fwidth inside them is OK. But per-pixel branches (hash tests, loops with `continue`) are not: compute derivatives outside them (that is why `pw` is computed once).
- Pass `pw` into `kind_col(p, ed, pw)`.
- **Palette**: extend to 5–6 colours: `uniform vec3 pal[6] : source_color;` (verify the Godot 4.7 hint on arrays; otherwise six named uniforms). Map layers by index so colourways are pure data.
- **Seed**: `uniform float seed = 0.0;` per rug.
- **Woven grid quantisation** (gives authentic stepped edges for kilim, Kazak, Navajo, Mapuche): `vec2 g = (floor(p / STEP) + 0.5) * STEP;` then evaluate motifs at `g` instead of `p`. STEP ≈ 1.5–2.5 cm (≥ 2 px). Then AA the step edges with `fill` on a box distance to the cell (or simply accept the 1-px hard step; with STEP ≥ 3 px it reads as weaving).
- **Bitmask motifs** (pixel-art on the woven grid): `const uint M[8] = uint[8](...);` bit `(M[y] >> uint(x)) & 1u`. Fold with `abs` so an 8×8 mask makes a 15×15 symmetric motif. Godot shading language supports `uint` and bit ops.
- **Rect border along-coordinate** (for border motifs that travel around the rug): for a rect rug, `bool side = (hx - abs(p.x)) < (hy - abs(p.y)); float u = side ? p.y : p.x;` and the across-coordinate is `ed`. Mirror at the diagonal gives mitred corners (authentic; real rugs often have imperfect corners). For round rugs `u = atan(p.y,p.x) * R`. For other outlines use only stripes (no along-motif).
- **Abrash** (apply to traditional kinds): `col *= 1.0 + 0.06 * (vnoise(vec2(p.x * 1.2 + seed, 0.5)) - 0.5);`

### 4.2 Cost scale

Relative to the existing fragment (fabric, dirt, wet, foam ≈ "1.0"):
- **Cheap** (+5–15%): stripes, checks, tartan twill, seigaiha, Beni Ourain, dhurrie.
- **Medium** (+15–35%): Persian, kilim, Islamic star, Andean bitmask, Bauhaus, duck.
- **Heavier** (+35–70%): Memphis (3×3 neighbours × shape), suminagashi (~20 inverse ops), sinuous runner (the band loop already exists; only a few ops extra).
Rugs cover a small part of the screen in a Forward+ scene; all of these are affordable. Avoid loops > 32 iterations.

### 4.3 Persa Medalhão (inspired by Persian city rugs) — medium

```text
coords: s = min(size)/2; hx,hy = size/2; q = p
1 borders by ed (from outside in), bw = 0.12*s*2 (main border width):
  outer guard: ring(ed, 0.010, 0.022) light; ring(ed, 0.026, 0.034) accent
  main border band [g, g+bw]: border colour
     vine: t = (ed - (g+bw/2)) / (bw/2); u = along-coordinate (4.1)
           vine_d = (t - 0.45*sin(2π u / L)) * bw/2        // L ≈ 1.2*bw
           stroke(vine_d, 0.008) light
     rosettes at vine peaks: cell = round(u/(L/2)); c = centre at (cell*L/2, ±0.45);
           polar_fold n=6 petals, ellipse petal → accent; centre dot dark
  inner guard: two thin lines (light, accent)
2 field (inside inner guard): field colour + herati-like lattice (cmm):
     w = rot45(p)/F (F ≈ 0.16 m); cq = fract(w)-0.5; cq = abs(cq)
     lattice line: stroke(min(cq.x,cq.y)*F, 0.004)  (tone-on-tone, ΔL ~0.08)
     at cell centre: small rosette (polar n=8, r ≈ 0.25F) accent
     4 lancet leaves: ellipse at (0.3,0.3)F rotated 45°, after abs-fold → 1 SDF
     → multiply all field detail by detail(F, pw)
3 medallion at centre: polar_fold(p, 16, mirror)
     outline r_m(a) = R*(1 + 0.10*cos(8a) + 0.03*cos(16a)), R ≈ 0.45*hy
     elongate: evaluate in q = p * vec2(hy/hx_field*1.0, 1.0) for an oval medallion on long rugs
     layers (onion): fill(d) medallion colour; stroke(d, w) light outline (double line: abs(abs(d)-w1)-w2)
     inner 8-point star (two boxes union, polar n=8) field colour; centre rosette accent
     pendants: small medallion copies (scale 0.3) at (±(R+0.1), 0) along the long axis, joined by a short stem
4 spandrels: qc = abs(p) - field_half (corner-relative); evaluate the medallion SDF
     at qc with scale 1.4, masked to inside the field → quarter medallions in the 4 corners
5 abrash
colour roles: field = pal0 (60%), medallion+main border = pal1 (30%), lines = pal2 (light), accents = pal3/pal4
```
Pitfalls: on round/oval/heart outlines drop the spandrels and the vine (use stripes only). Keep the outline strokes ≥ 2 px or merge double lines into one at far zoom (`detail`).

### 4.4 Kilim Anatoliano (inspired by Anatolian flatweave) — medium

```text
STEP = 0.02 m (woven grid); g = (floor(p/STEP)+0.5)*STEP
bands along the length: bl = 0.36 m; k = floor(g.x/bl); x = g.x - (k+0.5)*bl
band type = k mod 3: 0 = big motif band, 1 = narrow hook band, 2 = stripe band (with mirrored order so ends match)
big motif (pmm, q = abs(vec2(x, g.y wrapped every 0.36 m))):
   L1 = q.x + q.y                       // stepped diamond automatically (grid)
   nested: ring index = floor(L1 / 0.04) → alternate pal1 / pal2 / pal3 (onion of 3-4 rings)
   hooks: on the outer ring, a small 2x1-step box at each of 4 tips offset outward and turned sideways (çengel)
   eye (göz): centre: if L1 < 0.03 → pal4; L1 < 0.015 → pal0
   elibelinde-like option: build with 3-4 boxes in the abs-folded quadrant (arms = boxes at hips)
hook band: zigzag: y' = g.y - 0.03*abs(fract(g.x/0.08)*2-1) quantised; stroke as 1-step line
stripe band: 3 stripes of 1-2 steps
edges: plain end stripes on the short ends (kilims have plain/ striped ends with warp fringes)
```
Pitfalls: current version stepped by 9 levels per 0.33 m (3.7 cm) then colour-cycled every level → noisy. Use few rings (3–4), each ≥ 2 steps wide. Do NOT AA the stepped edges with soft smoothsteps (they are the weave); just ensure STEP ≥ 3 px.

### 4.5 Beni Ourain (inspired by Moroccan Berber) — cheap

```text
w = p + 0.025*vec2(gnoise(p*3+seed), gnoise(p*3+seed+7))-0.0125   // hand-drawn wobble
u = vec2(w.x/1.0 + w.y/0.62, w.x/1.0 - w.y/0.62) / 0.42          // tall lozenges (cmm), ~0.42 m cells
c = floor(u); f = fract(u)
d_line = min(min(f.x, 1-f.x), min(f.y, 1-f.y)) * cellMetres
lw = 0.012 + 0.008*gnoise(p*5)                                    // uneven line width
col = mix(cream, dark, fill(d_line - lw, pw))
per-cell (hash h of c+seed):
   h < 0.25: inner smaller lozenge outline (L1 of f-0.5 vs 0.25)
   h < 0.40: X (two diagonal strokes)
   h < 0.50: 3 dots
   else empty
no border (pattern runs off the edge); optional: a band of 2 thin lines at the short ends only
pile_k = 1 (shag), fibre noise stronger; slight warm/cool melange in the cream
Azilal colourway: per-cell hash picks the inner motif colour from 3 brights; a few cells fully filled
```

### 4.6 Greca Andina / Mapuche (inspired; stepped rhombus + step-fret) — medium

```text
STEP = 0.02; grid coords G = floor(p/STEP)
layout: field split in vertical columns along the long axis (3 or 5 columns), alternating ground colour (black/white or red/black)
column motif: stepped rhombus chain: q = abs(G - centre); L1 = q.x+q.y; nested rhombus rings (onion of 2 steps)
   alternate filled / outlined rhombus per row (hash-free: parity of row)
   stepped cross variant: min(box(q, (a,b)), box(q, (b,a))) on grid
border: step-fret (greca) as an 8x8 bitmask repeated along the border along-coordinate u:
   M rows (bit 1 = motif), mirrored every other repeat (pg glide) so frets alternate direction
   e.g. stairs of 3 steps climbing to a hook spiral — draw it on paper on an 8x8 grid first
colours: black #1C1A1A, red #9E1F24, white #EEE8DC (+ natural brown)
```
Respect: no lukutuwe figure; comment "inspired by Mapuche and Andean geometric weaving".

### 4.7 Seigaiha (inspired by Japanese wave pattern) — cheap

```text
R = 0.14 m (fan radius); rows spaced R/2, alternate rows offset by R
u = p / R; j0 = floor(u.y * 2)
best = none
for j in j0-1 .. j0+1 (back to front; front rows overlap back rows):
   for i in two nearest x centres of row j (offset 0.5 on odd rows):
      c = vec2(i + 0.5*mod(j,2), j*0.5); d = length(u - c)
      if (d < 1 && u.y >= c.y - small) best = (c, d)   // the front-most covering fan wins
ring = fract(best.d * 4)                 // 4 concentric arcs per fan
col = ground; col = mix(col, line, stroke((ring-0.5)*R/4, 0.18*R/4))
outer rim of each fan: thicker light stroke at d = 1 (separates fans)
border: plain band in ground colour + one guard line
```
Bathroom variant (replaces "banheiro"): pastel ground, white arcs; great with round rugs too (still the same planar pattern).
Pitfalls: rings at R/4 ≈ 3.5 cm need ≥ 5 px; band-limit `ring` with `detail(R/4, pw)`.

### 4.8 Xadrez Escocês — tartan with real sett and 2/2 twill — cheap

```text
SETT (original, symmetric, threads): K/4 R28 K6 G20 K6 Y/4  (pivots K and Y, mirrored)
TPM = threads per metre at game scale: choose so the full repeat ≈ 0.45 m (sum*2 / 0.45)
thread index: ix = floor(p.x*TPM); iy = floor(p.y*TPM)
colour of thread n (same for warp and weft):
   t = mod(n, 2*T)  (T = sum of counts, pivots counted once); if t >= T: t = 2T - 1 - t
   walk the count array (≤ 8 entries) → colour index
twill: top = mod(ix + iy, 4) < 2 ? warpColour(ix) : weftColour(iy)
band-limit: thread size is ~1-2 mm = far below a pixel → do NOT render threads directly.
   Render at stripe level: colour = 0.5*(warpColour(x) + weftColour(y)) where stripes differ (the twill mix average)
   and add the diagonal twill only as a faint luminance ripple: 1 ± 0.04*sin(2π(x+y)*TPM/4)*detail(4/TPM, pw)
   stripe edges AA: box-filter the step between stripes with pw (IQ filterable stripes)
border: none (tartan rugs are usually bound with a solid tape) → a 3 cm solid band in the darkest colour
colourways: red (R #A71E2A, K #1A1A1A, G #1F4D35, Y #E0B53A), dress (W #EDE8DC replaces R), hunting (G-dominant), blue (B #1D2B4A)
```
"Xadrez" in pt-BR also means checkerboard: use 4.9 for that.

### 4.9 Quadriculado — gingham / buffalo / checkerboard — cheap

```text
P = 0.09 m (gingham check), 0.18 m buffalo
sx = filtered square wave of p.x/P (IQ box-filtered: integral of step), sy likewise   // 0..1 coverage
gingham: col = mix(white, c, 0.5*(sx + sy))      // 0 white, 0.5 mid tone, 1 full colour
buffalo: col = mix(mix(c0, c1, sx), mix(c1, c2, sx), sy) with c2 = darkest (black)
checker: k = 0.5 - 0.5*filteredSign(p.x/P)*filteredSign(p.y/P)   // IQ checker filtering
optional thin windowpane line every 4 checks
border: solid band (darkest) + one light guard line
```
Pitfall: never `step(fract())` — use the box-filtered version; checks at an angle in iso view alias badly otherwise.

### 4.10 Patinho — one centred duck illustration — medium

```text
q = p / s  (s = short half side), duck size ≈ 0.6 (60% of short side); flip x by seed so ducks face either way
body   = ellipse(q - (0.00,-0.05), (0.42, 0.26))
tail   = rotated ellipse/triangle at (-0.38, 0.08), tip up (round the tip)
head   = circle(q - (0.25, 0.25), 0.17)
duck   = smin(smin(body, head, 0.08), tail, 0.06)
wing   = ellipse(rot(-0.3)*(q - (-0.05, 0.0)), (0.20, 0.11)); wing line = stroke(wing, 0.012) in a darker yellow
beak   = smin(ellipse(q-(0.43,0.22),(0.09,0.04)), ellipse(q-(0.42,0.20),(0.08,0.03)), 0.02)
eye    = circle(q-(0.29,0.29), 0.028) + white highlight dot (0.010) offset up-right
cheek  = circle(q-(0.22,0.20), 0.04) soft pink, 50%
outline: stroke(duck, 0.012*s-scaled) navy (a single clean outline = illustration look)
water: 3 ripple arcs below the duck: abs(length((q - (0,-0.25))*vec2(1,2.2)) - r_k) - w, only where q.y < -0.25, r_k = 0.55,0.68,0.80, alternating lengths (clip by |q.x|)
field: baby blue #BFDDEB with a very faint seigaiha or dot texture (ΔL 0.05)
border: scalloped edge: ring + scallops = circles along the along-coordinate, white #F4F8FA, outer band #7FB3CF
colours: duck #F5C842, wing line #D9A21F, beak #EE8A2E, outline/eye #23324A, cheek #F2A1A1
```
Pitfalls: the AA width must be in metres → multiply SDF results by `s` before `fill(…, pw)` (or use `fill_auto`). Eye ≥ 4 px. Works on rect, round, oval, cloud, heart (the duck fits the centre of all of them).

### 4.11 Corredor Sinuoso — stripes that follow the curve (band shape) — medium

Coordinate setup (the key): turn the centerline into **along/across coordinates**.
```text
GDScript (Rug.gd, when building band_pts): also upload band_s[64] = cumulative arc length at each point, band_len = total
shader, in the band loop of edge_dist (shape 3), also keep: best index i, its h, and the sign:
   side = sign(cross(ab, p - pa))            // which side of the centerline
   along s = band_s[i] + h*length(ab)
   across t = side * best                    // signed, in metres, -band_hw..band_hw
   (return them via out params or recompute in kind_col with the same loop)
   NOTE: today the loop skips segments by an x-range test with `continue`; band_s makes s independent of that
tn = t / band_hw                             // -1..1 across
```
Pattern in (s, tn):
```text
1 border stripes parallel to the edge (they bend with the rug automatically):
   |tn| > 0.86 → border colour; guard lines at |tn| = 0.78 and 0.92 (stroke, width in metres → AA with pw)
2 inner field: braid of two ribbons (guilloché braid):
   θ = 2π s / λ (λ ≈ 3.2*band_hw)
   y1 =  0.5*sin(θ), y2 = -0.5*sin(θ)
   d1 = (tn - y1)*band_hw, d2 = (tn - y2)*band_hw
   AA: use fill_auto on d (the sine slope changes the true width) or divide by sqrt(1+(0.5*band_hw*2π/λ*cos θ)²)
   over/under: at crossings (sin θ ≈ 0), ribbon 1 on top when cos θ > 0, ribbon 2 otherwise
       → draw the bottom ribbon first, then the top one with a 1-px dark edge ("shadow") = interlace look
   fill the lens-shaped spaces between ribbons with small dots at θ = π/2 + kπ (one dot per lens)
3 optional third layer: thin wave stripes in the ground that echo the ribbons: fract(tn*3 + 0.3*sin(θ)) tone-on-tone
4 ends (s < 0.08 or s > band_len - 0.08): plain end band + fringe hint (thin light stripes across, i.e. along s)
palette: ground pal0 (60%), ribbons pal1/pal2 (30%), border pal3, dots/edges pal4
```
Pitfalls:
- **Curvature**: if band_hw > local radius of curvature of the centerline, the inside of the bend folds over (t ambiguous) → keep the centerline's min radius ≥ 1.2*band_hw when generating band_pts.
- **Seams at polyline joints** on the inner side of bends: s jumps a little where the nearest segment changes; with 64 smooth points it is invisible; do not compute fwidth of s across that seam (use `pw` for metric AA, or clamp `fwidth(s)` to ≤ 4*pw).
- λ should be an integer fraction of band_len for a clean end: `λ = band_len / round(band_len / λ0)`.
- Cheap: the loop already exists; the extra cost is a few ops.

### 4.12 Bauhaus — geometric composition — medium

```text
N = clamp(round(2*s / 0.35), 3, 6) cells across the short side; cell size C = 2*s/N (square cells, rug long side gets more)
c = floor(p/C); q = fract(p/C) - 0.5; h = hash(c + seed); rotate q by 90°*floor(h*4)
type = floor(hash(c+seed+1.7)*6):
  0 quarter circle: fill(length(q-(-0.5,-0.5)) - 1.0)
  1 half circle on edge: fill(length(q-(0,-0.5)) - 0.5)
  2 circle: fill(length(q) - 0.36) (+ optional ring)
  3 diagonal split: fill(q.x + q.y)
  4 three stripes: fill(abs(fract(q.y*3)-0.5)-0.25) (band-limited)
  5 concentric quarter rings: rings of length(q+0.5)
bg = pal[ib], fg = pal[(ib+1+floor(h2*3)) % 4]  (never equal)
grout: stroke(min(0.5-abs(q.x),0.5-abs(q.y))*C, 0.006) ivory → gives a framed, "printed" look
border: 1 solid band + 1 guard
palettes: Bauhaus primary muted (#C8452D, #2F5D8C, #E2B33C, #1E1B19 on #EFE8DA), Terracotta modern (#C9705A, #E8C9A6, #2F4F4F, #F3EDE3), Pastel (#E8A8A0, #9CB8C9, #E9D59A, #F7F3EA, #4A4A4A)
```
Pitfalls: keep 2 colours per cell; constrain neighbours (optional: if left neighbour has same bg, rotate index) so no big same-colour blobs.

### 4.13 Memphis — geometric-organic overlapping random shapes — heavier

```text
ground: pastel (pal0); layer A (cheap organic): Bacterio-like squiggles:
   n = gnoise(p*4 + seed); stroke((n - 0.5)/max(fwidth(n),1e-4)*pw ..) → black squiggles, sparse (only where gnoise2 > 0.6)
layer B (shapes): jittered grid, cell G = 0.22 m, 3x3 neighbour loop:
   for each neighbour cell n: h = hash(n+seed); if h < 0.35 continue (sparse)
      centre = (n + 0.5 + (hash2(n)-0.5)*0.6)*G; size = G*(0.25..0.55); angle = hash*2π
      type by hash: circle, ring, triangle (outline), squiggle (|y - a sin(kx)| - w, |x|<L), half-moon (circle minus circle), dot cluster (3 dots), hatch block (box ∩ stripes)
      colour = pal[1 + floor(hash*4)]  (black, coral, teal, yellow, lilac)
      keep the shape with the highest h that covers the pixel (painter's order)  → overlaps look intentional
   shadow: optional offset copy (shape SDF at q - (0.01,-0.01)) in black at 100% → classic Memphis flat drop shadow
border: thin black line + pastel band
palettes: Memphis classic (#F7E7CE ground, #1A1A1A, #FF6F59, #2EC4B6, #FFD23F, #B8A1D9), Muted 80s (#EFE6DD, #2B2B2B, #E07A5F, #81B29A, #F2CC8F), Mono+1 (#F4F1EA, #1A1A1A, #E04E39)
```
Pitfalls: loops with `continue` = non-uniform flow → compute pw outside; shapes must be ≥ 40 px; limit 9 neighbours × 1 shape (no inner loops).

### 4.14 Suminagashi — organic marbling — heavier

```text
ops list (constants or generated in GDScript into a small uniform array):
   12-18 ink drops: (centre C_k, radius r_k, colour index) placed roughly along a few clusters
   2 tine strokes: line through B with direction M, z (displacement), u (sharpness)
per pixel: P = p (metres)
for k from last op down to first:
   if op is tine:  P = P - z*pow(u, abs(dot(P-B, N))/scale)*M       // inverse stroke
   if op is drop:  v = P - C; L2 = dot(v,v)
                   if L2 < r²: colour = drop colour; done
                   P = C + v*sqrt(1 - r²/L2)                          // inverse drop push
if never inside a drop: colour = paper colour
rings look: drops alternate two/three colours and are dropped repeatedly at the same few centres → concentric rings
AA: the boundary test is binary → use the distance (sqrt(L2) - r) mapped through the accumulated scale; simplest: fill_auto(sqrt(L2) - r) at the hit
palettes: Ink (#F3EEE3 paper, #23324A indigo, #8E2A24 red, #2B2B2B sumi), Sea (#EEF3F2, #2F6B6B, #9FC5C0, #1D2B4A), Sunset (#F4EBDD, #C9622F, #E2B33C, #6E4A6B)
```
Pitfalls: ~20 ops × few ALU = fine; seed the layout per rug; keep ring widths ≥ 2 px (drops radii differ by ≥ 2 cm). Very elegant on round and blob rugs.

### 4.15 Extras (short)

- **Estrela Islâmica (star-and-cross, p4m)** — medium: cell L = 0.3 m; `q = abs(fract(p/L)-0.5)`, `if (q.y>q.x) q=q.yx`; star8 = `min(box(q, a), box(rot45(q), a))` at the cell centre, a ≈ 0.27; crosses appear between stars. Strapwork: `stroke(star8, 0.012)` as a light band with dark edges (`stroke(abs(star8)-0.012, 0.003)`). Fill stars pal1, crosses pal2, ground (the band) pal3. Colourways: Alhambra (#1F4E79 star, #2E7D6B cross, #E8DCC2 band, #B5452E dots), Terracotta (#B5583A star, #E2C08D cross, #2B2B2B band, #4F7A6B dots), Blue-white (#2B4F86 star, #F2EEE4 cross, #9CB4D4 band, #1D2B4A dots).
- **Terraços (Navajo-inspired)** — medium: see 2.6.
- **Kazak** — medium: see 2.3; limited repetition of 2–3 hooked medallions.
- **Asanoha / Kikko / Shippo** — cheap: see 2.10.
- **Dhurrie listrado** — cheap: 1-D sett of (width, colour) mirrored; one inner band of small chevrons.
- **Rya** — cheap/medium: see 2.9.
- **Espinha-de-peixe (herringbone)** — cheap: §1.11, a calm "office/living room" rug in two close values (ΔL 0.1).
- **Truchet labirinto** — cheap: §1.6, two colours, rounded arcs, colour flip by cell parity.

### 4.16 Mapping to current pattern IDs (suggestion for the coordinator)

| ID | Now | Becomes |
|---|---|---|
| 1 persa | lobed disc + diamonds | 4.3 Persa Medalhão |
| 2 indiano | mandala rings | Dhurrie or a guilloché rosette medallion (round rugs) |
| 3 ingles | max-blended stripes | 4.8 Tartan with sett + twill average |
| 4 patinho | rows of tiny ducks | 4.10 one centred duck |
| 5 banheiro | dots + wave | 4.7 Seigaiha (pastel) or gingham |
| 6 felpudo | melange | Rya (2.9) or Beni Ourain (4.5) with pile_k = 1 |
| 7 pano | rag stripes | keep, but curated stripe palette (chindi dhurrie) |
| 8 kilim | 9-level diamonds | 4.4 Kilim |
| 9+ | — | Estrela, Greca, Quadriculado, Sinuoso (band only), Bauhaus, Memphis, Suminagashi |

---

## 5. Sources

Mathematics and shaders
- Inigo Quilez, 2D distance functions — https://iquilezles.org/articles/distfunctions2d/
- Inigo Quilez, Distance functions (operators) — https://iquilezles.org/articles/distfunctions
- Inigo Quilez, Domain repetition — https://iquilezles.org/articles/sdfrepetition
- Inigo Quilez, Filterable procedurals — https://iquilezles.org/articles/filterableprocedurals
- Inigo Quilez, Checkerboard filtering — https://iquilezles.org/articles/checkerfiltering/ and https://iquilezles.org/articles/morecheckerfiltering
- Inigo Quilez, Band-limiting — https://iquilezles.org/articles/bandlimiting/
- Inigo Quilez, Palettes (cosine palettes) — https://iquilezles.org/articles/palettes
- Ian Henry, Periodic spaces (domain repetition explained) — https://ianthehenry.com/posts/periodic-spaces/
- NVIDIA GPU Gems, ch. 25 Fast filter-width estimates — https://developer.nvidia.com/gpugems/gpugems/part-iv-image-processing/chapter-25-fast-filter-width-estimates-texture-maps
- The Book of Shaders, Patterns (ch. 9) — https://thebookofshaders.com/09/
- Wallpaper group (Wikipedia) — https://en.wikipedia.org/wiki/Wallpaper_group
- David Joyce, The 17 plane symmetry groups — https://nku.edu/~longa/classes/mat115/days/www2.clarku.edu/~djoyce/wallpaper/seventeen.html
- Craig S. Kaplan, Islamic Star Patterns (overview + Taprats) — https://cs.uwaterloo.ca/~csk/other/starpatterns/
- Craig S. Kaplan, Islamic Star Patterns from Polygons in Contact (GI 2005) — https://cs.uwaterloo.ca/~csk/publications/Papers/kaplan_2005.pdf
- Hankin's polygons-in-contact method (Bridges 2008) — https://archive.bridgesmathart.org/2008/bridges2008-21.html
- Eric Broug / Smarthistory, The complex geometry of Islamic design — https://smarthistory.org/the-complex-geometry-of-islamic-design
- Broug, Islamic Geometric Design (Thames & Hudson) — https://www.thamesandhudson.com/products/islamic-geometric-design
- Truchet tile (Wikipedia) — https://en.wikipedia.org/wiki/Truchet_tile
- Truchet-Smith tiles (Bridges 2024) — https://archive.bridgesmathart.org/2024/bridges2024-467.html
- Guilloché (Wikipedia) — https://en.wikipedia.org/wiki/Guilloche ; MathWorld Guilloché pattern — https://mathworld.wolfram.com/GuillochePattern.html ; Spirograph — https://mathworld.wolfram.com/Spirograph.html
- Aubrey Jaffer, Mathematics of marbling — https://people.csail.mit.edu/jaffer/Marbling/Mathematics
- Jaffer, Oseen flow in paint marbling — https://ar5iv.arxiv.org/html/1702.02106 ; Lamb-Oseen vortex and marbling — https://www.arxiv.org/abs/1810.04646
- Lu, Jaffer, Jin, Mathematical Marbling (IEEE CG&A 2012) — https://www.gwern.net/doc/cs/cellular-automaton/2012-lu.pdf
- Scottish Register of Tartans, Threadcount — https://tartanregister.gov.uk/threadcount
- Tartan (Wikipedia) — https://en.wikipedia.org/wiki/Tartan ; Tartan threadcounts — https://www.tartandictionary.org/posts/threadcounts/
- Björn Ottosson, OKLab — https://bottosson.github.io/posts/oklab/

Rug traditions
- Nazmiyal, Rug anatomy — https://nazmiyalantiquerugs.com/blog/rug-anatomy-what-are-the-different-parts-of-the-area-rug/
- Encyclopaedia Iranica, Carpets IV — https://www.iranicaonline.org/articles/carpets-iv/
- Oriental rug design elements — https://www.abc-oriental-rug.com/Oriental-Rug-design-elements.html
- Ushak carpet (Wikipedia) — https://en.wikipedia.org/wiki/Ushak_carpet
- The Met, 'Star Ushak' carpet — https://www.metmuseum.org/art/collection/search/445364 ; 'Medallion Ushak' — https://www.metmuseum.org/toah/works-of-art/08.173.13
- Kilim motifs (Wikipedia) — https://en.wikipedia.org/wiki/Kilim_motifs
- Kazak dealer descriptions (palette evidence, non-scholarly) — https://www.1stdibs.com/buy/kazak-medallion-rug
- Beni Ourain (dealer records, non-scholarly) — https://nazmiyalantiquerugs.com/tribal-geometric-diamond-pattern-shaggy-berber-moroccan-beni-ourain-rug-45396/
- Azilal (dealer listings, non-scholarly) — https://www.chairish.com/product/35652981/modern-abstract-azilal-rug-98-x-62-ft
- US Indian Arts and Crafts Board, Navajo weaving brochure — https://www.doi.gov/sites/doi.gov/files/uploads/iacb_navajo_brochure_2017_web.pdf
- Navajo weaving (Wikipedia) — https://en.wikipedia.org/wiki/Navajo_weaving ; Storm pattern — https://navajorug.com/pages/storm-pattern ; Collectors guide — https://www.indianpueblostore.com/pages/rugs-collectors-guide
- Mapuche textiles (Wikipedia) — https://en.wikipedia.org/wiki/Mapuche_textiles
- Memoria Chilena, La tradición textil mapuche — https://www.memoriachilena.gob.cl/602/w3-article-718.html ; Diseños y colores — https://www.memoriachilena.gob.cl/602/w3-article-95487.html
- Smithsonian Folklife, Casa de la Mujer Mapuche — https://festival.si.edu/articles/1994/casa-de-la-mujer-mapuche-weaving-identity-and-development-in-chile
- Xicalcoliuhqui / step fret (Wikipedia) — https://en.wikipedia.org/wiki/Xicalcoliuhqui ; Carlos Museum stepped-fret fragment — https://collections.carlos.emory.edu/objects/17939/fragment-with-stepped-fret-motif
- Dhurrie (Wikipedia) — https://en.wikipedia.org/wiki/Dhurrie ; Google Arts & Culture, Flat woven rugs of India — https://artsandculture.google.com/story/DQVRlmbixCYTKA ; Panja durries (Govt. of India) — https://handicrafts.nic.in/crafts/All_Crafts/Craft_Categories/Textile/Carpet_Rugs_and_Durries/panja_durries/PanjaDurriesWebPage.html
- Rya (Wikipedia) — https://en.wikipedia.org/wiki/Rya_(rug) ; Doris Leslie Blau, History of rya rugs — https://www.dorisleslieblau.com/the-history-of-rya-rugs/
- Nippon.com, Traditional Japanese patterns — https://www.nippon.com/en/japan-data/h00478/traditional-japanese-patterns.html
- NGV, Monyo: exploring traditional kimono patterns — https://www.ngv.vic.gov.au/essay/monyo-exploring-traditional-kimono-patterns/
- Tokyo Weekender, Wagara — https://www.tokyoweekender.com/art_and_culture/japanese-culture/wagara-japanese-patterns-and-what-they-mean/
- NGV, The rise and fall of Milan Memphis — https://www.ngv.vic.gov.au/essay/the-rise-and-fall-of-milan-memphis/
- It's Nice That, Nathalie Du Pasquier — https://itsnicethat.com/articles/nathalie-du-pasquier

Colour
- itch.io, 60-30-10 for game palettes — https://itch.io/blog/478705/a-short-recommendation-color-palettes-and-the-60-30-10-rule
- itch.io, Picking a colour palette for your game — https://itch.io/blog/1039646/picking-the-perfect-color-palette-for-your-game
- GameDev.net, Color palettes (hue shifting) — https://gamedev.net/tutorials/4964/
- Game Developer, Where colour meets design — https://www.gamedeveloper.com/design/where-colour-meets-design-colour-palettes-and-game-design
- Josef Albers, Interaction of Color (Yale University Press) — book.

Reliability note: the structural facts (Persian layout, Ushak types, kilim motif names, tartan notation, Navajo styles, dhurrie/rya history, wagara) come from museum, encyclopedic or government sources. Symbol *meanings* for Beni Ourain/Azilal and palette claims for Kazak come from dealer listings and should be treated as indicative only. Hex palettes in this document are my own curated approximations of natural-dye colours, not measured values.
