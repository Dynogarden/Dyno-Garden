# Funky Dino World 3D (Godot)

The first 3D build of Funky Dino World, following the design doc's build
order: one garden with dinos you can pet, carry, feed and train, their needs
and stats, the stat card, fruit trees, the pond, and saving.

## Open it

Open Godot 4.8 (installed with Chocolatey; type `godot` in a terminal),
choose **Import**, pick this folder's `project.godot`, then press ▶ (or F5).
Or run it straight from the project folder: `godot --path godot`.

## Play

- Tap a dino: pet it (its tail ball turns into a heart). Hold: a long pet.
- Double-tap a dino: zoom in with its card (Play, Paddle, Fly at the bottom).
  ← / → pick the previous / next dino, Escape or a tap on the grass zooms out.
- Drag a dino to carry it, right away or after holding (a long pet that moves
  `Tune.TOUCH.PET_THEN_CARRY_PX` turns into a carry); drop it in the pond and
  it paddles. Test: `--carry` / `--carry=hold`.
- Tap a tree or bush: the chosen dino bashes it and fruit falls on the grass.
  Tap fallen fruit to put it in the basket.
- The round menu button opens the wheel: tap a slice, or press the button,
  slide onto a slice and let go. Food: tap a fruit to feed the dino in view,
  ❮ ❯ (or tapping a dino) picks who, or drag a fruit onto any dino.
- Drag the grass (or rest the mouse at a side) to look around.
- Two fingers: pinch to zoom, twist to turn the view, slide up or down to
  tilt it. Placing or holding decor, a twist turns it.
- In races, one finger can hold 💨 boost while another taps the jump /
  stroke / dash button; in the Colosseum, mash 💤 with two fingers.

## Any screen: phones, tablets, computers, TVs

Everything is laid out from the room there is, every frame, so resizing the
window or turning a phone rearranges it at once; there's one layout that
adapts, never a separate phone version.

- `scripts/screen.gd` (the `Screen` autoload) sets the interface size: like
  1280 × 720 on a computer (and bigger on big screens, up to 3×), but never
  smaller than 0.75 of the browser's own pixel size, so text stays readable on
  phones and the layouts reflow instead (`Tune.SCREEN`). It re-fits when the
  window changes size or its pixel density changes (browser zoom, another
  monitor). `Screen.size()` is the screen in interface units, which every
  layout uses.
- Narrow screens (a phone held upright) see more to the sides: `Screen.fov()`
  widens the cameras' view partway (`FOV_KEEP_WIDTH`).
- The garden HUD (`hud.gd` `_layout`): the black frame round the edge with
  coins and messages at the top and the colored strip at the bottom, Shop and
  Decorate top left, the level bar top right, the wheel button on the strip,
  trays above it (scrolling if taller than the room). See "The interface".
  `hud.open_space()` is the part of the
  screen nothing covers; the zoomed-in camera puts the dino in its middle and
  backs off to fit it (`Tune.CAMERA.FOCUS_VIEW` / `FOCUS_VIEW_W`).
- The dino card (`card.gd` `fit`) docks on the left when there's room
  (`CARD_SIDE_ROOM`), shrinking a little on short screens (not below
  `CARD_MIN_SCALE`; the stats scroll instead), else along the bottom above
  the menu (phones held upright). ❮ ❯ in its header switch dinos.
- Races, the Colosseum and the fortune tent place their parts the same way
  each frame (`_layout` / `_fit`); rows of buttons wrap (HFlowContainer).
- Touch: `Screen.touch` is true while fingers are used (mouse hover effects
  and edge panning are off then; buttons drop keyboard hints like "(Space)",
  `Screen.key_hint`, and shrink their words to fit, `Screen.fit_text`).
  Godot turns the first finger into the mouse; buttons registered with
  `Screen.multi_touch` can also be pressed by a second finger (they must
  listen to `button_down`, and held ones are read with `Screen.held`).
- Test any size: `--resolution 750x1624` (before `--`) plus `--dpr=2` (after
  `--`) pretends to be a phone; the in-app browser's mobile preset works too.

## The interface

Built from the owner's reference and draft (`concepts/ui/`).

- `scripts/ui.gd` (`Ui`): the look. `INK`, the owner's button colors (`BLUE`,
  `PINK`, `PURPLE`, `PEACH`, plus `MINT`, `LEMON`) and the brighter `HOT`
  version of each; `Ui.box` (two big and two small corners), `Ui.pill`
  (slanted buttons), `Ui.dot`, `Ui.heading`, and `Ui.theme()`, which every
  screen uses.
- The chunky lettering is `fonts/title.ttf`, made by
  `python godot/tools/make_title_font.py` from strokes drawn in that script
  (`ROUND` softer corners, `PEN` thicker). To use another font, save its .ttf
  as `fonts/title.ttf`; nothing else changes. Small text is still Gaegu.
- `scripts/hud_parts.gd`: the frame (long messages hang down from the top
  bar), the level bar (the stat trained last, or its best), the menu button,
  the strip's buttons (`hud._strip_words`: what they do now), little bars.
- `scripts/wheel.gd` (`Wheel`): the round menu. Only the wheel itself takes
  touches, so the garden stays live around it. `hud._wheel_items` lists each
  wheel (main, dinos, food, gardens, settings), `hud._on_wheel` does what's
  picked. More than 8 things get a "More" slice; fewer than 4 leave empty
  places. Food brings the camera to the chosen dino (`hud._visiting`) and stays
  open.
- `scripts/portraits.gd`: dino faces and accessories, photographed from the
  real models (faces again whenever a dino's looks change).
- Round frames (`HudParts.face`): the picture is cut to the circle and the
  frame's line goes over it, wings and all; only what's on its head (the
  picture's "head" twin, `Portraits._on_head`) may poke out over the top.
- The Shop and Decorate (`Ui.tile`) show pictures of the real 3D models:
  `art/ui/things/`, made by `godot --path godot --script
  res://tools/draw_things.gd -- --check` (rerun after changing or adding decor;
  `--only=id,id`).
- Stat gains slide in at the bottom left (`HudParts.Gain`, `hud.show_exp`), at
  most three; a level up flashes gold. Words over dinos (`garden.float_text`)
  use the chunky lettering too.
- The card's Food page (`card._fill_food`) feeds the dino right there
  (`Dino.offer`: a fruit picked mid-munch is eaten next).
- Race and Colosseum pieces: `HudParts.Standings`, `HudParts.Track`,
  `Ui.meter_button` (a button that's its own gauge: boost, power nap),
  `Colosseum.Face`.
- `scripts/plaza.gd` (`Plaza`): the race plaza, a 3D square with the Stadium
  and Colosseum gates and your dinos. `garden.open_plaza`; races and bouts
  started there return there (`_came_from`).
  Keys: ↑ ↓ / W S swap your dino, ← → / A D go along the cups and on into the
  next level (`_step_course`; the Colosseum's tiers), 1 to 5 pick a cup's race.
- Sounds (`sfx.gd`): tap, tick, pick, open, close, turn. Every button in the
  game taps by itself (`_hear`) unless what it does makes its own sound; give a
  button the meta "quiet" to keep it silent.
- Test: `--wheel=main|dinos|food|gardens|settings[,SLICE]`,
  `--plaza=stadium|colosseum[,LEVEL_EVENT]`, `--tray=decorate|games|help|extras`, `--garage[=N]`, `--shop[=eggs|treats|wear|use|decor]`.

Friendship on the card's About page: five hearts, empty for strangers, filling
an eighth of a heart at a time up to 100 (`card._hearts`; pictures from
`tools/make_hearts.py`).

## Esc

Esc backs out of whatever's open, one step at a time (`hud.back_out`, the same
as the strip's Back): a small wheel → the round menu → the garden; a tray → the
wheel or card it came from (`_tray_from`); a picked item, the card. It leaves
the plaza, the tent, and races and bouts before the start and after the end; in
the middle of a race, bout or minigame it asks for a second press.

## Practice course

A little loop on each garden's front lawn (`scripts/practice.gd`, numbers in
`Tune.PRACTICE`): start gate, rings to fly through, a splash pool, logs to hop,
a bag to bonk, and a sparring mat in the middle. Each garden's is made of its
own things: timber, apples and flower hoops on a dirt track (Orchard);
surfboards, bamboo, life rings and a boardwalk (Sunny Shores); candy-striped
posts, ice and shoveled snow (Frosty Field); marble columns, gold laurels and
flagstones (Temple Terrace); tubes of light (Neon Night).

- **The pieces** come from `tools/bake_practice.gd`, in the race island's style
  (`race_shapes.gd`), each merged into a shape or two, so the course takes far
  fewer draws than the plain shapes it was made of. It saves
  `models/practice/<garden>.scn`; run it again after changing it, or
  `Tune.PRACTICE`'s `SPOTS` or `LANE`. The Orchard's and Frosty Field's roads use
  the race island's road shader (`ROADS`), and the pool has the garden's own water.

- **Tap the gate** (or a log): your dino runs a timed lap of everything. The
  best lap shows over the gate. Better stats make it quicker (`PACE`).
- **Tap the rings, pool or bag** to practise just that. **Tap the mat** for a
  friendly bout with the free dino it likes best: they take turns bonking
  until one is pushed off, and end up better friends.
- Dropping a dino on a part does the same, and so do the buttons in the Games
  menu. Dinos also go by themselves now and then, for half the exp.
- Decorations can't stand on it. Ones that already did are moved just beside.
- Test: `--practice=lap|swim|fly|power|spar`.

## Flying fast

Through each ring of a flying race a dino shoots ahead (`racer.rush`,
`Tune.RACE_SKILL.RUSH`): a barrel roll (two for a perfect ring), wings swept
back, streaks (rainbow for a perfect one), the camera moving in, and the ring
bursting into sparks (`race._burst_ring`). Only for show; the speed is
`RING_BURST_S`. The show is short (`SECONDS` / `PERFECT_S`, however long the
burst of speed lasts) and ends at the finish line (`racer.end_rush`).

## Eating

`Tune.EATING`. A dino bends down to eat: the head tips on the neck with the
bonk's shapes (`swing_a` / `swing_b`, like racer.gd) and the chest bows on bent
front legs (`POSE`; per species `SPECIES` "eat"). The fruit lands on the grass
where its mouth comes down (`dino.bite_reach`, `_serve`), shrinks bite by bite
with a few crumbs (`garden.crumbs`), and it lifts its head to chew. Dinos with
hands ("HANDS": the run dino) take the fruit in their little arms, which reach
longer while holding (`_longer`), and stoop to pick one off the grass. Picking
up a fruit for a friend looks the same. In the water it's eaten at the mouth.
Whatever interrupts eating stands it up again (`_drop_held_fruit`, from
`_start_job`).

## Files

- `scripts/tune.gd`: every tuning number, with notes (same values as the prototype).
- `scripts/dino.gd`: a dino's model, colors, animations and behaviour.
- `scripts/dino_data.gd`: what's saved per dino (needs, stats, grades, exp).
- `scripts/evolved.gd`: a triceratops's, blob's, swim dino's and run dino's second evolutions ("Second evolutions").
- `scripts/garden.gd`: the 3D world, camera and touch.
- `scripts/hud.gd`, `scripts/card.gd`: menus, trays and the dino card.
- `scripts/game.gd`: coins, basket, saving (JSON in Godot's user folder, with backups).
- `shaders/`: the cartoon look (toon shading, ink outline, dino recoloring, water).
- `models/`: made by `tools/make_models.py` in Blender. Rebuild with
  `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python godot/tools/make_models.py`
  (Blender 5.3; add `-- --dinos-only` to rebuild just the dinos), then
  `godot --headless --path godot --import`.
  - Every dino is built on the baby, from the owner's baby paintover and 3D
	mock-up (`paintover_refs/Baby_paintover.png`; the
	shape is `BABY` in the script): big round head, thick short neck, a
	short body on fat stubby legs, a cream shield down the chest, a short
	upturned tail with a ball, plump petal wings, a rosy cheek and hip
	speckles. `blob.glb` is that model: babies and grown blobs both wear
	it (a grown blob is just bigger). `triceratops.glb` is the baby with
	the power hint built in plus a bumpy frill and three cream horns
	(`TRIKE`). `run_dino.glb` (`RUN`: an upright little T. rex, two big
	legs, tiny arms as its front legs, cream spikes from head to tail) and
	`swim_dino.glb` (`SWIM`: a plesiosaur, big head on a short neck, from the owner's sketch, fin ears, four
	flippers as its legs) are built the same way from the owner's drawings.
	`-- --only=run_dino,swim_dino` rebuilds just those.
	The blob (babies and grown) and the triceratops wear the run
	dino's head (`CUTE_HEAD`: its skull, dome, snout and jaw moved down to
	where the baby's head sits, with its eyes and rosy cheeks, `CUTE_FACE`);
	the triceratops has a shorter snout (`TRIKE_SNOUT`) and its frill sits
	further back. The flyno has its own head, from the owner's drawing of
	the shades rival: round and high, dipping to a short soft muzzle (`FLY_HEAD`).
	`FACE_SLIM` narrows heads (0.9; not the swim dino).

	Scenery look (from the owner's painted reference): see `THEMES`
	("shore" stone edges, "lawn_bits" flowers and tufts), `CLIFF_DRAPE`,
	`LAWN_BITS` (flowers mostly by the cliffs and water, `FLOWERS_OPEN` of
	them out on the open lawn), `pond_wobble` (the pond's organic outline, also read by
	`GardenMap.in_pond`), `build_shore_stones` / `SHORE_STONES` / `boulder`, `build_lily_pads`,
	and in the game `water_toon.gdshaderinc`,
	`waterfall.gdshader`, `Tune.SPRAY`. Ink line width: `Tune.INK`. Eyes,
	horns, cheeks and accessories find the head's surface, so they follow it.
  - Wings: four shapes per side (`WingL_nub/_small/_medium/_big`), from the
	owner's wing drawing (`WING_SHAPES` in the script, traced; drafts in
	`concepts/wings/`, take B): a smooth arched front edge up to one big
	round tip, then soft round swoops down the back, each smaller than the
	last. Never a fan of same-size lobes (the owner found that scallopy).
	They grow smoothly with Fly: each has a "grow" shape key that turns it
	into the next stage, a new swoop budding out of the last one
	(`wing_loops`, `carried`; `DinoData.grow_wing`), and the big ones keep
	getting bigger up to `Tune.WINGS.BIGGEST`. The flyno has its own (`SOFT_WING`).
	Run `make_crowd.py` after changing them.
  - The painted lawn (`scripts/lawn.gd`, `Tune.LAWN`; the Orchard and Temple
	Terrace), from the owner's grass sketch (drafts in `concepts/grass/`,
	take B): patches of lighter and darker green (`shaders/lawn_ground`)
	that blend softly into each other (`SOFT`: the owner found crisp edges abrupt),
	with about 4,000 blades (`lawn_blades`) only along the patches' far
	edges. A blade takes the color of the ground it grows from, so it melts
	into its own patch and shows against the next. Blades face the camera,
	sway, and keep off the practice course and out from under decorations
	(`_mow`). Worked out ahead of time: after changing the land, or a ★
	setting, run
	`godot --headless --path godot --script res://tools/bake_lawn.gd -- --check`
	(writes `models/lawn/`). The Beach, Frostlands and Neon Night don't have it.
  - The blob's Body has four shape keys, `power` / `run` / `swim` / `fly`:
	hints of what it evolves into (`body_elements(..., hint)`), smoothed so
	no specks show.
  - Asleep, the head and neck tip down to the side as one piece, chin on the
	ground (the `curl` shape key; `CURL` in the script and `Tune.CURL`, kept
	in step). Halfway down or up, a shape key slides the skin in straight lines, so the
	face slides the same way (`Dino._curled`; turning it instead left the smile hanging off
	the chin). Waking, the eyes open slowly, and don't blink until the head is up.

## Growing up and evolving

`Tune.EVOLVE`. Babies (from Settings → Extras → "🥚 Hatch a baby blob" for now)
start at 60% size and grow up over an hour of play (⚙️ "Fast growing": 3 min);
eating speeds it up. While growing, their body leans toward the stat they're
trained in most (Power, Run, Swim, Fly) by mixing the shape keys, plus longer
or stubbier legs, a paddle tail, bigger wings. At grown-up, if one of
those four stood out, that stat's grade goes up a step (even if Stamina was
trained more) and the baby spends 15 s in a blue cocoon and comes out evolved,
with that shape in full (if none did, the most-trained stat's grade goes up):
triceratops, run dino or swim dino (their own models), or the flyno
stand-in (the blob model at full hint, `Tune.SPECIES`). Each species can
have its own sleepy curl (`Tune.SPECIES` "curl", `CURLS` in the script).

Test flags: `--baby=power|run|swim|fly|none` (adds a leaning baby; `none`:
no lean), `--grow=0.9`,
`--evolve`, `--cocoon=SECONDS`, `--fly=N` (sets every dino's Fly),
`--species=run_dino,swim_dino` (turns the dinos into these),
`--colors=#f6d3ea,#eeebe4` (their colors). Test runs
use their own save (`test_save.json`), never your real one.
- `art/`: the owner's 2D drawings the 3D game uses (card pieces, buttons,
  hand, clouds, fruit icons), copied by `python godot/tools/sync_art.py`.

## The grown blob, and toes

A blob that grows up without a specialty has a shape of its own: the "Big kid"
(draft A of `concepts/blob_growing_up/`, the owner's pick), sculpted from the baby
rather than stretched, then given a bigger head on a smaller, less lanky body (the
owner's wish; draft I of `concepts/blob_first_design/`). A rounded back, a chest, short legs that
taper, a tail curving up to a bigger ball, and freckles down its back.

- Babies stretch toward it from about a third of the way through childhood, up
  to `BABY[2]` of the way, less the more they lean toward an evolution
  (`DinoData.grown`). Growing up, they stretch out the rest in `SECONDS`.
- The shape is make_models.py's `GROWN` (each lump of the baby and where it ends
  up). The skin, legs, tail and clothes carry it as the "grown" shape key (plus
  "grown_curl" for sleeping). Clothes go along with the skin near them, evened out
  and never closer to it than on the baby (`grown_cloth`).
- Where the parts that aren't skin go (head, legs, wings, tail ball) is written to
  `models/grown.json` along with the model and read by `scripts/grown.gd`. `HEAD`
  and `CHIN` in `Tune.GROWN` are the same numbers as make_models.py's.
- The head only moves, it never changes shape, so faces, hats and glasses fit as
  they are (`Gear.grow`; make_models.py's `HEADWEAR` lists what gets no key: add
  new things worn on the head there). The whole model is drawn `HEAD` as big.
- `CHIN` is how much more the head rose than the hips did (on the model).
- The freckles are in the skin's alpha, shown by toon_dino.gdshader's `grown`.
- What it can grow into from there: "Second evolutions".
- After changing the shape: rebuild the blob, its dragon parts, its sleeping bandanas (`tools/bake_naps.gd`) and the
  crowd, in that order, and check it eating (`Tune.GROWN.EAT`), asleep and in a bout.

Every dino but the swim dino has three little toes on each foot, in its tummy's
color, babies too (`TOES`, `add_toes` in make_models.py: part of the leg's mesh, so
they cost nothing extra to draw). The run dino's are on its big feet; Riff's
are pale like his wings; Burr's and Teasel's are inside their socks and shoes. The
crowd has none (too small to see).

## Testing from the command line

`godot --path godot -- --shot=$env:TEMP/a.png --wait=3` saves a screenshot and
quits. Extras: `--focus=0` (zoom in on a dino), `--about`, `--tray=food`,
`--feed`, `--paddle`, `--bash`, `--carry`, `--dbl`, `--turn=90`, `--focus=0 --arrows` (a card button holds the keyboard,
then → is pressed: prints who's picked before and after; ← / → are heard
before the menus, in `garden._input`, so a clicked button can't take them).
Add `--rendering-method gl_compatibility` (before `--`) to see it the way
browsers draw it.

## The web version and the test server

`python tools/test_server.py` (from the project's top folder) serves the web
version to every device on the local network at `http://<this PC>:8060/`
(status page: `/status`). It rebuilds by itself a few seconds after anything
in `godot/` changes: it checks every script first
(`tools/check_scripts.tscn`), then exports the "Web" preset
(`export_presets.cfg`). A build with a mistake never goes live; open games
show a red note saying what's wrong. Open games show the build number in the
bottom-left corner and, when a new build is live, save and reload by
themselves. One-off build: `godot --headless --path godot --export-debug "Web"`.
After adding emoji or symbols to the game, run `python godot/tools/make_fonts.py`
so the web version has them (it also gives the symbol fonts Gaegu's line
height, so a stray symbol doesn't make a line taller).

**Installing it as an app (PWA):** `web_shell/` holds the app's
`manifest.webmanifest` (name, icons, full screen), `sw.js` (a service worker
that never keeps a copy of the game, so it's always the newest build; it only
shows `offline.html` when the game can't be reached) and `icons/`. The test
server copies them next to every build; for a build by hand, copy
`web_shell/*` (not `.gdignore`) next to `index.html`. The export preset's
`html/head_include` links them. Icons: `python godot/tools/make_icons.py`
(the loading screen's 3D baby blob; also writes `icon.png`, the window / tab /
iPhone Home Screen icon). Browsers only allow installing from a secure
address: `localhost`, or https. On the local network (`http://10.x…`) an
iPhone or iPad can still "Add to Home Screen" (it opens full screen), and
Android Chrome adds a shortcut.

**The secure address:** the test server also serves the game at
`https://<this PC>:8443/`, where it can be installed properly. It makes its
own certificates (`tools/local_https.py`, needs `pip install --user
cryptography`): a private certificate authority in `tools/certs/` (not in
git; never share it), which signs a certificate for this PC's addresses and
remakes it by itself when the address changes. Each phone, tablet or other
computer installs the certificate authority once: open
`http://<this PC>:8060/https` on it for the steps. The https game keeps its
own save on each device (saves are per address).

## Five gardens, moving and storing dinos

- Orchard (the first one), Sunny Shores (id "beach"), Frosty Field
  ("frost"), Temple Terrace ("hero") and Neon Night (below); shown names
  are `label`, and only the Orchard is said with "the" (`"the": true`)
  (`Tune.GARDENS`, `GARDEN_ORDER`). make_models.py's `LAYOUTS` / `THEMES`
  build each one's land: `terrain.glb` + `garden_layout.json` for the
  Orchard, `terrain_<id>.glb` + `garden_layout_<id>.json` for the others
  (`--only=terrain,beach,frost,hero,neon`). The river, creek, pool, falls,
  caves and bridges are optional per garden; each garden's pond is built
  into its land (`garden_pond`), and its fixed props too (`PROPS`: palms,
  umbrella, sand castle, starfish, shells; snowy pines, snowman, ice;
  Greek pillars and the bell). Props in `blocks` are walked round.
  - Frosty Field (id "frost") is the Orchard flipped left to right (`mirrored`), under
	snow. Its pines are the owner's two pine models powdered with snow, like the
	other trees there (`"model"` / `"snow"` / `"little"` in `Tune.DECOR`), and so is
	the shop's Snowy pine: no other pine model.
  - Beach: low dunes, sand, a big turquoise lagoon, no river.
  - Temple Garden: a long pond from cave to cave, two marble overpasses
	(`stone_bridge.glb`, `build_stone_bridge`: wedge-stone arches, paving and
	balusters) to a back terrace with fluted pillars and a little shrine
	round a bell (tap it: `ring_bell`, `Tune.BELL`), a fountain
	basin in front for paddling.
  - Water colors per garden (`Tune.GARDENS[id].water`).
- `GardenMap.load_layout(id)` reads one garden's map. Bridges are a list,
  each at its own angle; walks pick the bridge that makes the shortest trip.
- Game keeps every garden (`Game.gardens`: dinos, decor, eggs) and the Dino
  Box (`Game.box`); save version 3 (`garden`, `gardens`, `box`). Older saves
  go into the Orchard. `Game.dinos` / `decor` / `eggs` point at the shown
  garden's. Switching (🏡 Gardens tray) saves and rebuilds the scene; time
  only passes in the garden you're in, and not in the box.
- The dino card's 🏡 Home page: move to a garden with room (6 dinos and
  eggs each, `Tune.GARDEN_MAX`), store in Dino Storage, or let go (two taps;
  never your very last dino). Not while it's in a cocoon or carried.
  `garden.send_away` stops friends' games with it first, then frees it.
- Tests: `--garden=beach --bring=2` (start there, bringing 2 orchard dinos),
  `--homes` (store / bring out / move / let go, printed), `--switch=frost`,
  `--bell`, `--island=x,z` (walk dino 0 there, prints the route),
  `--focus=0 --page=home`.

## 🌴 Neon Night

A dreamy synthwave garden, always at night (stage 1 of the owner's brief:
the place, the light, the music and dancing; themed accessories, neon
fruit and crystals to collect, rhythm games and touch sounds come later).

- Land: the Orchard's (`NEON` in make_models.py, theme `"neon"`), refined
  from the owner's concept: a purple lawn, violet cliffs with long vines
  hanging over their tops (theme `drape`), purple boulders, lots of
  dark teal and purple broad-leaf plants and glowing flowers with white
  middles (theme `lawn_counts`), lower cliffs so the sky shows. Props
  (`PROPS`): palms with glowing pink and cyan bands round their trunks
  (`neon_palm`, `palm_point`, `_ring_bm`), string lights between palms
  (`NEON["lights"]`, `build_string_lights`), crystal clusters (pink and
  blue together) on purple rocks, glowing mushrooms, a boombox on a stone
  slab with equalizer bars (where the music is, `NEON["music"]`), a neon
  heart sign, glowing stars on round stone pedestals (`star_lamp`), a
  glass terrarium dome over a sprout (`terrarium`; `Glass…` meshes get
  `shaders/glass.gdshader`), a portal with a star inside on the island
  (its swirl: `shaders/portal.gdshader`), and glowing triangle and square
  tiles on the lawn (`NEON["steps"]`, `build_steps`). Glowing pink lotus
  flowers on the pond's lily pads (`build_lily_pads`). `NeonPlain…`
  meshes glow without an ink line; vertex alpha 0 = a part that doesn't
  glow (flower leaves), in between = a faint glow (inside the tiles).
- Meshes named `Neon…` get `Look.neon` (`shaders/neon.gdshader`): lit by
  their own colors and swelling on every beat (`Tune.NEON` GLOW / PULSE;
  dimmer in the browser so pale colors don't wash out). The lawn tiles
  light up one after another away from the boombox (`phase_k`). A faint
  glowing lawn grid is there but off (`Tune.NEON.GRID`).
- The beat: `Music.beat` (beats since the track began, from the player's
  position and `Music.BPM`) is sent to every shader as the global
  `fdw_beat` (project.godot `[shader_globals]`).
- Sky (`garden._build_neon`): a fixed night look (`Tune.DAY.LOOKS.neon`,
  `Tune.GARDENS.neon.look`: Daylight ignores the clock), soft bloom
  (`BLOOM`), a big orange-to-pink striped sun low behind the garden that
  always faces you (`shaders/synth_sun.gdshader`, `NEON.SUN`), two rings of
  soft purple mountains, the far one hazier (`_mountain_ring`,
  `shaders/synth_mountains.gdshader`, `NEON.MOUNTAINS`), neon outlines
  (triangles, a square, a ring) hanging by the cliffs, bobbing and turning
  a little (`NEON["floaters"]`, `NEON.FLOAT`), three lavender clouds.
  Water: blue with pink ripples; violet-blue waterfalls
  (`Tune.GARDENS.neon.falls`, `garden._set_falls_colors`).
- Music: "neon" in make_music.py, slow and dreamy (72 BPM, a calm
  night-time lounge feel): long sparse notes on a
  soft glassy synth (`dream_lead`) with gentle echoes (`echo`), major-7
  chords on electric piano and a warm pad, a round bass, barely-there
  drums. A track can set its own melody rhythms (`rhythms`, `ends`).
- Dancing (`Tune.DANCE`, `dino.dance`): a dino within `HEAR` of the
  boombox now and then trots over and dances in time: nodding on each
  beat, swaying over two, stomping, tail swinging in time; playful ones
  hop every other bar. Anything else (petting, friends) can interrupt it.
- Tests: `--garden=neon --bring=3 --dance` (everyone dances).
- Glow that lights its surroundings (`scripts/glow.gd`,
  `shaders/glow_light.gdshaderinc`, `Tune.NEON.LIGHT`): every glowing
  ("Neon…") part (palm bands, the string lights, mushrooms, crystals, star
  lamps, the sign, the treadmill, the neon nest, fence and orb lantern)
  casts a soft pool of its own color on the lawn, cliffs, water, dinos and
  props, pulsing on the beat. No real lights (a phone couldn't draw dozens):
  make_models.py's `export` records where each model's glowing parts are and
  their colors (`glow_points`: blobs about `GLOW_CELL` across, one per
  color, at most `GLOW_MOST` per model; the land's string lights blended)
  in `models/glows.json` ("<file>.glb" or "scenery_<garden>.glb/<piece>"),
  and the game sends them to every lit shader in two little data textures
  (shader globals `fdw_glow`, and `fdw_glow_cells`: a map of the garden in 2 m
  cells listing the lamps that reach each, so a pixel only looks at the few
  beside it; much lighter on phones). They follow decorations as they're
  moved. Test `--noglow` turns it off to compare.

Legs blend into the body through a rounded haunch over each leg
(`BABY["haunch"]`), so they don't look like balloon-animal tubes. Nests
have a soft drooping straw edge (`build_nest`).

## Music

`tools/make_music.py` (python with numpy) composes and plays placeholder
loops into `audio/music_<id>.wav`: Orchard (marimba, soft keys, a swung
shuffle), Beach (steel drums, nylon guitar, congas), Frostlands (a celesta
waltz with sleigh bells), Temple Garden (heroic brass and strings, the
bell), Neon Night (slow and dreamy: a glassy synth with echoes, electric
piano, a warm pad), and the Fortune Teller's tent (a mysterious harp waltz). Melodies
are generated from a seed per track (`TRACKS`: key, tempo, chords,
instruments), so change a seed for a new tune. 32 bars each, looping
seamlessly. `scripts/music.gd` (the `Music` autoload) crossfades between
them; ⚙️ Settings has 🎵 Music on/off (saved), and sound off mutes it too.
The temple bell's sound is in `sfx.gd` ("bell": a real bell's overtones).

## The Fortune Teller

🔮 Fortune on a dino's card opens the tent (`scripts/fortune.gd`): for
`Tune.TAROT.PRICE` coins pick one of three face-down cards from
`Tune.TAROT_DECK` (14 cards, each with an upright buff and a reversed
quirk; `REVERSED_CHANCE`). One card per life: `DinoData.fortune` (this
life), `fortunes` (every life's), `lives`. Effects: grade up, exp
multipliers (`train`), need drain (`drain_mult`), friendship speed
(`befriend`), race coins (`coins_mult`), personality. The cards are
placeholders (symbol, numeral, name on a colored circle) until drawn.
A reborn dino gets
`lives` + 1 and `fortune` cleared, keeping `fortunes`.
Tests: `--fortune` (open), `--fortune=pick`, `--fortune=about`;
`--sfxlog` prints each sound effect played.

Drawing the same card the same way up in a later life stacks: its helpful
effects grow by `Tune.TAROT.STACK` (10%) per earlier draw, up to
`STACK_MAX` (`DinoData.echoes`, `stacked`). Bothers don't grow; grades and
personality nudges stack on their own. (Rebirth: "A dino's life".) Test: `--echo=magician,2 --fortune`.

## The garden (land, water, decor)

- `tools/make_models.py` also builds `terrain.glb` (lawn, layered cliffs, two
  waterfalls, the river round the island, the creek, the plunge pool, the cave)
  and `garden_layout.json` (the same shapes for the game: `LAYOUT` in the
  script, read by `scripts/garden_map.gd`). Build only the land and decor with
  `-- --land-only`.
- `tools/import_models.py` turns the owner's own Blender models in
  `blender_src/` (bridge, pines, apple, peach) into game models, baking their
  colors into vertex colors (the bridge's wood grain into `bridge_wood.png`).
  The pines' open tiers get a closed underside there, and their ink line
  is drawn from a smoothed copy (`Look._smooth_outline`, decor
  `"smooth_line"`, and any mesh named …Pine…), so it wraps every brim.
- Trees, bushes and decor dress for their garden (`Tune.GARDENS` "plants",
  `Look.garden_dress`, scenery shader `leaf_tint` / `snow`): Neon Night's
  leaves turn the neon palms' dark teal, the Frostlands put snow on top.
- Decor (`Tune.DECOR`, `scripts/decor.gd`; fruit plants are `Plant`s): bought
  in the 🛒 Shop by the coins, placed by tapping, moved by holding, put away by
  dropping on 📦. Saved as `decor` (placed) and `storage` (kept).
- The usual view (`garden.home_view`, on opening a garden, H and the Home button) is
  the angle the owner always turned to: `Tune.CAMERA` TARGET / PITCH / YAW, nearer the
  middle on upright phones (`NARROW_X`), and some gardens' own (`"view"` in
  `Tune.GARDENS`: the Beach turns to its sea).
- Camera: drag the grass to slide; right-drag or Q/E (turn) R/F (tilt); wheel
  or +/- (zoom); W A S D (move); H (whole garden). Buttons at the top right.
- Dino style follows the owner's baby paintover and 3D mock-up (pale chest
  shield, petal wings and tail ball, short upturned tail). The tail ball pops into a pink
  heart when petted or very happy (`Tune.TAIL`), always right where the ball was
  (`Dino._tail_ball`): grown and evolved dinos' tails end somewhere else than a baby's. Backups of earlier dino
  models: `backups/` (with the script that made each).
- A dino's colors (the owner's rules; `Look.paint` puts them on, numbers in `Tune.PALE` to `NAIL_LIFT`):
  - Wings (`Look.pale`): the main color, much lighter and less colorful, but clear of white because the
    sun brightens it.
  - Tummy (`Look.tummy`): half as much lighter (`Tune.TUMMY`), or a two-tone dino's second color. It has to show on every dino
	(the owner's wish): on pale ones it's nearly cream (`Tune.TUMMY_SHOWS`), and a second color that hardly differs
	from the main one counts as none.
  - Accent (`Look.accent`): one of the main color's harmonies (`Tune.HARMONY`: analogous, triadic,
    square, split, complementary), picked at hatching and saved as a turn round the color wheel
    (`DinoData.accent`), so it follows the main color when dyed. Dinos from older saves and share
	codes, and racers without one, get one by who they are, always the same (`accent_turn`). It's a
	little less colorful than the main color (`ACCENT.SOFT`) and fades in softly over the feet, hands, the end of
	the tail, and the tips of the frill, crests, spikes and ears; the tail ball then fades from it to the wings' color.
  - Band (`Look.rich`, `Tune.BAND`): where the accent starts on the legs (at the ankles), arms, flippers, tail and frill, a
	soft band of the main color, richer. White, gray and black dinos get a richer accent color there instead. Small things
	(spikes, crests, ears, fins) have no band. Drafts: `concepts/accent_bands/`.
  - Horns and nails (`Look.nails`): between white, beige, brown and black (`Tune.NAILS`), a bit paler than the
    main color, toward beige, so they stay close to it like real horns.
  - Where the accent, band and nails show is in the models' UVs (`BAND_LEG` to `BAND_FRILL` there; `BAND`, `FADE` and `SMALL`
	must match `toon_dino.gdshader`), painted by `tools/accents.py`
	(make_models.py's export runs it; to change only that, run it by itself, import, then `make_crowd.py`).
	Rivals: `"accent"` in `Tune.CUPS.CAST`, costume wings and Holly's cane horns in `Tune.LOOKS`.
  - The crowd's shader has its own short version (`crowd.gdshader`). After changing any of this, rerun
    `tools/make_loading.py` and `tools/make_icons.py`.

- The whole garden is a round disk floating in space, a diorama on top
  (`LAYOUT["disk"]`: center and radius; `build_disk_side` makes the
  floating-island underside; the sky is `shaders/space_sky.gdshader`).
  Races keep the old blue sky (`_race_env` in garden.gd).
- The cliffs ring the whole disk (lower round the front) and phase out
  wherever they'd block the view of the spot the camera looks at
  (`shaders/cliff.gdshader`, `fade_near.gdshaderinc`: a soft dither over
  `fade_over` m; the island under the lawn never fades).
- Water (`shaders/water_toon.gdshaderinc`, used by the pond and the river):
  drifting ripple lines, blinking sparkles, foam where it meets the shore
  or anything standing in it, paler in the shallows. The pond and river sit
  below the lawn (`water_y`), with sloping banks; the creek runs down into
  the pond. Wading dinos sink to match (`Tune.POND.WATER_DROP`).
- Pines: `tools/import_models.py` fixes their inside-out faces (that was
  the "flattening") and they have the ink outline like the other decor.
- Hovering the pointer over anything you can use makes it glow
  (`shaders/hover_glow.gdshader`) with a hint saying what a click will do;
  when things overlap, fruit wins, then dinos and eggs, then plants, then
  decor (`Tune.TOUCH.PICK_RANK`).
- The petting hand is drawn by `tools/make_hand.py` (the owner's own hand
  is kept in `backups/ui/hand_owner.png`).

More test flags: `--yaw= --pitch= --dist= --at=x,z` (camera), `--place=id`,
`--hold` / `--hold=drop` (move the apple tree), `--island` (walk dino 0 over
the bridge), `--pet`, `--debug` (prints dino 0's state), `--hover=dino|plant|decor|fruit`
(hover the pointer over one), `--fade=F` (dino 0 held part faded),
`--load=FILE` (start the test run from a copy of a save file),
`--breed` (dinos 0 and 1 become Friends and dino 0 eats a heart fruit; add
`--hatch` to hatch their egg), `--decor=id,x,z;id,x,z` (set decor down),
`--perf` (prints frame timings). Pieces of the land can be rebuilt alone:
`-- --only=pond,terrain,lantern,nest,apple_tree,peach_tree,flyno`. When only the land
or the water changes (a pond's size, `LAYOUTS` "pond"), add `--keep-scenery`: the flowers, stones and
props stay as they are, names and all, because saves remember which ones were moved, and
anything that would now stand in the water steps onto the bank. Then run
`tools/bake_small.gd` and `tools/bake_lawn.gd`.
- The plunge pool, river and creek are one sheet of water
  (`build_water_sheet`): it knows where the real waterline is, so the foam
  follows the shore and the pool runs smoothly into the river. The banks are
  damp, darker grass.
- Fruit trees and berry bushes (`tools/plant_models.py`): "cloud boughs", the owner's
  pick (drafts of these and the ones not picked: `concepts/tree_styles/`). Trees are
  round clouds of leaves on curving branches, smoothly shaded with the color painted
  on, in four grown shapes (`SHAPES`; `<kind>_tree.glb`, `…_umbrella`, `…_windswept`,
  `…_twin`). Each tree gets a shape when it's first planted, one its garden has
  fewest of, and everything that grows fruit its own size (`Plant._settle_on`,
  `Tune.PLANT_SHAPES`); both are saved with it ("shape", "size"), and older saves get
  theirs the first time they're opened. Bushes are one simple round dome with soft
  puffs (`BUSH`): never lumpy, and low, with just a hint of stem (the owner's
  wishes). Fruit hang where you can see them (five on a tree, three on a bush:
  saves count on that).
- They're bought as seeds and grow up by themselves (`Tune.PLANT_STAGES`; the owner's pick, "C, looked after", of the drafts
  in `concepts/growing_plants/`). A tree: seed, sprout, sapling tied to a stake, young tree in blossom, grown (35 minutes). A bush: seed,
  sprout, little bush in blossom, grown (15). Until it's grown it has a ring of pebbles and a name tag with its fruit. Nothing wilts.
  - Models: `tools/plant_stages.py` (`make_models.py -- --only=plant_stages`, then import and rerun `draw_things.gd`),
	`<kind>_<stage>.glb`. Pebbles and the painting on the tag get no ink line (`Plain_Bits`), and no snow lies on the earth or wood.
  - A growing plant's entry has its "age" in seconds; one without is grown, so older saves' and the gardens' own first trees are. It grows
	while its garden is open, for up to an hour of time away, and not in your hand or your things (`Plant._grow_up`). "Fast growing" in
	Settings is 20 times as fast.
  - Each stage is a kind of its own in Decorate and the Shop: "apple_tree:seed", "apple_tree:sapling", "apple_tree" (`Plant.kind_of`,
	`called`, `price_of`). Only seeds are for sale. The packets: `tools/make_packets.py`, with the owner's fruit drawings.
  - It always gets the room it'll need grown (`Plant.space`); dinos walk round what there is now (`radius`). They bash, raid and hog
	only grown ones (`grown`), and one may come to look when it's grown a stage.
  - Fruit still growing are green (`FruitLook.set_unripe`; tinting a red apple green made it brown).
- Tools (`Tune.TOOLS`, `scripts/garden_tool.gd`, `plant.gd`): your first Beginner cup (any dino's, any kind) wins a shovel, the next
  one a watering can (`Cups.next_tool`; given in `race.gd`, kept in `Game.unlocks`). Cups won before there were any count: `Cups.late_tools`
  gives them on loading and the garden says so once (`Game.late_tools`).
  - The shovel digs in whatever seed or growing plant you put down, by itself ("dug" in its entry): it grows 1.25 times as fast until it's
	grown. Water (a tap on a growing plant, or 💧 in Decorate; "wet") doubles that until its next stage, and its earth stays dark meanwhile.
	With both, always watered, a tree takes 14 minutes instead of 35. Nothing needs either: they only speed things up.
  - Models: `tools/garden_tools.py` (`make_models.py -- --only=tools`, then import and `draw_things.gd -- --check --only=shovel,watering_can`
	for the pictures on the results). The heap of earth is a piece of its own, "Soil". Test `--tools`.
  - Test: `--decor=apple_tree:sapling,0,3`.
- Dinos help growing plants (`scripts/plant_care.gd`, `garden.care`, `Tune.CARE`), each as its personality would: friendly ones sing to it (a friend
  comes to sing along), curious ones sniff and check who's taller, playful ones hop all the way round it, shy ones lie down and keep it company,
  brave ones stand guard, bossy ones stomp and tell it to grow, and one with no clear leaning pats the earth down (`way_of`). By themselves now and then,
  or tap a growing plant with a dino chosen (one that's thirsty gets water first, if you have the can). Each visit is worth `GROWS_S` of growing
  (`Plant.cared_for`), the same whoever helps, and a plant isn't helped again for `GAP_S` ("cared" in its entry). There's a wish for it ("tend").
  The plant stays solid while the dino you're watching tends it (`_fade_around_focus`).
  Test `--tend=social|curious|playful|shy|brave|bossy --decor=apple_tree:sapling,0,1`. Still to come, if the owner says so: a player character.
- Scenery trees and bushes (the koi pond, the plaza) are lighter ones without fruit,
  `grove_….glb`, with real cherry trees and a young shape too, placed in mixed shapes
  and sizes by `tools/bake_arena.gd` (`_trees`) and `tools/bake_plaza.gd` (`_grove`)
  and drawn in batches (`Look.grove`; cherry trees take turns in two pinks).
  Raceway island's apple trees take turns in the gardens' shapes.
- One ink line runs round a whole crown (`Look.dress_plant`): it's pushed back
  (`Tune.INK` `CROWN_PUSH`), or it fills the creases with dark specks from far off.
  Look at changes at the garden's usual zoom, not just up close. How much a leaf faces
  up is in its color's alpha (`Shape.object`), so snow lies on the clouds in soft caps
  (`toon.gdshader`). Sunlit leaves must stay clearly green, or Neon Night leaves them
  gray. Rebuild with `--only=plants`, import, then rerun `tools/draw_things.gd` for
  the shop's pictures. Earlier trees are in `backups/trees_before_revamp/`. Fruit shine like the owner's models: a
  crisp highlight (`gloss`) and a soft rim (`sheen`), per fruit in
  `Tune.FRUIT_SHINE`.
- Flyno (`FLY` in make_models.py, built on Riff: the owner's idea, drafts in
  `concepts/flyno_evolutions/`, sheet 5, "swoops"): leaner and
  longer than the blob, with an animal's lines (`FLY["frame"]`, laid over
  `BABY`'s measurements by `frame_of`: a deep chest, a tucked-up waist,
  round hips with `thigh`s, slim legs, a long tail flowing out of the
  hips; never an even tube), Riff's mane with its points rounded off (`fly_crest`,
  `soft_leaf`), a fluffy chest (`fly_ruff`), his wing shape at an everyday size
  (`SOFT_WING`, `soft_wing`; the small inner feathers have a blush of the accent color:
  accents.py `WING`) and his long arching tail, with a puffball at its tip (`tail_puff`).
  Wings fold back along the body asleep (`Tune.CURL.WING_FOLD`).
  - The chest is a part of its own, "Ruff", so it can tuck into clothes like the evolved ones' manes (`Gear.chest`,
	"Manes and clothes" below). Asleep each tuft folds over whole (`fold_ruff`). New clothes that leave the chest bare go in `Gear.CHEST_FREE`.
  - Hats modeled along with the dino (winter hat, flying cap, party hat, lily pad) say which crest feathers they go over in
	`Gear.HAT_OVER`.
  - Its first look (a leafy crest, angel wings, a tail sweeping up) is in `backups/flyno_first/`. Riff has his own
	of everything; Edelweiss is a flyno in its Fly evolution (make_top_rivals.py).
  - After changing its body: make_wear.py `-- flyno`, make_dragons.py `-- --only=flyno`, make_crowd.py, bake_naps.gd,
	and make_thistle.py and make_top_rivals.py if the head or frame changed.
- Nests (`NEST`): a hay bed with a jagged straw edge, loose straws and
  clover leaves; the old one is in `backups/nest_before_straw/`.
- Each garden's lantern is modeled in `tools/lantern_models.py`, in the style of
  the other decor: an apple on a branch, a bamboo torch with a shell, a snowy
  stone lamp, a fire bowl on a column, a ringed neon planet (drafts:
  `concepts/lanterns/`). Rebuild with `--only=themed` or `--only=lantern`.
- Lanterns glow (`Tune.LANTERN`): a warm light on the grass and nearby
  dinos, a soft halo and a candle flicker. The cartoon shaders light lamps
  softly (no hard edge like the sun's).

## Traffic and huddles

Dinos crossing the river keep to their right (`Tune.PERSONAL_SPACE.LANE`), a
turn on the way counts from `CLOSE_ENOUGH`, and one that makes no headway for
`STUCK_S` squeezes past the others (`Dino._mind_traffic`). Before, everyone
aimed for one exact spot at the bridge's end while `_keep_apart` pushed them
off it, so a crowd stuck there for good, nose to nose. The owner loved how it
looked, so now it's real: 🤗 huddles (`garden.huddle`, `Tune.TOGETHER.HUDDLE_…`).
An idle dino with two to four Pals nearby may call one: they walk to places
round a clear bit of lawn, noses together, nuzzle with hearts, grow a little
closer and wander off. Petting or carrying one lets it go; the rest stay.
Test: `--huddle=3|4|5`.

## Dinos together

`Tune.TOGETHER`, in dino.gd's "Together" section and garden.gd's checks:
- **Tag:** an idle (playful) dino asks a friend (Pals or more) to play; they
  take turns chasing each other (a tap with a paw, and the other one jumps). Run and Stamina exp, friendship.
- **Sharing:** a friend who isn't hungry brings a hungry dino a fruit, off
  the grass or shaken from a ripe tree or bush; double friendship if it's
  the friend's favorite. Shy dinos only share with Good friends.
- **Bonks:** two dinos walking into each other bonk (💫), then laugh it off
  (😆, more likely as friends and when playful) or one is cross (💢, more
  likely when grumpy or shy).
- **Napping together:** a sleepy Good friend curls up beside a napping
  dino (💞); they rest faster (`SNUGGLE_REST_BONUS`) and grow closer. It looks
  for a free nest near the friend first (`garden.nest_beside`, within
  `Tune.TOGETHER.NEST_NEAR`), else lies down on the grass at its side. A nest
  fills Rest twice as fast as the grass (`Tune.NEST_REST_BONUS`), and the two
  add up. After a proper nap in a nest or the igloo a dino wakes with a big
  stretch, well rested: for 40 minutes of play its Rest drains half as fast
  (`Tune.COZY`, `DinoData.cozy` / `tire`; the card says so under its name).

Test with `--together=play|share|bonk|snuggle`. `--heart` has dino 0 eat
a heart fruit (it explains why no egg is coming, if one isn't).

## Per-object shader settings

Dino colors, fading, petting glow, fruit shine and water settings are set
with `Look.param(mesh, name, value)`, which gives that mesh its own copy
of its material. Don't use Godot's `instance uniform`: its shared pool
got scrambled as fruit and glows came and went, which turned dino parts
black and trees the wrong colors. `--glowstorm` stress-tests this
(flicks hover glows and drops fruit fast; colors must hold). Faded dinos
(in front of the one you're looking at) drop pixels in a fine dot pattern
(`shaders/dither_fade.gdshaderinc`) so their ink outline can't show
through.

Ink outlines on dinos are pushed back a little in depth (`depth_push` in
`shaders/outline.gdshader`, `Look.DINO_LINE_PUSH`), so where parts meet (a
leg going into the haunch) the outline of one part can't draw a black
crease across the other. Only depth moves, so lines stay where they are. They sit
`Tune.INK.BEHIND` times their own thickness back (closer in the water, `WET`,
`Dino._ink_water`), but never so far that they'd go under the grass (`sole`, where the
ground is for each part): that tore them into flecks round feet and tails.

## Dye fruit

Five dye fruit (red, yellow, blue, white, black; `Tune.FRUITS.dye_*`) in the
shop's 🥚 tab, a bundle of `Tune.DYE.BUNDLE` for `BUNDLE_PRICE`. Each fills
15 Fullness, so a full dino turns them down like any fruit. Eating one nudges
the dino's main color a tiny step toward the dye (`scripts/dye.gd`, in OKLab:
hue turns at most π / `STEPS`, white/black change lightness), never the
tummy; `DinoData.original_color` remembers its color before any dye.
Too many in a short while ("artificial colors"): each adds to a hidden
`dye_buzz` that halves every `Tune.DYE_BUZZ.HALF_LIFE_MIN` minutes. Tiers
(`TIERS`, `dye_tier()`): a little much → colorful burps, a fidgety tail,
hiccups, a glitter sneeze; too much → also the zoomies (fast dashes, then a
crash nap at the nest) and dye-colored shimmering, and training is
distracted (`DISTRACTED` of the exp); way too much → also tummy aches (won't
eat for `TUMMY_MIN` minutes). One quirk at most every `GAP_S` seconds. Hints
only: the card's top line says "🎨 feeling a bit… colorful", and the shop
says "Contains artificial colors. Enjoy in moderation." Nothing lasts.
Test: `--dye=N [--dyecolor=blue] --quirk=burp|fidget|hiccups|sneeze|shimmer|zoomies|tummy`.

## Bramble, the first rival

He has a plaster on one horn (`Plain_Plaster`, hung on `HornL`; shown with `frown`) and a
patch on his bandana (`Acc_bandana__mend`, only on a `"mended"` one: `mended_bandana` in
`Tune.ACCESSORIES`, never sold or won). The patch copies the bandana's shape keys.

Bramble (the owner's `bramble.psd`) is the triceratops model in pale brown,
5% smaller than most (`BUILD` → `DinoData.build`),
with a little frown (a hidden `Frown` part in `triceratops.glb` and `blob.glb`, shown only
when `DinoData.frown`; `FROWN` in make_models.py) and a gold bandana
(`Tune.CUPS.BRAMBLE`, `Cups.bramble`). In the Beginner Power cup
and the Colosseum's Beginner tier he's still a baby: a small blob about to
evolve, leaning hard toward Power (`BABY_BUILD`, `BABY_GROW`), so his horn
buds and the start of a frill show. Winning all five opens ⚔️ Rival: Bramble (`Tune.CUPS.LEVELS`
"rival"): five one-on-one Power races against him grown up, each a bit
harder; races 1, 3 and 5 open patterned bandanas, and the 5th's first win
gives a prize. Test: `--bramble[=baby] --focus=0`, `--race=rival,power,0`.

## Balance (skills up to ~4000, rivals up to 1700)

- In one life (level 99) an E gets near 1780 and an S near 3600
  (`LEVELING.GAIN`); 4000 (`STAT_MAX`) is only for an S reborn a couple of
  times, since rebirth keeps 10% (the owner's idea of the very top); no rival's best skill is over `OPPONENT_BEST` 1700 (the
  owner's number), so any dino can beat the game.
- Race speed is (stat + SOFT) ^ CURVE (`Tune.RACE`): what counts is how many
  times better you are (twice = ~15% faster), so nobody flies past everyone.
  Boost bars compare Stamina with the rivals' skill (`HOLD_CURVE`).
- Rivals are at the race's scale in their best skill only (`CUPS.OTHERS`,
  `Cups._skills`): the cup's own, or their own kind's in Mixed and Grand Tour.
- Aim, checked by simulation: as good as the rivals wins about half to
  three-quarters, 1.5 times as good nearly always, 0.6 rarely; not using the
  special move costs about as much as a third of your skill. The Top rivals are tougher
  than the Expert cups (735 to 1575 with their boost; the owner's wish): with perfect
  timing a dino needs around 900 in everything for their fifth race. The Colosseum:
  1.3 times as good clears a tier about 80% of the time (each bonk costs both
  sides the same stamina, set by the bout's level).
- Best times started over with the new speeds (`Cups.time_key` "b2_"); the
  old ones stay in the save, unseen.

- Exp from a race goes by its course (`RACE.PIECE_EXP`, `race._exp`): 2 for each
  piece of track in that piece's stat, +1 in the race's own stat for winning, and
  Stamina for half the pieces (at least 2). Timed with evenly matched rivals, a
  win pays about 27 a minute at every length (7 in 15 s … 21 in 48 s), near a
  treadmill's 30. In family races every dino of yours gets its share.

## Special moves

One per kind of dino (`Tune.SPECIAL`, `SPECIALS`; race.gd `_special`,
racer.gd `special`): Roly-Poly (blob), Horn Charge (triceratops), Sky Glide
(flyno), Stampede (run dino), Dolphin Dive (swim dino). E, ↓ or the button
over ⬆. The meter fills with the course (and a little with good timing), about
twice a race. HOME faster on its own kind of track, AWAY elsewhere. Rivals use
theirs from the Rival races up. Each dino's is on its card's About page.

Sky Glide flaps: three big strokes that lift it, then a glide with its wings
held out wide (`SPECIAL.GLIDE`, `Racer._glide_beat`; `Gait.spread`: a flyno's
wings stand up tall at rest, so wide is a good way down).

## The audience (crowd.gd)

Dinos of every kind and tint in the raceway's stands and the Colosseum
(`Tune.CROWD`), watching your racer, hopping and swaying, and cheering as you
come in to the finish or win; your own dinos who aren't racing get front
seats. Tiny models (`tools/make_crowd.py` → `models/crowd.glb`, under 1,000
triangles each; rerun it after changing a dino) drawn in batches (one
MultiMesh per kind and block of seats) and moved entirely in the shader
(`crowd_move.gdshaderinc`), so about 125 of them cost about 0.05 ms on this
PC. During a race they're only drawn within `SEEN` m.

## How they move (gait.gd)

Run, Swim and Fly each have four styles by skill (`Tune.GAITS`, blended):
toddles / jogs / runs / gallops, dog-paddles / paddles / crawl / dolphin,
flutters / flaps / flies / soars. In races, and in the garden (they get about
faster too; strolling is always calm, hurrying shows their best; practising
Fly goes from flutter-hops to real laps in the air).

## Every egg its own tint

`Eggs.tint` (`Tune.TINT`): a hatchling's color is its egg's, nudged in hue,
colorfulness and brightness, and picked to be unlike the dinos you have. Laid
eggs drift half as much. Reborn dinos keep their own color.

## Outfits

Overalls, raincoat, tutu, swim ring, puffer vest, island shirt, champion's
jacket (all "body") and the hero cape ("back", so it goes over a sweater but not
with the snail shell). The first pictures are in `concepts/body_wear/`.

- `tools/outfits.py` (run by make_models.py's `build_accessories`) measures each
  dino's body from collar to hem (`Fit`; the sweater's cuts, `SWEATER`, plus
  `SEAT` for the overalls and `CAPE`) and lays the cloth just over it. Rebuild a
  dino with `--only=<species>`.
- A piece can have parts, `Acc_<kind>__<part>`: `__BL` / `__BR` (trouser legs)
  ride on that leg; `__neck` and `__back` are hidden while something's worn in
  that slot, so a collar makes room for a scarf and a hood for a cape
  (`Gear.dress`).
- In `Tune.ACCESSORIES`: `cloth` (open cloth with an ink line), `over` (scarves
  and bandanas go on top of it), `trim_else` / `part_else` (used on colors where
  the usual one would vanish), `flutters`, `view` (its portrait's angle).
- The cape waves in the shader (`shaders/flutter.gdshaderinc`): a point's vertex
  alpha says how loose it is. `Gear.flutter` streams it out while its dino runs or
  flies; it lies down with a sleeping dino (`settle`).
- The island shirt's flowers are the gear shader's `pattern` 6, by the shirt's UVs.
- The champion's jacket is never sold (`prize`, no price) and comes only from the
  toughest contests (`Tune.CUPS.JACKETS`, `Cups.give_jacket`): the fifth race of
  each Expert cup, all four Top rivals, the Grand Tour, and the Colosseum's Champion
  tier. The last two have two colors each, one per win; a win skips colors
  you already have. The plaza's tickets show the next one. It goes in the
  wardrobe, never straight onto the dino. Contests won before they gave one count
  too (`Cups.late_jackets`, when a save is opened), and jackets from when the
  Beginner cups gave them stay yours.

Test: `--wardrobe=body --wear=overalls:blue`.

## Bows, hats and things for the back

Four bows, flower crown, straw hat, tiny top hat, little crown, propeller cap, toadstool cap
(head), three bowties (neck), backpack, wind-up key, sash with a bow, balloons (back).
The approved pictures are in `concepts/bows_and_more/`.

- They're not inside the dino models like the older ones (`"wear": true` in
  `Tune.ACCESSORIES`): `tools/make_wear.py` fits them over each finished dino and
  writes `models/wear/<species>.glb` + `.json`. After changing a dino's shape, rerun
  it for that dino (from the project's top folder), then `godot --headless --path godot --import`:
  `blender -b --factory-startup --python godot/tools/make_wear.py -- run_dino`
- **Hats sit straight, on the middle of the head** (the owner's wish), bows by the ear:
  `AT` in make_wear.py, per species. `TWEAKS` moves one for a second evolution that grows
  something right there. On the triceratops they tip forward about 25 degrees to lie along its
  frill (the owner's pick, B in `concepts/bows_and_more/5_sloped_hats.png`), still centered from side
  to side. `rest` bends a brim up wherever a head or frill would come through it.
- Solid pieces (hats, bows, the pack) keep their shape and go along with the skin under
  them (`Gear.ride`, from the `.json`): growing up, evolving, asleep. Bands, straps
  and sashes stretch with the body's own shape keys.
- Hats go over head spikes: whole spikes under one aren't drawn
  (`shaders/under_hat.gdshaderinc`; accents.py `tag` numbers them on the run dino
  and flyno). The run dino's crests, helmet and tuft: `Evolved.make_room`. A
  swim dino's fins stick up through a hat like ears.
- The propeller and the key turn faster the faster a dino goes, and balloons pull
  straight up, trail behind and sway (`Tune.WEAR`).

Test: `--focus=0 --wear=propeller_cap:red,bowtie:blue,balloons:pink`, `--sleep`, `--lean=run:1`.

## Wishes

Now and then a dino has something it would love to do today (`scripts/wishes.gd`,
`Tune.WISHES`): swim, race, wear something else, see a friend… A thought bubble
over its head shows it, petting the dino says it, and its card has it in words
with a Go button that starts it.

- Personality picks (`likes`), from what can come true in this garden just now
  (`_possible`), and never the same as last time. At most `OPEN` (2) dinos wish at
  a time in a garden, each once a day, whoever's gone longest without first.
- Nothing happens if you leave one: it's gone tomorrow. Keep it that way: a
  suggestion, never a chore.
- Only things you had a hand in count, not what a dino does by itself:
  `Wishes.did(data, kind, about)` where it happens. It pays `COINS`, Affection and
  Bond at once, and a heart fruit every `TREAT_EVERY` (5) wishes from the same
  dino; the celebration waits until the garden is showing.
- "Misses" is for a friend in another garden (or Dino Storage, once it's open);
  it comes true when they live in the same one.
- Seeing a friend ("pal", `Dino.go_see`, `Tune.FRIENDS` "SEE_…"): the owner wants it lenient. The dino goes after its friend wherever that one's off to; one that's
  strolling or sniffing stops a moment, one that's eating, swimming, bouncing or tending a plant is greeted as it goes on, and they never squabble. Only
  `SEE_NOT` (asleep, flying, racing…) has to wait. Setting either down near the other does it too. Zoomed in, the friend stays solid (`Dino.sees`) instead of fading.
- A new kind: a line in `KINDS`, when it's possible, what Go does (`start`), and
  `Wishes.did` where it happens. Nothing that gives a surprise away (the hole,
  Riff's face, dragonfruit).
- Saved per dino (`wish`, `wishes`: how many came true, on the About page).

Test: `--wish=swim` (or any other kind).

## The scrapbook

A sticker album of everything you've found (`scripts/scrapbook.gd`, `garden.open_scrapbook`; the owner's pick, "sticker album", of the drafts
in `concepts/scrapbook/`). A screen of its own like the shop, from the Scrapbook button under Decorate, which counts what's new.

- What's in it: `scripts/book.gd` (`Book`), saved as `Game.book`: "got" (a sticker's id → who, when), "photos", "prizes" taken, and "new".
  `Book.look()` runs every `Tune.BOOK.EVERY` s and finds dinos, second evolutions (leaning at least `EVOLVED`), rivals beaten in all five
  races and plants growing from seed; `Plant._grow_up` adds each stage. An older save gets what it can show for itself, without dates.
- Tabs: Dinos (five kinds, four second evolutions each), Rivals (they sign it), Garden (each plant's stages, your five gardens) and Memories.
  What you haven't found is a dashed gray shape with a hint (`Tune.BOOK.KINDS`, `TURNS`, `Scrapbook._how`). Never hint at the hole, Riff's
  face or dragonfruit. Wide windows show two pages, upright phones one.
- Full pages have a prize, taken with a button (`Tune.BOOK.PRIZES`, `Book.take_prize`): five kinds → a Pearl egg, then all twenty second
  evolutions → an Opal egg; eight rivals → a golden trophy (Tune.DECOR "trophy", "prize": never for sale); all the plants → one of every seed.
- Memories are real photos, taken by themselves (`scripts/snaps.gd`, `Snaps.take`, `Tune.BOOK.MOMENTS`): a second small camera looks for an
  angle with nothing in the way. Hatching, growing up, birthdays, cups and grown trees always; huddles, naps, songs and the like only
  once every `AGAIN_DAYS` days. At most `PHOTOS`; the everyday ones go first. They're files in `user://photos`, and travel in a saved file
  ("Save to a file", `Book.pack`) but not in the ordinary save. To leave something out of photos, put it on `Snaps.HIDDEN` (the gold ring is).
- Stickers: `python tools/make_stickers.py` (`art/ui/book/`, each with its gray shape). Rerun it after changing how a dino, rival or plant looks:
  first `concepts/scrapbook/take_photos.gd` for the pictures it cuts out.
- Dreams (`concepts/dino_dreams/`) would be a fifth tab: only if the owner says so.

Test: `--scrapbook[=dinos|rivals|garden|memories[,page]] [--found=all|some[,old]] [--bookat=SECONDS]`; photos in tests go to `user://test_photos`.

## The sweater and what goes over it

The sweater is knitted as an even grid of rings from the base of the neck to
just in front of the back legs (`SWEATER` says where each end cuts through each
dino, `KNITS` the stitches, ribbed ends and zigzag; make_models.py
`acc_sweater`), so its edges stay clean. Bandanas and scarves carry an "over"
shape that lifts them onto the sweater (`push_over`, `add_over_key`); `gear.gd`
turns it on when both are worn.

## Faces, and the two starting eggs

A new game starts with two eggs about to hatch (`Tune.STARTER_EGGS`,
`Game.new_game`): random colors, names nobody else has (`Tune.NAMES`,
`Game.fresh_name`), personalities and faces. Test runs start with Pip and
Clover, grown up; `--starteggs` gives them the eggs.

Faces (the owner's list; `scripts/dino_face.gd`, `Tune.FACES`, `DinoData.face`):
sleepy, always cheerful, shy or bold eyes, and a little v or ^, a smile, a
frown, a squiggle or a wonky mouth. Most dinos with no strong leaning look the
way dinos always have (round eyes, no mouth: the owner's wish); the more one
trait stands out, the likelier a face that goes with it. About 4 in 10 are
plain. The sleepy, shy and bold eyes are the standard slim eye with its
top under a small lid, never a wider eye (the owner's wish; `LIDS` in
make_faces.py; the drafts, with little brows, wide eyes and lashes for later, are
in `concepts/standard_eyes/`). Mouths stay short and low, just above the underside of the snout (`MOUTH_H`;
the swim dino's a little higher): the owner found wide ones uncanny. A frown turns into a smile while it's petted or cheering; the >~<
and sulking faces take the mouth's place. A dino keeps its face when it evolves
or is reborn, and one from before
there were faces gets one when its save is opened, from the personality it has
by then (always the same one: it goes by its id). The rivals and other racers
keep their own. The models
(`models/face_<dino>.glb`) are sculpted onto each head by `tools/make_faces.py`:
rerun it after changing a head. Pictures: `concepts/faces/` (`make_sheets.py`).

## The hole, and Dino Storage

Every garden has a small hole (`scripts/hole.gd`, `Tune.HOLE`, drawn by
`shaders/hole.gdshader`; it finds free ground near its spot and keeps it).
Drop a dino on it and it falls in, and that's all you hear. The game never
says a word about it until the "Psst!" (the owner's joke: no messages, no hint
by the pointer, nothing on the dark screen but Back; keep it that way). Peeking
(`scripts/hole_peek.gd`) shows only the dark, with a slow, rumbling
waterfall: a track from the owner (`audio/ambience_hole.wav`, a 40 s loop cut
from its middle; `Music.ambience`), cut dead when the lights click on. The dinos wait in
`Game.pit`. Each of the first three makes the
hole groan, shake the ground and stretch wider (`_stretch`, `GROWS`) while
everyone stops to stare; it shrinks back once the lights are on.
After the third the hole goes "Psst!", and a peek finds the lights
coming on: a click, and there's one of them asleep in a parking bay; click,
click; the garage's music drops in with the last one and they all wake up.
Then the camera pulls back while row after row of empty bays lights up, until
you can see they're in a cardboard box so big its bottom fills the screen
(`HolePeek.BoxView`, in the garage's colors; it says TOTALLY EMPTY). That opens Dino Storage
(`Game.light_the_hole`, `Game.box`, `Game.storage_open`): in the menu under
Gardens, on the card's Home page, by tapping any hole, or by dropping a dino
in. It's a parking garage in there (the owner's
idea; `scripts/garage.gd`, `Tune.GARAGE`, `garden.open_storage`), a place of
its own like the plaza: dark cardboard walls, posts striped like a car park's,
a numbered bay per dino. Everyone dozes until a spotlight clicks on over the
one you've picked (❮ ❯, ← → or tap a dino; drag to turn it round), with its
stats beside it and Bring out (Enter). Only dinos near the picked one are
there (`SEE`). Its music is written out by hand in `tools/make_music.py`
(`render_garage`): a smooth, funky loop echoing off concrete. Test:
`--garage=7`. Saves from before the hole that already had dinos stored keep Storage
open (`Game.hole.kept`). Your last dino won't go down. Test: `--hole=3`.

How they get back up (the owner's idea; `scripts/lift.gd`, `scripts/bronto.gd`,
`Tune.LIFT`): an enormous bronto lives under the garage with a square of its
floor taped to his head, so the bay under the spotlight is always his lid (the
tape is all on the underside, so the bay looks like any other). Bring out: the bay rattles and lifts, there he is, up
goes the neck; the hole in the garden groans open, out they pop, he dips his head, your
dino slides to the edge and leaps off, and he sinks and shuts the lid. You see all of that the first
time (`Game.hole.lifted`) and whenever the last one leaves; otherwise a
3-second version that stays in the garage. A tap, Enter, Space or Esc skips
it. Before he comes up the ground shakes, and your dino looks down at it uneasily,
sweating; then the bay bursts up and it jumps out of its skin (`_fright`;
`Racer.peer`, `startled`). Never show his body: only ever a head and a very long neck. Model:
`tools/make_bronto.py` (straight neck in the very middle; "bow1" / "bow2" shape
keys bend it, and `Bronto.pose` moves the eyes, tape and lid the same way, so
the numbers must match). The ground would hide whatever's down a hole
(it's only drawn on the grass), so he and his passenger wear copies of their
shaders that show through the opening and darken with depth (`scripts/sunk.gd`,
`shaders/sunk.gdshaderinc`): one unbroken neck from any angle. The camera
keeps the side you were looking from unless something big is in the way
(`_clear_view`). While it's wide open, things too close are nudged aside and
dinos step back (`hole._clear`, `make_way`), then go back. Test:
`--garage=5 --lift`, `--lift=short`; `--garage=1 --lift` is the last one leaving.

Keeping it smooth: a phone stops for a moment the first time anything is drawn,
and again for every new mix of lights on it. So what the ride needs is drawn
once, tiny, as the garden loads (`Sunk.warm`); the garage's looks are drawn one
at a time in a hidden picture while you play (`scripts/warm_up.gd`, lit like
the garage: add new kinds of material there); the garage's lights and the hole
under the lid are always there, turned down, never switched on; nothing is
rebuilt when a dino leaves (`garage._close_ranks`); and the picture's sharpness
and autosave wait (`Screen.hold`). To check, time the frames in the browser and
count `linkProgram` calls: there should be none after Bring out.

Dinos walk round the hole, never over it (the owner's wish): `garden.route` adds
the turns (`_round_hole`, `Tune.HOLE` `KEEP_OFF`, `WALK_ROUND`), the shorter way
round that stays dry, and `garden.clamp_to_lawn`, nudges and shoves keep off it
too. Flying over it is fine.

Nothing grows over the hole at any size: the grass leaves it out in its shader
(`Lawn.open_ground`), and little flowers and stones under it tuck away.

## Race tracks, one garden at a time

The track on each garden's front lawn (`scripts/practice.gd`) is bought in the
Shop's Plants & toys tab (`Tune.PRACTICE.PRICE`, `Game.has_track`,
`Game.buy_track`; pictures `art/ui/things/race_track_<garden>.webp`). The
ground it needs is kept clear of the hole; decorations on it step aside when
it's built. Test: `--track` (or `--practice=…`) gives you all of them.

## A small download, a quick start and light menus

- Models are imported without `create_shadow_meshes` (extra copies used only for
  drawing shadows: 30 MB of the download, and no slower without them). New ones
  get that from `importer_defaults` in project.godot.
- Every web build is packed again by `tools/squeeze/squeeze.gd` (in the project's top folder), both the test server's and
  the published one: Godot packs models in slices of 4 KB, which packs badly; as one piece each they're a third smaller
  and exactly the same once unpacked (the tool checks). 153 MB became 111. Most of what's left is the
  dinos, each with all its evolutions' shapes and its clothes fitted to them.
- Scripts that use Tune a lot start with `const Tune := preload("res://scripts/tune.gd")`:
  the same settings, but the game is read in much faster (each mention of an
  autoload by its own name costs half a millisecond). Do that in new scripts.
- Sounds are made while you play, a moment each frame (`Sfx._process`), or right
  when one's wanted.
- In a browser everything gets ready behind the loading screen, below
  (`garden._stagger`, `_join_in`, `_open_up`).
- Menus: anything set every frame goes through `Ui.px` / `Ui.ink`, which only
  touch it if it's changed (setting a letter size measures all its words
  again). `hud._process` works out the layout only when what it goes by has
  changed, or every `LOOK_AGAIN` frames.

## The loading screen

In browsers a teal baby blob hops up and flutters its little wings while something big gets
ready. It's part of the web page (`web_shell/loading.js`, linked by the export preset's
`html/head_include`), not of the game, and only moves one picture about, which the browser can
do by itself, so it keeps moving while the game is too busy to draw. The game's side is
`scripts/loading.gd`.

- The dino is a film of the real 3D baby: a dozen poses, all in one small picture
  (`loading/hop.webp`), played like a flip book. `python godot/tools/make_loading.py` films it
  (`tools/film_loading.gd`: `POSES`, `FLAPS` for the flutter, and `FAR`, how high the wing behind goes) and packs it; run it again
  after changing the baby blob. The hop itself is in loading.js: `HOP` (which pose when) and
  `MOVES` (how high, and how it squashes and stretches).
- Keep it this light: one picture, nothing going by, a plain sky and hill. An earlier one ran past
  trees and flowers; they were more to download and took a lot of a phone's graphics
  memory, and they didn't always show up. The dino only comes in once its whole picture is here.
- Keep everything to moving, turning, scaling and fading, and don't use `steps()`: iPhones
  can't run that by themselves.
- As the game opens it stays until the garden is complete and runs smoothly
  (`garden._open_up`). New things that show up in the first moments (a new kind of puff or
  floating word) go in `_firsts` there, so their looks are ready too.
- `Loading.over(work, words)` does something behind it: the first trip to the Stadium, to
  Dino Storage and to each garden, and a race or bout started before `WarmUp` is done.
- It always goes away by itself after 30 seconds, and when the page has an error to show.
- On computers without a browser it does nothing: the work is simply done.

## Keeping the garden smooth on phones

What it looks like doesn't change with any of these; keep to them in new things:

- A dino's shape keys are set through `Look.shape`, which only touches one that
  has changed. Setting one at all makes the graphics chip work out the whole body
  again, and it used to happen for every dino, every frame.
- The little flowers, grass, plants and stones (up to 206 in a garden) are drawn
  together as one shape while Decorate is closed (`scripts/small_plants.gd`), and
  each on its own while it's open. The shapes are ready-made: rerun
  `tools/bake_small.gd` after changing a garden's scenery or layout.
- Buttons and icons made of many circles and lines are drawn with a `Pen`
  (`scripts/pen.gd`), which makes them one drawing instead of dozens.
- Eyes cast no shadow of their own (they're inside the head's).
- In browsers the ink lines are left out of the shadows' drawings, where nobody sees
  them (`ALPHA` in `outline.gdshader`, `Look._ink`): about a sixth less to draw.
- Short-lived things that make their own material (`garden.color_puff`) call `Look.keep`, or
  their look is prepared again every time one appears.
- The test server shows the frames per second beside the build number.

### Going to the Stadium, races and the Colosseum

The first time something is drawn, the graphics chip has to prepare its look (a shader),
once for every mix of light. A race needs some seventy, and a browser stops while it does it. So:

- `Look.keep` holds on to every look the Stadium, a race or a bout has used. Before, Godot
  forgot them on the way out and prepared some fifty again on every visit.
- The Stadium's own are prepared on the first trip there, behind the loading screen.
- `WarmUp` (`scripts/warm_up.gd`) gets races' and bouts' ready one at a time while one is
  being picked. When one of those places
  gets a new kind of look (a new shader, or a new sort of plain material), add it to `_looks`.
- Raceway island is built once, in small steps, and kept (`Raceway.open`, `get_ready`).
  Anything a race changes on it must be put back in `Raceway.put_away`.
- Models used there stay loaded (`Look.file`), and so does the races' sky.

## Keeping races and bouts smooth on phones

What slows phones down is mostly how many separate things are drawn each frame
(every mesh, again for its ink line, again for each split of the shadows), not
the game's own code. So: sets built from many plain shapes are fused into one
mesh per color (`Look.fuse`: the Colosseum's 190 stone blocks, hoops, barriers,
goals), small bits cast no shadows, races only draw shadows within 48 m, and
the ring uses one shadow split. The Colosseum went from ~655 draws a frame to
~180, races from ~540 to ~440. Emoji used mid-race are drawn once beforehand
(`Racer.warm`). On slow phones `Screen._keep_smooth` softens the 3D picture;
that switch freezes a browser for up to a second, so it only happens at calm
moments or on the way to the next place, never mid-race, and each device
remembers what worked (localStorage `fdwSoft3`, a month). It only judges by calm moments: from 8 s
after the loading screen lifts, leaving out the slowest tenth of the pictures. The first
softer picture gets most looks ready again, so that's rehearsed behind the loading screen
(`Screen.rehearse`). Neither races nor bouts autosave while they're on
(`Game.hold_saves`).

## Swim practice

Paddles, dips and the race track's pool build Swim by the second in the water,
like the workouts: an exp section every `Tune.POND.EXP_EVERY` (3 s) and a
Stamina one every `STAMINA_EVERY` (6 s), handed out as it swims
(`Dino.swim_begin` / `_swim_tick` / `swim_end`). Great swimmers are across in a
few seconds, so each swim is worth at least `SWIM_EXP` / `DIP_SWIM_EXP` (the
pool: `Tune.PRACTICE.EXP`).

The ponds have room for about six dinos. They paddle round and round, all the same
way, each starting in the widest gap (`Dino._lane_gap`, `Tune.POND.LAP`) and holding
back when somebody's right in front. Walks go round the pond by the shortest dry way
(`garden._round_pond`), and dinos get in and out at the nearest bank
(`GardenMap.bank_near`).

## How wings turn

Everything that moves a wing goes through `Gait.wing` (`Tune.WING_TURN`): the garden, races and the loading film. An upstroke eases off where
the wings stand upright (`TOP`; a flyno's stand up tall already, so it has its own). Any further and they folded in over the neck, into the
back of the head (worst on the baby) and each other; a downstroke reaches further instead, so a beat is as big as before. Pressed back
(galloping, or through a ring) they tip back and down rather than turning in, or they'd cross behind the back. After changing wings, a head or
how something flaps, look at the top, bottom and swept-back ends of a beat from behind and above, at every wing size.

## Keeping fit by themselves

Left alone, a dino now and then does a little training of its own (`Dino.exercise`, `Tune.EXERCISE`): a dip in the
pond (Swim), a run round the lawn (Run), flapping about, or a real flight once it can (Fly), or practicing its bonk on a
tree, gently, so the fruit stays up (Power). It costs nothing. All four are worth about the same, and none
is a favorite: its own kind's and the one it leans toward are only a bit likelier, and what it did last time is less likely. (A dip
used to be the only one always on offer: nine tenths of what dinos learned by themselves was Swim.) `OFTEN` evens them out, as
tag counts as running too. After changing it, or adding something dinos train at by themselves, let a few gardens run fast with nobody
in them and count what each stat got (`Game.trained`): they should come out about even, over 20 minutes or more.

## Floating

Just lying about in the water (`Dino.float_about`, `Tune.FLOAT`): no exp at all, and it
costs nothing; a little Rest and Love is all that comes of it. It's always the dino's own idea (a fancy
for it, staying in after a swim, or joining a friend who's floating), about a tenth of its time or less:
the owner took its button off the card, so don't bring one back. Each picks a quiet spot clear of the others
and the lily pads (`garden.water_patch`; the pads are in the layout's `pads`), then lies on
its tummy or its back, toes up, eyes mostly shut, drifting and slowly turning so its head
stays over the water. Friends floating near each other get a little friendlier. At the
Beach they float in the sea. Zoomed in on a dino in the water, the camera looks down a
bit more (`CAMERA.FOCUS_WATER`), to see over the bank. Test: `--float=6` (that many
dinos), `--float=2,back` / `,tummy`.

## Neon Night's grass

The painted lawn (`scripts/lawn.gd`) in the ground's own purples: `Tune.LAWN.LOOKS`
holds what a garden does differently (its grass's color, `KEY`, since it isn't
green; its patches; `TIP_GLOW`, a soft glow at the blades' tips that swells on the
beat). Drafts: `concepts/neon_grass/`.

## Ink lines

Only what dinos use has an ink line: dinos, fruit trees and bushes, toys,
nests, the boombox, the bell, eggs, the hole and the race track
(`Decor.used`). Scenery has none (pines, rocks, grass, lanterns, fences, the
stones round water, bridges, cliffs, the raceway's trees), so the eye finds
what matters. The little dino pictures (`portraits.gd`) have bolder lines
(`BOLD`), to match the menus.

The line is the model drawn again, a bit fatter, so it must never cast a shadow
itself: it once threw odd hard patches onto the dino it goes round (cheeks,
flanks, necks), worst in the Colosseum. The outline shaders step aside while the
sun's shadows are drawn (`IN_SHADOW_PASS`); do the same in any new one.

## How to play

The ? under Shop and Decorate (the owner wants it right there, not in a menu;
also Settings → Help): fourteen short lessons (`scripts/how_to.gd` `LESSONS`), each a
looping clip and two or three lines, worded for touch or for a mouse and keys
(`hud._fill_help`, `_fill_lesson`). The ? swells gently until it's been
opened once (`Game.unlocks` "how_to"). The
clips are recorded from the real game with the owner's hand showing the taps:
`python godot/tools/make_howto.py [names]` (what happens in each:
`tools/record_howto.gd`); do it again when what they show changes. The hole,
Riff's face and dragonfruit are left out on purpose: they're surprises.

## What can be picked

Scenery and decorations dinos do nothing with (`Decor.used` is false: rocks,
pines, lanterns, fences…) only glow, and can be picked, turned or moved, while
Decorate is open (`garden._just_to_look_at`); the rest of the time taps and
drags go past them. Trees, bushes, toys, nests and the boombox always work.

## Touches

Never use something a finger is on without checking `garden._is_gone(node)`: an
egg that hatched under a finger crashed the game in the middle of that touch,
so the finger's lift was never heard, and every touch after it counted as a
second finger (taps did nothing, dragging turned the camera). `screen.gd` also
asks the web page which fingers are really down and drops phantom ones, and
two thumbs tapping fast count as taps (`_end_pinch`).

## Results cards

`HudParts.Sheet` is the card over the game after (and before) a race, after a
bout and after a garden minigame: a black frame, a colored strip with its
title and your dino's face (`head`), and a page (`fill`) of lines, black tags
(time, coins, exp in the stats' colors: `exp_tag`) and bright strips for
anything newly opened or won ("news"). Use it for any new card like these.

## Enter confirms

Enter presses a screen's main button, as Esc backs out: wrap the button in
`Ui.confirm` (`Screen.confirm` presses the topmost one showing). Start and the
next race, Start bout, Again after a minigame, "Play this one" for a save, home
from the fortune teller; it also puts down what you're placing, picks on the
wheel and enters from the plaza. Typing a name, Enter only saves the name.

## Riff, the Fly rival

He was called Thistle until the owner renamed him: "thistle" is still his id in the code, his files
and saves, so nobody loses their races with him. From the owner's flying drawing (`concepts/rival/0_your_drawing.png`): an edgy
flyno in black-rimmed sunglasses (they are glasses, not eyes) with one fang
pointing down from his top lip and always a smug smirk, friendlier than he
seems. `models/thistle.glb` is built by `tools/make_thistle.py` (rerun it after
changing the Flyno's body); `DinoData.look` "thistle" puts it on (`Tune.LOOKS`:
his other colors, how his shades move; `racer.gd` `_own_look`). Only racers can
wear a look, not garden dinos.

His five one-on-one Fly races sit beside Bramble's under Rivals in the plaza
(level "rival", event "fly"; open after the Beginner Fly cup). Nobody
sees his face until he's beaten in the 5th of them (the owner's idea: suspense):
his shades stay down however often he loses, in any cup. Then, with the results,
a breath, a drum roll, and they slide up onto his forehead, with a blush and
sparkles (`race._unmask`, `Racer.fond`, `Says.shine`); from then on he starts
every race against that dino like that, and has his "again" lines. Race 3 opens slick shades in the shop
(`Tune.CUPS.CAST` "opens"), the 5th gives an egg. He's in the Intermediate and
Expert Fly cups too.

Rivals talk (`HudParts.Says`): a speech bubble beside a moving portrait
(`Portraits.live`) on the map before the race and with the results. What they
say is in `Tune.CUPS.RIVAL_LINES` ("meet", "fond", "won", "lost", "opens"),
each [words, description]. The owner wants only words said out loud in the
bubble: no "says Riff", and what they're doing goes on its own line under it. Test: `--race=rival,fly,2 --go --auto --stats=400`.

## The Run and Swim rivals

From `concepts/run_swim_rivals`: **Burr** (Run: small, scruffy, can't stand still)
and **Nettle** (Swim: a pirate captain whose eyepatch swaps eyes race by race) sit
beside Bramble and Riff under Rivals. Beat one in all five of their races and the
**Top rivals** level (`"toprival"`) opens for that event: **Teasel** (Run: a track star
who times everything; `{gap}` in a line is the race's real gap, `Cups.gap_words`) and **Sundew** (Swim: fast asleep, a frog on her lily pad hat).
Everyone is in `Tune.CUPS.CAST` (name, colors, look, what they open in the shop:
nose bandage, eyepatch, sweatband, lily pad hat, each at race 3) and says their
`RIVAL_LINES`. After race 5 each shows another side (`Tune.LOOKS` "REVEAL",
`race._unmask`): the patch comes off, Sundew wakes up, Teasel smiles, Burr falls
asleep mid-sentence. Burr and Nettle also race in their Intermediate and Expert
cups. Models: `tools/make_rivals.py` (rerun after changing the run or swim dino's
body). Burr wears no burrs or tufts on his chest and a calm polka dot sock (the
owner's wishes). Test: `--race=toprival,swim,4 --go --auto --stats=3000`.

The other two Top rivals, from `concepts/fly_power_rivals`, open by beating Riff
and Bramble: **Edelweiss** (Fly: the grand old ace who taught Riff; after race 5 he
owns up to being scared of heights) and **Holly** (Power: dainty, perfectly polite,
hugely strong; after race 5 she laughs until she snorts and her bow goes crooked).
Edelweiss is a flyno all the way into its Fly evolution (the owner's idea), built that way
(`Kind("flyno", leans="fly")`, from flyno_evolutions.py): the big feathered wings with
accent tips, the kite before his flower tail, and a collar of cloud with the petals of an
edelweiss lying on it. His flying cap takes the place of the crest. He never leans in the game itself.
Holly's horns are candy canes, a red and a green stripe winding once round over white,
with one sprig of holly and nothing else on her head: the owner found more too busy.
She has a soft little v for a mouth (Bramble's frown, the other way up), no eyebrows,
and two fine lashes that are part of each eye, so they close with it (`LASHES`). They open
the flying cap and the holly sprig in the shop. Models: `tools/make_top_rivals.py`
(`--only=holly`; rerun after changing the triceratops's or flyno's body). A look's
parts named `Was` / `Now` are before / after the reveal, and `Just` are drops that fly
for a moment (`Tune.LOOKS` "just", `just_when`; `racer._show_just`).

## Personality

Six traits, 0 to 1 (`DinoData.traits`, `Tune.TRAITS`); how it works is
`Tune.NATURE`. `lean(trait)` is how much one shows (nothing below 0.25, fully
from 0.75: dinos hatch with 0.2 to 0.6, so ask `lean`, never for a value only a
fortune card reaches). `manner()` is the one that stands out, "" if none does.

- **Raising** (`DinoData.live`, `Game.live`, `NATURE.FROM`): petting, playing,
  flying, racing, exploring and so on each nudge a trait, a little an hour at
  most and faster as a baby. The others drift back toward what it hatched with
  (`born`), so it becomes what you do most. You're told when a trait passes 0.5,
  0.7 or 0.9. Its face stays the one it hatched with.
- **Babies** (`nature_from`, in `breed_egg`) take each trait partly from one
  parent or the other, now and then with a surprise, and a face to match.
- **Habits** (`scripts/nature.gd`, asked by `Dino._think`): curious dinos sniff
  at things, look at what you've just placed (`placed`) and wander farther; shy
  ones hide when startled (`startle`: the ball, a bashed tree, the bell) and keep
  close to their favorite; brave ones go first, lead walks and check on whoever's
  hiding. Not when tired, hungry or sulking.
- **Pairs**: a brave one coaxes a shy one along, two playful ones sneak up on
  somebody (never a shy dino or a baby), a bossy one hogs a nest until someone
  objects.
- **You** (`welcome`, a moment after a garden opens, every 5 minutes at most):
  friendly dinos come running; a shy one peeks at first and, once it trusts you
  (`trust`, from its Bond), is the first to come. `Dino._shy_pet`.
- **Races** (`Racer.strike`, `Cups.manner`): each manner has its own pose on the
  starting line and way of winning or losing. Past the line racers turn to face
  you, and the camera keeps yours above the results. Named opponents have a
  manner that suits them (`Cups.MANNERS`: Bramble is meek, so shy).

Test: `--nature=inspect|hide|close|lead|coax|prank|hog|welcome|peek`.

## The toys

Dreamy pastels (`DREAM_…`, `soft_star` in make_models.py). The trampoline is
a ring of cloud puffs round a dawn-sky mat with a crescent moon; stars drift
round it (`Glow_Orbit`, turned by decor.gd, faster while someone bounces),
the cloud puffs out as the mat dips and every bounce gives a puff of color
(`Tune.TOYS.TRAMPOLINE.PUFFS`). The ball is a pearly swirl with stars; the
Beach keeps the classic beach ball (`ball_beach.glb`). Neon Night's treadmill
has a glowing crescent and star on its handlebar. What the zoomed-in dino is
using never fades (`_fade_around_focus`).

The classic trampoline (`trampoline_plain`: a blue rim round a dark mat) is sold
beside the cloud one and trains the same. Only the cloud (`"cloud"` in
`Tune.DECOR`) puffs, and `"no_snow"` keeps Frosty Field's snow off a mat.

## Pastimes: what dinos do with the decorations

`scripts/pastimes.gd` (`garden.pastimes`), tuning in `Tune.PASTIMES`; which
decoration does what is its `"toy"` in `Tune.DECOR`. Dinos do these by
themselves now and then (`keen`: by personality, more when bored), or tap one
to send yours. Bought ones and the gardens' own work the same.

- **Sandcastle** (`castle`): pats it into shape, or pounces on it (playful and
  bossy ones more), looks guilty, and builds it again.
- **Snowman**: bonks its head off (it hops back on) or sits with it.
  His ink line sits behind him (`Tune.DECOR` "line_push", `Look.outline_behind`), so it
  only goes round the outside: round each eye, cheek and button it looked uncanny.
- **Igloo**: peekaboo from the door, or a nap inside (tired dinos use it like a
  nest). They crawl through the tunnel (`_duck`), and walks go round it.
  It's big enough for every dino as it is (they used to shrink to get in): the way in is about 2.1 m wide and
  2 m high in the game (`IGLOO` in decor_models.py, `Tune.DECOR` "scale"). They crawl in flat on their tummies with
  their wings folded away (`pastimes._duck`, the "tuck" pose; the swim dino's flippers fold back), come right out
  of the tunnel for the "boo", and nap flat with their head out of the door instead of curled up, which is
  wider than the tunnel (`Dino._in_igloo`). Only the very biggest wings brush the arch for a moment.
- **Sled**: a ride in circles, as wide as there's room for (`LOOPS`).
- **Deck chair, umbrella's towel, stone bench** (`lounge`): laze about for Rest.
- **Broken pillar** (`statue`): climbs up and strikes poses.
- **The temple's bell**: a dino hops up and bonks it.
- **Body language, not words** (the owner's wish): no floating "oops" or "ta-da".
  `_guilty` freezes, looks round, droops and peeks at you; `_proud` steps back,
  tilts its head, pats once more and puffs up. Poses are `Dino.strike` (sit,
  flop, pitch, head, tilt, rear, paws, wings, small).
- Moving parts (`SnowHead`, `ArmL`, `Castle`, `Flag`…; an empty `Stand` marks
  where a dino goes) are found by name in `decor.gd` (`_move_parts`).
- Test: `--decor=igloo,3,3 --toy=igloo` (any of them), `--toy=scn_castle
  --splat` (always pounces), `--bonkbell`.

## Fetch, "what now?" and pounces

`scripts/play.gd` (`garden.play`), tuning in `Tune.POUNCE`; learned from cats.

- **Fetch**: tap or throw the ball and a playful, rested dino nearby (`mood`)
  chases it, crouches, wiggles, pounces (sometimes it squirts away), carries it
  to the front of the lawn (`garden.near_you`), drops it, and bows and hops
  waiting for another throw (`WAITS`). It does `ROUNDS` before it's played out.
  The ball can be taken right out of its mouth (`Decor.taken`).
- **"What now?"**: a less playful one runs after it for a bit, stops, and
  turns to stare at you.
- **By itself** a dino pounces on the ball and bats it about (`play_ball`).
- **Stalking**: a playful dino creeps up behind a friend and pounces: a fright,
  then giggles or tag, or a huff if they aren't close (a stamp, its back turned, nose in the air). Now and then it's
  noticed and pretends nothing's going on. Tag can end in a pounce too.
- The motions are in `dino.gd`: `_crouch_goal` (chest down, wiggling),
  `leap`, `_tilt_goal`, and `ball_point` (its mouth, or a run dino's hands).
  A ball in front of a dino, or in its mouth, wins the tap (`_pick`).

## Time of day and clouds

The garden follows the computer's clock (`scripts/daylight.gd`,
`Tune.DAY`): pink-gold mornings, bright days, orange evenings and starry
blue nights. The sun's color, height and direction change (always shining
from the front), the space sky's glow, the ambient light and the clouds
change with it, and lanterns glow brighter after dark
(`LANTERN_BOOST`). The light is checked every few seconds; the sky is
redrawn only every ~5 minutes of clock time (redrawing it makes Godot
redo its lighting). Races and the Colosseum keep their daytime sky. Test:
`--hour=21.5`.

Clouds are puffs of squashed round blobs with an outline (`_cloud` in
garden.gd, `Tune.CLOUDS`), drifting left to right and coming round again.
They share one material, so the time of day tints them all.

## Personal space, turning decor, garden-themed decor

Dinos don't merge into each other: each body is two circles seen from
above (chest and rump, measured from the model: `Dino.footprint`), and
where two overlap they're eased apart (`garden.gd _keep_apart`,
`Tune.PERSONAL_SPACE`). A sleeping, eating or bashing dino barely budges
(the other steps aside); carried or flying ones are left alone. Nobody is
pushed into the water or into a tree. Test: `--crowd` piles every dino on
one spot and prints how far apart they are each second.

Decorations turn while you place or hold them: Q / E, the mouse wheel, or
the ⟲ ⟳ buttons: a tap is one step, holding turns smoothly (`turn_item`, `Tune.DECOR_TURN`). The turn is
saved with it (`rot`). Test: `--place=lantern --spin=90 --hold`. While the
camera's with a dino, Q / E and the wheel are always the camera's
(`garden.turning_item`). Tapping a tree, toy or nest just sends your dino to
it; it's only picked (its buttons come up) with Decorate open or no dino chosen
(`_tap_picks`). Holding any item still moves it and leaves it picked, any time.

Each garden has its own things in the shop (`Tune.DECOR` "garden"; the
Garden tab shows this garden's set first, with buttons for the others):
Orchard hay bale and birdhouse; Beach palm tree, beach umbrella,
sandcastle, deck chair, starfish, seashell; Frostlands snowman, snowy
pine, ice crystals, sled, igloo; Temple Garden Greek pillar, broken
pillar, amphora, stone bench. Built by make_models.py (`DECO_PROPS`,
mostly the gardens' own scenery props; `--only=deco` builds them all). The
Beach's, Frosty Field's and Temple's are modeled in `tools/decor_models.py`
(`Kit`: flat colored faces, low poly with a bit of detail), used by
make_models.py.
"low" decor is short, so it's only picked by tapping it.

### Decorate

`scripts/decorate.gd` (the screen) and garden.gd "Placing and moving things" and
"Undo"; from the draft in `concepts/decorate_menu/`.

- A slim strip along the bottom, so the garden stays in view (the camera lifts
  the lawn above it: `deco.lift`). Tabs: My things (what's put away), Plants,
  Toys, Cozy and Specials (each garden's own, this garden's first);
  `Decorate.things` sorts them from Tune.DECOR, so new decor finds its tab by
  itself. One row to swipe (or wheel, or the arrows with a mouse). On a phone held
  sideways the tabs sit beside the row.
- Pick one and it stays in hand (`garden.take_in_hand`): tap to put down as many
  as you like while the strip shrinks to a bar saying how many are left. Your own go
  first; after that each is paid for as it's put down, so Done or Esc costs
  nothing. What's in hand stays in `Game.storage` until it's down, so closing the
  game never loses it. On touch screens the next one waits a step further along
  (`_beside`). Two fingers twist it, or slide and pinch the view.
- Tap a thing and its buttons come up beside it: Turn (tap for a step, hold to
  turn), Move, Another (not for the garden's own scenery) and Put away. They're the
  same outside Decorate, for a thing that was held and moved. While Decorate is open
  a decoration wins the tap over a dino in front of it (`_pick`).
- Undo (or Ctrl + Z) takes back placing (with your coins), moving, turning and
  putting away, up to `UNDO_MAX` steps, until Decorate closes.

## Cliffs, waterfalls and the open beach

The cliffs (`build_cliffs`; the owner picked the soft layers, `concepts/cliffs/`
A): rounded layers of rock (`LAYERS`, `LAYER_ROWS`), and grass (or snow) hanging
over the rim in rounded tongues with real thickness (`CliffDrape`,
`CLIFF_DRAPE`). Each stream has worn a bed into the top (`CHANNEL`, `channel`)
and bends over a round lip between a few stones (`build_waterfall`,
`CliffStones`), with the wall stepping back behind the fall. `WALL_STEP` and
the rows keep it about as light as the old cliffs for phones.

The Beach is open: low dunes only round the back (`open_cliff`, tapering
off at both ends) and the sea along the front right (`SEA` in
make_models.py: a straight shore; `build_sea`). The sand slopes gently
into the water, the foam follows the shore, and the sea spills over the
edge of the floating disk (`Waterfall_Spill`). In the game the sea is the
beach's pond (`GardenMap.has_sea`, `sea_depth`, `shore_near`,
`sea_spot`): 🌊 Paddle wades in from the nearest shore and swims laps out
at sea (`Dino._swim_in_sea`). Decor left in the water by the change moves
to dry sand on load.

Drawing order: the falls and the water are both see-through, and see-through
things are drawn farthest first by each one's middle, so from some angles
the water sheet was drawn over the falls (they seemed to vanish). The falls'
material has `render_priority` 1 (always after the water) and the spray and
mist 2 (over the falls).

## Triceratops frill

From the owner's paintover (`paintover_refs/Triceratops_frill_paintover.png`):
the frill is the face itself flaring up, out and back into three big soft
lobes (one on top, one beside each cheek), not a plate behind the head.
make_models.py `TRIKE` ("face", "rim", "lobes", "bulge") and `frill()`; its
horns stand up straighter, its eyes sit a little lower (`TRIKE_FACE`) and its
wings a little further back and tipped back 8 degrees (`TRIKE["wings"]`).
The owner wants two things kept: the round outline of the frill, and the wings
well forward. The wings must never poke into the frill, so if they ever do,
bring the frill's whole edge in ("rim" and every lobe's y by the same amount)
rather than flattening the side lobes or moving the wings back. The whole frill turns with the head
(`frill_weight`), and neckwear and the sweater are fitted to the body without
the frill. The old plate is in `backups/triceratops_plate_frill.glb`. After
changing it, rerun `make_dragons.py -- --only=triceratops` too.

## Second evolutions

A triceratops, a grown blob, a swim dino, a run dino and a flyno keep changing with what they train (the owner's idea).

The triceratops's looks are from `concepts/trike_evolutions_dynamic/`, where Fly and Run are "perfect": don't change those two.

- **Swim**: wave horns, a webbed frill on spines, webbed feet. **Fly**: tall harp horns, a wavy
  airy frill, bigger wings. **Run**: horns and a spiky frill streaming back, leaner, longer legs.
  **Power**: bull horns, stockier, thick pointed scales round the frill. All keep the frill, horns and tail.

The blob's are the owner's picks from `concepts/blob_evolutions/` (`8_final_four.png`), each like a real dinosaur. A baby that
trains mostly one stat becomes another kind of dino, so these are for the ones that stay blobs:

- **Swim**: a spinosaur's low striped sail and an axolotl's frilly gills, a paddle of a tail, webbed feet, dots along its
  sides. **Fly**: a pteranodon's long crest, long wings with colored tips, a kite for a tail ball. **Run**: a parasaurolophus's
  ringed crest curling down behind its head (so nobody mixes it up with Fly's), lean, long legs, racing streaks.
  **Power**: an ankylosaur's blunt horns, armor and club tail, broad. All keep the round mouthless face and petal wings.

The swim dino's are from `concepts/swim_evolutions/` (`6_final_four.png`), each like a real reptile of the sea. Its tail
ball always ends the tail and is easy to make out (the owner's wish), and the fins on its head differ for each (the owner's too):

- **Swim**: an elasmosaurus's long swan neck, tall frilly head fins, dots along its sides. **Fly**: four broad fins like
  wings, long head fins swept back. **Run**: an ichthyosaur, sleek, with a fin on its back and a tail curving up as half a
  crescent with the ball at its point; low streamers on its head. **Power**: a henodus's tall, broad shell, short sturdy
  paddles on its head. All keep the round mouthless face and nub wings.

The run dino's are from `concepts/run_evolutions/` (`1_in_color.png`; the helmet is C in `5_power_helmet.png`), each like a real
dinosaur on two legs. The tail ball ends every tail:

- **Swim**: a baryonyx's long snout and big hooked claws, one soft fin from its head to its tail, webbed feet, dots.
  **Fly**: a microraptor's feathers down its arms, legs and tail, a tuft on its head. **Run**: a dilophosaurus's two tall
  crests, long legs, racing stripes; compact and upright, its weight over its feet (a longer body looked about to topple over).
  **Power**: a pachycephalosaurus's thick round helmet with a soft edge, bordered with knobs, and bumps down its back. The helmet
  has to read as a helmet (not a buzz cut, not an eggshell) and line up with its forehead: nothing peeks out past it.

The flyno's are from `concepts/flyno_evolutions/` (`12_final_four.png`), livelier and a little like dragons, all with its round
feathered wings. Each has a chest mane of its own (the owner's idea), and the puffball ends every tail:

- **Swim**: a sea dragon: a wavy fin from its brow to its hips, webbed ears and feet, dots, whiskers (the owner is fine with those),
  and fins on its chest opened out like an umbrella, from its own color through one between to the pale of its wings. No fins on its tail.
  **Fly**: a sky dragon: great wings with colored tips, its crest as it is, a collar of cloud, a small kite of a fin on its tail. No horns:
  dragonfruit gives those. **Run**: a crest swept back all the way down, a ringed tail, feathers at its heels, wings swept back,
  its chest in frills of two colors, each melting into the next and the top one out of its neck (the owner's pick, F in `concepts/flyno_run_fade/`). **Power**: a great shaggy mane, a crown of a crest, feather boots, plates down its back and tail. The pale
  patch on its chest goes: it peeked out between the top feathers (the owner's wish).

How it works, for all of them:

- **How far** (`Tune.LEANING`, `DinoData`): `align` says how much its training since it evolved has
  turned it toward each stat. Every section of exp, however it's earned, takes it `STEP` of what's left
  of the way (`lean_toward`) and as much off the others, so the four never add up to more than 1 and it can always change its mind.
  Stamina turns it nowhere. `leaning()` is that times its age: `YOUNG` of it shows just after
  it grows up, all of it from 1.5 years. "Fast growing" (Settings, for testing) turns 10 times as fast, at any age.
  Reborn dinos start again; dinos from before this get theirs worked out from their exp (`_lean_from_before`).
  It's saved, and it's in share codes. The card's About page says "Leaning toward Swim and Fly".
  Rivals with a look of their own, and Bramble, never lean.
- **The triceratops's model**: one `triceratops.glb` with four shape keys, `lean_swim` / `_fly` / `_run` / `_power`, on
  the skin, horns, legs, tail, scales and everything it wears. `tools/trike_evolutions.py` (used by
  make_models.py) sculpts each kind whole (`NUMBERS`, `HORNS`) and lays today's skin onto it (it prints
  how well each fits: "LAID"). `lean_…_curl` and `lean_…_swing` are what a kind changes about
  curling up and swinging its head. The frill has extra points for the spikes (`finer`), and the scales are a part of
  their own, "Studs", tucked inside the rim until it leans toward Power.
- **The blob's model**: the same four keys, on top of its "grown" shape (`tools/blob_evolutions.py`, `KINDS`). What today's blob hasn't
  got at all is a part of its own, `Evo_<stat>_<what>`: crests, gills, sail, armor, webbed toes. They sit tucked away inside it,
  hidden until it leans that way, then grow out. Dots, streaks and wing tips are minus numbers in the UVs, shown by
  toon_dino.gdshader's `later`. Tools that load `blob.glb` have to skip the `Evo_` parts (`make_crowd.py` does).
- **The swim dino's model**: the same again (`tools/swim_evolutions.py`, `KINDS`; each head fin is a line, a width and a wave,
  `fronds`). Swim's head goes so far up that everything on it (eyes, hats, glasses) is moved by the game (`Evolved.head`,
  `move_hats`). Asleep, its long neck has a sculpture of its own (`lying`, `LIE`): turned the usual way it got
  pinched thin at the shoulders. Scarves and bandanas sit low on it, where the skin doesn't stretch: `NECKWEAR`, and
  asleep `LOWER` in bake_naps.gd.
- **The run dino's model**: the same again (`tools/run_evolutions.py`, `KINDS`), its head moved by the game too. Today's spikes tuck themselves in as it
  leans any way. Its mouths have a `lean_swim` key, for the longer snout (`shape_face`; `make_faces.py` makes them). Asleep, `fold` says how far its arms fold in:
  its head lies on the right one, and a big hand or claw would poke up through it. The helmet has an ink line of its own round its rim (`Evolved.RIM_LINE`),
  drawn in only once the rim stands clear of the head (`RIM_FROM`), and it stays hidden before that (`SHOWS_LATER`): sooner, the line came through the skin
  as black gashes. Other new parts' lines grow with them (`LINE_GROWS`). Half-grown shapes were broken bits of spikes and knobs, so
  `tools/accents.py` (which make_models.py runs) makes each spike shrink where it stands (`shrink_spikes`) and knobs and bumps swell from buds (`bud`).
  After changing any of this, look at leans of .1 to .7 and mixes, not just the finished shapes, from behind and above too.
- **The flyno's model**: the same again (`tools/flyno_evolutions.py`, `KINDS`), borrowing most of run_evolutions.py (it has a copy of its own with
  the flyno's numbers and body put in). Its wings are the flyno's own, with a shape for each kind. Its plain chest ("Ruff") shrinks away early (`RUFF_GONE`) while the
  new mane grows in sooner than the rest (`FULL_SOON`), so a half-grown chest is never bare; the crest shrinks for all but Fly. Asleep, Run's bands stick to the skin (`stuck_on`) and Swim's fin lies
  down where the neck bends (`rounded_off`): turned the usual way they tore. The tail's rings and the pale patch are in UV2.y (accents.py), shown by
  toon_dino.gdshader's `rings` and `bib_off`. Riff and Edelweiss never lean.
- **Manes and clothes** (the owner's idea: tucked in, never just gone): `tools/tuck_manes.py` fits each mane against the clothes themselves as flyno.glb is
  saved, and `_tuck` in evolved.gd picks a shape. "band": pressed down only right under a scarf, bowtie or cape, fluffy above and below; "kerchief": the same
  under a bandana's corner; "tuck": in a sweater and the like, the lower rows go inside and the top one folds out over the collar (from half grown, Power's a bit later, `TUCKS_FROM`; before
  that it's all inside, and the plain fluffy chest stays over the collar, whole); "flat": all pressed down, for neckwear over a sweater. The plain flyno's chest ("Ruff") does all this too; its tuck is fitted so the middle tuft fills the gap between the two
  above it (`MIDDLE`). Asleep it's all inside a sweater, put away under a sleeping bandana, and fluffs up over
  a thin band. A new thing to wear on the neck or chest goes in that file's `BANDS`, `TOPS` or `UNDER`. How a row folds over: `LAPEL`, `FOLD`.
  To try numbers quickly: `blender -b --python tools/tuck_manes.py -- models/flyno.glb OUT.glb`.
- `accents.py` works out again which way every `Evo_` part faces from the part all grown (`straighten`): tucked away it's crumpled, and asleep
  that came out scratchy, with black cracks. (The blob's and swim dino's get this the next time they're rebuilt.)
- **In the game**: `scripts/evolved.gd` sets the keys and moves what isn't skin (legs, wings, tail, tail ball, how tall
  it stands; a triceratops's eyes) from `models/trike_evolutions.json` / `blob_evolutions.json` / `swim_evolutions.json` / `run_evolutions.json` / `flyno_evolutions.json`. Garden dinos change slowly (`SLOWLY`).
  A blob's sail or armor makes way for a shell, dragon spines or clothes in the same spot (`make_room`), and a party hat tips
  forward of a crest (blob_evolutions.py's `TIP`). The swim dino's shell makes way for a snail shell, tutu or swim ring too.
  A run dino's crests, tuft or helmet go under a winter hat or flying cap; a small party hat sits between the crests, and a lily pad on top of them.
  On a flyno, the mane tucks into clothes (above), most hats go over the crest, something on its back takes the place of
  what grows there, and a cape or back bow puts Power's tail plates away.
- **After changing a shape**: `make_models.py -- --only=triceratops`, `make_dragons.py -- --only=triceratops`,
  `godot --headless --path godot --import`, then `tools/bake_naps.gd -- --check --only=triceratops` (or `blob`, `swim_dino`, `run_dino` or `flyno` in all three; `make_wear.py -- flyno` too, before importing; for the run dino
  `make_faces.py -- --only=run_dino` too, if its snout changed).
  `accents.py` rounds its points off (`LIGHT`), so all those shapes stay a small download.
- Test: `--lean=run:1` or `--lean=swim:.5,power:.5` (with `--focus=0`, `--sleep`, `--dragon=moon`, `--race=…`);
  `--evolving=blob`, `--evolving=swim_dino`, `--evolving=run_dino` or `--evolving=flyno` for the others.

## 🐉 Dragonfruit

Three kinds (`dragon_pitaya`, `dragon_golden`, `dragon_moon` in `Tune.FRUITS`;
the shop's 🥚 tab at `Tune.DRAGON.PRICE` each, and Colosseum tier prizes).
Eating them grows a dino into a dragon, a part at a time (`Tune.DRAGON.AT`):
horn buds, full horns, spines, a new tail tip, then wings that keep growing
until ten fruit. Each part takes the look of the fruit that grew it, and a
different kind turns one grown part at a time into its look, so looks can be
mixed. Looks only, no stats. The card's 🧣 Wear page tucks parts away
(`dragon_off`); the 🌱 About page says how far along it is. Dragons now and
then hiccup smoke or sneeze a tiny flame (`dragon_quirk`), and may pass horn
buds on to a baby (`INHERIT`).

- Saved per dino as `dragon` ({"n": fruit eaten, part: look}) and `dragonOff`
  (`DinoData.eat_dragonfruit`, `dragon_look`).
- Models: `tools/make_dragons.py` (Blender; uses make_models.py's helpers)
  sculpts one `dragon_<look>_<model>.glb` per look and dino, plus the fruit.
  Rerun it after changing a dino's body in make_models.py. Parts on the body
  (`Dg…`) carry its shape keys, so they curl up asleep and swing in a bonk;
  `WingL/R_dragon` stand in for the wings, `TailTip` for the tail ball.
- `scripts/dragon.gd` (`Dragon.fit`) puts them on, for garden dinos
  (`Dino.dress`) and racers / fighters (`Racer.setup`) alike.
- Basket icons: `godot --path godot --script res://tools/draw_icons.gd -- --check --icons=dragon_moon`.
- Test: `--dragon=pitaya|golden|moon|mix[,N]` (`--dragon2` for dino 1),
  `--feeddragon=LOOK`.

## 🎮 Garden minigames

Quick 45-second games right in the garden, one per stat, from the dino
card's 🎮 Games button (`scripts/minigame.gd`, settings in
`Tune.MINIGAMES`):

- ⭐ **Star Dash** (Run): stars pop up on the lawn and fade; gold ones are
  worth 3 and fade sooner.
- 🐟 **Fish Catch** (Swim): the dino swims in the pond (at the Beach, the
  shallows) after darting fish; the camera comes in closer and looks down.
- 🎈 **Balloon Pop** (Fly): the dino flies at a set height popping
  balloons (the golden one is a star). Grumpy storm clouds drift after it, at most
  `STORMS` at a time and never popping up close by; one that gets it costs 2 points, a step
  of the combo and a moment's dizziness, and is used up. (Played without ever dodging, a
  game loses about 5 points to them; it used to be over 30.)
- 🪨 **Boulder Bash** (Power): boulders roll in at a fruit basket; bash them
  away. Big ones take two bashes until Power reaches `ONE_HIT_POWER`, and
  one that reaches the basket costs points. They come faster near the end.

Everything's a real 3D piece from `models/minigame.glb` (`tools/game_models.py`, rerun
with `make_models.py -- --only=minigame`; `PIECES`, `_piece`), and has a shadow and a ring on
the ground, or the water, right below it (`_mark`, `Tune.MINIGAMES.MARK`: white to catch, gold
worth more, pink to keep away from). Line the dino's own gold ring up with it and you're
there; that's what shows how near or far something is, so give anything new one too. Balloon
strings hang down and rain falls to the ground for the same reason. It all shines a
little, more at night (`LIT`).

Hold a finger (or point the mouse) where the dino should go, or steer with
WASD or the arrow keys (`_key_steer`). Hold Boost (Space, or the button, by
the left thumb on touch) to go faster while the stamina bar lasts, like in
races (`BOOST`, `_spend`; its length from Stamina against the game's stat);
emptied, the dino droops along tired until it's full. Its stat sets
how fast it moves. Grabbing things within `COMBO_S` of each other builds a
combo up to x4. The camera follows the dino (phones only see the middle of
the garden otherwise) and anything in front of it fades. At the end the
score turns into exp in the game's stat (a section per
`POINTS_PER_SECTION` points, at most `MOST_SECTIONS`), half as much
Stamina, and coins; each game keeps today's best and the best ever
(`Game.minigames`, saved), and beating today's best pays `BEST_BONUS`. A
game costs a little Rest and Fullness and gives Affection; a dino too
sleepy or hungry to play says so.
A dino called to play from on or in something (a treadmill, an igloo, the pond) hops clear during the
countdown (`_step_clear`): it can't walk through things in a game, so it used to be stuck there.

Test: `--game=star|fish|balloon|boulder` starts one with the first dino
(or `--focus=N`); `--auto` steers it toward the nearest thing.

## The plaza

`scripts/plaza.gd`'s square is ready-made by `tools/bake_plaza.gd` into
`models/plaza/square.scn` (rerun it after changing the script): Temple Terrace's
marble, blue and gold among cherry trees.

- The Stadium: an archway onto the track with a checkered band, a star in a laurel,
  pennants, and its round outer wall behind. The Colosseum: a temple porch with a golden
  burst in the gable, its two-story round wall behind, and the bouts' koi pond through the
  door. Between them the golden egg's fountain.
- The soft shade in corners, under ledges and beneath the trees is worked out while
  baking and painted into the pieces (`_mesh`, `_open`), so it costs nothing to draw.
  Marble is kept a shade darker than it should look: in full light, white loses its detail.
- Six pieces (`Set`, `Lawn`, `Back`, `Stadium`, `Colosseum`, `Egg`): the game puts the
  gates where the screen has room. Trees are `grove_cherry….glb` in batches
  (`Look.grove`, also round the koi pond); petals drift down
  by `shaders/petals.gdshader` (`Tune.PLAZA.PETALS`).
- About 390 drawing steps with six dinos in it (970 before). No ink lines: it's scenery.
- Drafts: `concepts/calm_arenas/`. Test: `--plaza=stadium|colosseum[,LEVEL_EVENT]`.

## 🏛️ The Colosseum

Bonking, mostly Power (`scripts/colosseum.gd`,
`Tune.COLOSSEUM`; the prototype's Bonk Ring rules and numbers). Open it
from 🏛️ Colosseum on the dino card. There are four tiers (Beginner, Novice,
Intermediate, Champion), each five bouts in a row against `LINEUP`
(Tadpole, Puddles, Moss, Juniper, then Bramble: a baby in Beginner, grown
after). Lose one bout and the run ends. Clearing a tier opens the next and,
the first time, wins its `PRIZES` (an egg goes to another garden if this
one's full).

A bout: both dinos wind up and clash. The harder bonk pushes the meeting
point toward the other's edge (Power, ±50% luck, now and then a 💥 big
bonk, more often for whoever's losing, and momentum for clash streaks).
A dino at the edge teeters, and it's out if it loses the next clash too.
After 18 clashes, whoever holds more of the ring wins. Each bonk uses
stamina. Out of it, a rival pushes on softly or naps, by habit. Your dino
pushes on until you tap 💤 Power nap (or Space): it curls up at the next
clash, and each tap or Space press then refills a little (at most
`MASH_PER_CLASH` per clash). It wakes once you stop mashing or it's full.
Stamina carries over between bouts, plus `BOUT_REFILL`. Each bout costs a
little Rest and Fullness and gives Power and Stamina exp and coins.
Progress is saved per dino in `cups` as `colosseum_<tier>` (best bouts in
a row, 5 = cleared).

The bonk (`Tune.BONK`, `racer.gd` `wind_up` / `bonk` / `knock`): both rear
their heads back, charge in and swing them down, freeze a blink as it lands
(💥), then the loser's head snaps back and it's knocked off its feet, >~<,
landing with a squash and dust (`colosseum._send_back`). An even clash bounces
both; out of the ring, it lands on the dock's lower ring (`LOW_Y`), never in
the water; a napping dino is just nudged.
They never overlap: `Racer.reach` measures how far each model (with what it's
wearing) sticks out in front in each pose, and they're placed by that. Only
the head moves: every dino's body and accessories have two shape keys,
`swing_a` / `swing_b`, that turn the head on the neck to any angle
(make_models.py `SWING` / `SWINGS`, same numbers as `Tune.HEAD_SWING` and
`Tune.SPECIES` "swing": keep them in step); eyes and horns follow
(`_with_head`). To watch it frame by frame, add
`--write-movie FOLDER/f.png --fixed-fps 30` before the `--`.

Where bouts are held: a round dock in a koi pond, with a lower ring all round it
to land on (the owner's idea), the crowd on grassy banks and big lily pads. All
of it is made ahead by `tools/bake_arena.gd` into `models/arena/pond.scn`, a few
painted pieces (the trees and bushes behind are `grove_….glb`, drawn in
batches). Rerun it after changing the dock. If `RING_R`, `MAT_Y` or `LOW_Y` change, change them there too.
The water (`shaders/pond_water.gdshader`) has the Orchard's blues but costs
little: how far the shore is comes ready-made. The koi (`Tune.COLOSSEUM.KOI`,
`shaders/koi.gdshader`) are one batch and swim round their ovals by themselves.

Test: `--colosseum=TIER[,BOUT]` (0 Beginner … 3 Champion; BOUT 0–4), with
`--go` to start, `--auto` to nap and mash for you, `--fast=3` and
`--stats=N`. It prints "bout over: …".

## Friends and breeding

Every pair of dinos has a friendship (`DinoData.friends`, -100 to 100;
levels in `Tune.FRIENDS.LEVELS`: Strangers, Pals, Friends, Good friends,
Best friends). It grows while they're near each other and when one goes
over to say hi (`say_hello`); a grumpy dino (hungry or very tired) may
squabble instead (💢), which sours it. Grown dinos have a hidden Mate
meter that fills over `Tune.BREED.MATE_FILL_MIN`; a heart fruit fills it
at once, and its best friend's too. Two grown dinos with full Mate who are
at least Friends and not family court (`court`) and lay an egg between them
(if the garden has room). The egg (`DinoData.breed_egg`) takes one parent's
color, the other's, or a mix (`COLOR_ODDS`), maybe a two-tone parent's
tummy, and each stat's grade from one parent or the other (now and then a
fresh roll, `GRADE_MUTATION`). The card's 🌱 About page shows parents,
babies and each friendship.


## Raceway island

Every race runs on one island (`scripts/raceway.gd`): a stadium in the middle,
where all races finish, and four areas clockwise round it. Each starts at an
arch, has its own stretch of track, and ends at a turntable that points home
to the stadium or on to the next area by one of two ways:

| Area | Skill | Home | On by |
| --- | --- | --- | --- |
| Log Meadow | Run | Home Straight | Climbing Wall (Power) or Crystal Cave (Run) |
| Boulder Quarry | Power | Goal Rush | Cloud Rings (Fly) or Rope Bridge (Run) |
| Windy Cliffs | Fly | Stadium Glide | Waterfall Slide (Swim) or Canyon Swoop (Fly) |
| Lily Lagoon | Swim | Stadium Canal | Open Sea (Swim) or Sandy Shore (Run) |

- That makes 60 courses. `Tune.RACEWAY.COURSES` picks one for each cup race
  (start area, then the way each turntable points), `NAMES` names them.
  Beginner: one area. Intermediate: two. Its Mixed cup and Expert: three.
  Grand Tour: all four. `pace` in `Tune.CUPS.LEVELS` sets how fast they run.
- Before a race you see the island from above with the course drawn on it.
  **Your own** (level "custom") lets you tap the turntables and starts there
  (`race._label_course`, `_new_course`); it's remembered in
  `Game.minigames.raceway`. Rivals match your dino (`OWN_RIVALS`) and it pays
  by its length (`OWN_COINS`). A race only tires your dino once it starts.
- **Race your own dinos** (event "family"): pick up to four others from any
  garden or Dino Storage (`Plaza._line_up`, `Cups.pals`). Speeds are squeezed
  together (`FAMILY_SQUEEZE`) so it stays a race; everybody trains a little
  and they become better friends. No records, as it depends who's running.
- Tracks are five lanes wide with five racers. ⬆ jumps logs, dashes through
  hoops, strokes on the beat, grabs holds on the wall, and puts oomph into
  the ball. Where there's Power each dino pushes a ball to a goal (`_shove`,
  `_goal`; `Raceway.shoves`, one stretch on into the next is one long push):
  through the quarry, down Goal Rush into the net at the finish, and to the
  foot of the climbing wall.
- Up the climbing wall (raceway.gd "Up the climbing wall"): `CLIMB_WAY` is the way
  a dino goes, measured from the wall's foot: curving up off the track, up the
  holds, over the lip and along its top, in one smooth line that joins the track's
  at both ends. The whole dino leans with it (`Raceway.climbing`, `race._place_all`),
  so special moves stay in front of the bricks. It only changes how a climb looks:
  how fast it goes is still `CLIMB_SPEED`. After changing the wall's size
  (`tools/bake_raceway.gd`), check `CLIMB_WAY` against it. Roly-Poly lifts a
  little while it's head down, so its head clears the ground everywhere.
- The props (cones, buoys, flags, arches, hoops, barriers) and the brushed
  strokes and curbs of the tracks are in the gardens' style: `scripts/race_shapes.gd`
  builds them with their bands and shade painted in, so each stays one cheap piece
  (`tools/bake_raceway.gd` saves the ones that always stand there: rerun it after
  changing them). Drafts: `concepts/race_props/`.
- Finding the way: only this race's route is dressed (`dress_route`): flags in
  each piece's color down both sides (on floats in the water, balloons where it
  flies; `FLAG_EVERY`), arrows running into each new piece and a sign with its
  name. On screen a "Next" sign (`HudParts.Next`) says what's coming and which
  way it turns, `NEXT_S` seconds ahead. Arches and signs fade as you go under
  them (`clear_overhead`).
- Nothing of one road stands in another's lanes, and dinos swim only where
  there's water: roads leave a turntable 60 degrees or more apart; the land
  under them is shaped all at once, with a short beach where swimmers come out;
  the cave's doors sit where they're clear of the roads beside it (`CAVE`, saved
  as "tunnel"); barriers, buoys, boulders and balloons keep out of other roads
  (`_barrier_at`, `clear_of`). The lagoon's turntable is a bigger float
  (`FLOAT`, in both make_raceway.py and raceway.gd). After changing a road,
  look at every way in and out of its turntables, outside lanes too.
- The roads are one shape (make_raceway.py "The roads"), not strips laid over each
  other: corners where roads meet are rounded off (`ROUND`), one kerb runs round
  the outside of it all (`raceway_kerb.gdshader`), colors melt from road to road
  and the lanes' dashes fade out where they meet (`raceway_track.gdshader`; the
  vertex colors say how much). Roads run in under the stadium's round floor, the
  bridge's first and last planks and the climbing wall, and wear out softly where
  they stop on open ground ("brush"). All measured from network.json's lines,
  which the dinos follow.
- The sea is Sunny Shores' water (`Tune.GARDENS.beach.water`, `Raceway.WATER`)
  in the gardens' style, made light enough for races: the gardens find their
  foam from the scene's depth, too slow for a whole sea on a phone, so here
  `shaders/raceway_sea.gdshader` reads how far the shore is and the ripples'
  shapes from two little pictures (`shore.png`, `ripples.png`, made by
  make_raceway.py). Foam round buoys, lily pads, flag floats, posts and
  swimmers is solid white discs with lapping edges (`_foam_round`,
  `swimmers`, `raceway_foam.gdshader`, `Tune.RACEWAY.FOAM`); what stands in
  the water for good is listed by bake_raceway.gd (sets.scn's "foam"). The
  Waterfall Slide is a garden waterfall you can swim down
  (`raceway_falls.gdshader`) with the gardens' spray at its foot
  (`Look.mist`, `Tune.RACEWAY.MIST`; thinner, as the camera goes through it).
  Performance comes first here: time any change to it against the old one.
- Off the top of the Waterfall Slide, a racer with any Fly at all takes wing and
  glides down to the water ("soar": `race._doing`, `Raceway.leap`,
  `Tune.RACEWAY.LEAP`); one with Fly 0 swims down the falls. The more Fly
  (`Raceway.leap_skill`, best at 1000), the higher it springs, the farther out it
  lands (2 to 14 m past the foot) and the faster it goes in the air (4 to 14%:
  about half a second in all). A stroke streak carries over the leap, and after
  landing there's a beat and a half to find the rhythm again. Under Fly 45 or so it flaps all the way instead of gliding. The camera
  swings out over the sea and is back behind the dino before it lands.
- Changing the island: `python godot/tools/make_raceway.py` (the track network
  at the top, the land and its paint), then
  `godot --headless --path godot --import` and
  `godot --headless --path godot --script res://tools/bake_raceway.gd -- --check`
  (stands, arches, cave, bridge, buoys… merged into a few pieces). Logs and
  hoops: `THINGS` in make_raceway.py.
- Test: `--race=LEVEL,EVENT,N [--go --auto --stats=300]`, e.g.
  `--race=grand,mixed,1`, `--race=custom,free,0`.

## Save files

Settings → Save: "Save to a file", "Load from a file", and the backups (the
newest few, plus one for each of the last days: `Tune.SAVE`). `Game.check_save`
looks a file over before it's offered (who's in it, coins, when), and
`Game.switch_to` keeps the game you had as a backup. On the web
`scripts/save_box.gd` asks with buttons of the page's own, because iPhones only
save, share and open files from those. In `--shot` test runs backups go to
`test_backups`.

## A dino's life

`scripts/life.gd`, numbers in `Tune.LIFE`. A dino year is 3 hours of play in
the garden it's in; dinos live 4 to 8 years, longer the stronger their hidden
Bond (`DinoData.add_bond`: care builds it, neglect wears it down).

- Birthdays: a cake with a candle a year, party hats and a tune; up to three
  Good friends come.
- The last fifth of its life it's slower and sleepier (the card says so).
- Then it curls up in a pink cocoon and leaves an egg (💗) that hatches as the
  same dino: a baby blob with its name, colors, friends, family, grades,
  medals, times and accessories, a tenth of its stats, and a new life number.
  It can evolve into something else this time, and draw a new tarot card.
- "Passing on" (Settings → Extras, off by default): when it's on, only dinos
  with a strong Bond and a Good friend come back; the others rest in a gray
  cocoon and a flower in their color grows there. Tap it to remember them.
- Test: `--birthday`, `--endlife[=pass]`, `--years=fast`.

## Racing friends' dinos (share codes)

No server and no accounts: a dino is sent as a link (`…#dino=CODE`) that opens
the game with a copy of it. Pasting works too, even a whole message with the
code somewhere inside.

- `scripts/dino_code.gd` writes and reads the codes: looks, skills,
  personality, name; nothing about the player or their garden. `FDW1-` + a
  checksum + the packed row + `z`, about 130 to 230 letters. **Codes come from
  strangers**, so nothing in one is trusted: unknown things are dropped, every
  number is kept in range, sizes are capped. The order of `STATS`, `TRAITS`,
  `PARTS` and the row must never change; a new layout gets a new mark (`FDW2-`).
- `scripts/visitors.gd` is the 💌 Friends' dinos sheet (from the plaza's Your
  own page, or by itself when a link brings one): add, look at, race, send
  back, remove. At most `Tune.VISITORS_MOST`. The same dino sent again
  replaces the older copy.
- Kept in `Game.visitors` (saved as codes). They're `DinoData.guest`: they
  race in "Race dinos you know" (`Cups.others`) but never live in a garden,
  train, or make friends, and racing them doesn't change them.
- Sending: the card's Home page, or the sheet. The web page's own box shares
  or copies (`SaveBox.send_code` / `ask_code`); on a computer without a
  browser it uses the clipboard. Links from the test server only work at home;
  the published game's work for anyone.
- Opening a link often means a second tab, and two tabs would save over each
  other: only the newest one plays and saves, the older one says so
  (`Game._claim`).

## Rivals at the Stadium

In the plaza's two rival levels, whoever you'd race stands out in front of the
gate with their name (`plaza._show_rival`): the one whose ticket the mouse is
over, else the picked one. Ones your dino can't race yet are only a shadow and a
"?". Riff keeps his shades on till he's fond of that dino, as in the races.

## Names and best times

- Tap a dino's name (or its pencil) on the card to rename it: Enter or a tap
  elsewhere keeps it, Esc doesn't. At most `DinoData.NAME_MAX` letters, only
  ones the game's fonts have (`clean_name`). `Game.rename_dino` also updates
  its children's family line, eggs and records. On phones the page asks with a
  text box of its own (`scripts/name_box.gd`), since iPhones and iPads won't
  open the keyboard for a box drawn by the game.
- Every race is timed from GO to the line. Each dino keeps its best time per
  race (`times`), and the save keeps the overall best of all your dinos and who
  ran it (`Game.records`). Each cup race has its own (its rivals set the pace);
  races of your own go by their course (`Cups.time_key`). The strip
  (`HudParts.Times`) shows in the plaza for the picked race and on the map.

### Feet on the ground

Whatever a racer does standing still (its winning, losing and ready poses, in races
and the Colosseum), its lowest foot stays on the ground: it finds the bottoms of its
own feet once, before the race shows (`Racer.find_feet`), and `_on_its_feet` puts it
at the right height, so new poses and new dinos need no numbers of their own. Rearing
up, its back feet stay flat and its tail lifts. To make a dino crouch, use a pose's
`"crouch"`, never a negative `"lift"` (that sank its feet). The stadium's floor and
the green in its middle are a little higher than the tracks (`Raceway.FLOOR`,
`GREEN`: keep them in step with `tools/bake_raceway.gd`), and racers stop
`race.PAST` over the line, where the longest tail stays clear of the podium.

## Races, cups and the egg shop

- 🏁 Races (on the dino card, or the tray): Beginner cups for Run, Swim, Fly
  and Power, five races each; race 1 is open and winning a race opens the
  next. Winning a cup's 5th race the first time gives its prize (`Tune.CUPS.PRIZES`:
  eggs, some two-tone, Pearl or Opal; heart fruit). Winning a Beginner cup
  opens that event's Intermediate cup; all four open the Mixed cup (run →
  swim → fly → climb a wall). Progress is per dino (`DinoData.cups`).
- Rules (`Tune.RACE`) follow the prototype: speed from the stat, hold Space or
  the 💨 button to boost, an empty bar leaves you winded. Power: nudge a ball
  down the pitch into the goal. Rivals per course in `Tune.CUPS.RIVALS`.
- Code: `scripts/race.gd` (runs it), `raceway.gd` (the island), `racer.gd` (the dino in a
  race), `cups.gd` (unlocks, rivals, prizes), `eggs.gd` (egg rolls and prices),
  `egg.gd` (an egg in the garden: tap to rock it).
- 🛒 The Shop is a screen of its own (`scripts/shop.gd`, `garden.open_shop`; the
  garden pauses outside). Tabs: Eggs (three, restocked every 5–6 min: rarer
  colors, rare mixes, two-tone, 🐚 Pearl and ✨ Opal finishes cost more,
  `Tune.EGGS`), Treats (heart fruit, dragonfruit, dye bundles), Accessories,
  Plants & toys (what dinos use, and the race tracks) and Decorations (this
  garden's own first). A list on one side, a card about the picked thing on
  the other (under it on phones); eggs and accessories turn on a little stand
  (`Shop.Stand`), accessories on your chosen dino. Everything for sale comes
  from `_stock(tab)`: add new things there. Decorations go into your things,
  with "Place it now" to put one down. Arrow keys, Enter (buy) and Esc work.
  Test: `--shop=eggs`.
- Pearl and Opal (`Tune.EGGS.FINISHES`, the end of `shaders/toon_dino.gdshader`; every kind that was drafted:
  `concepts/sheen/NOTES.md`). Pearl: the soft pink, peach, sky and lavender of the inside of a shell, drifting round
  the edges. Opal: pearl with glitter. Every fleck is a tiny mirror fixed to the skin and tilted its own way, so it
  only flashes when it throws the sun or a lantern into the camera, and stays quiet in the shade. At most one
  fleck in each little box of space, so the graphics chip looks only once per size (phones). Nearly white dinos are painted a
  touch deeper, or it wouldn't show; horns and nails stay plain. In saves, share codes, `Tune.CUPS.PRIZES` and
  the test flags they keep their first names, "shiny" and "jewel": don't rename those.
- Timing presses (`Tune.RACE_SKILL`; ⬆ = Up arrow, W, or the button bottom
  right): Run, jump each log (clear it mid-jump for a little burst; miss
  and you trip). Fly, every ring gives a speed burst, ⬆ as you pass
  through makes it a perfect ring (twice as long). Power, everyone runs up
  to their ball at the same pace and shoves it; Power sets how far each
  shove sends it, ⬆ just before reaching it adds oomph (a ⬆ shows over your
  ball then; too soon and that shove has none). Rivals time things right
  `RIVAL_PERFECT` of the time and trip `RIVAL_TRIP`. Swim, stroke on the
  beat: every boom of the race music's drum (two of its beats, `BEAT_S`), with
  a ring closing in on the button and round your dino (`race._show_beat`).
  Yours go by the music itself (`Music.steady`) for the whole swim. On the
  web `Music._heard` asks the browser where the track is: Godot counts from
  late there, by a different amount each time. Each stroke on it glides, strokes
  in a row build a streak that glides farther (`GLIDE`, `GLIDE_STEP`, up to
  `GLIDE_MAX_STREAK`); a missed or off beat starts it over. Rivals hit
  `RIVAL_BEAT` of their beats.
- A prize egg won while the dino's garden is full goes to the first other
  garden with room (`Game.add_egg_anywhere`, set down near its spawn); only
  if every garden is full does it become coins. Test: `--fullgarden` with a
  won 5th race.
- The 🏁 Races tray folds each level (Beginner, Rival, Intermediate) away;
  the one the dino is working on starts open (`_working_level`: Beginner
  for a new dino), and tapping a level's name opens or closes it.
  Test runs print "race over: … s" with where everyone ended.
- Test flags: `--race=beginner,run,0 --go --auto --fast=3 --stats=12
  --leave=SECONDS`, `--egg[=shiny|jewel] --hatch`, `--shop=eggs`,
  `--finishes`.


## Accessories

- Bandana, winter scarf (neck), party hat, earmuffs (head), aviator goggles (`pilot_goggles` in saves), swimming goggles,
  sunglasses, round glasses (face), sweater (body) and the outfits (see "Outfits"), in every dino color (`Tune.ACCESSORIES`,
  `Tune.GEAR`), plus 🌴 Neon Night ones: equalizer bandana (dark cloth,
  glowing bars in the item's color bouncing to the music: gear shader
  `pattern` 5, `base`, `trim` "self"), shutter shades and neon headphones
  (glowing cups). `glow_main` / `glow_trim` / `glow_part` make a part shine,
  pulsing on the beat (`fdw_beat`). The 🛒 Shop's 🧣 Accessories tab sells a
  rotating stock: `Tune.SHOP.GEAR_SLOTS` (6) different kinds, each in one
  color you don't own, picked again at every restock with the eggs
  (`Game.shop_gear`, `_roll_gear`; a garden's own kinds turn up
  `GEAR_HOME_WEIGHT` times as often there, and a kind you have none of
  `GEAR_NEW_WEIGHT` times as often). Owned items go in
  `Game.wardrobe`; worn from the dino card's 🧣 Wear page (one per slot,
  `DinoData.accessories`). Buying one never puts it on: the player does that
  from the card (the owner asked for this).
- The Wear page on the card has a tab per slot (and for dragon parts): tap to
  open that section, again to close it, any number at once (`card._wear_tabs`).
- Each accessory is listed once, in its default color (`"default"` in
  `Tune.ACCESSORIES`, `Gear.default_color`), on the Wear page and in the wardrobe;
  tapping it opens all its colors, yours first, the rest locked (`card._wear_kind`,
  `wardrobe.kind`). The owner asked for this: keep it for anything new to wear.
- The slick shades' gleam is a much lighter, less colorful version of the frames'
  own color (`"part_pale"`, `Tune.GEAR.PALE`, `Gear.part`); only the black pair
  keeps Riff's light purple.
- 🧣 The wardrobe (`scripts/wardrobe.gd`, `garden.open_wardrobe`): a screen of its
  own like the shop, opened from the Wear page. The dino turns on the shop's
  stand (drag it round); tabs per slot plus its dragon parts, a tap puts a
  thing on or takes it off, ❮ ❯ go to the next dino. `Gear.owned(slot)` is what's
  in it. Test: `--wardrobe=head --wear=party_hat:red`.
- Asleep, dinos wear a second version of their bandana or scarf (`models/naps/`,
  made by `tools/bake_naps.gd`), which takes over as they lie down (`Gear.nap`,
  `NAP_FROM`). It's cut out of the dino's own skin round the neck and lifted off it
  a little, so it folds wherever the skin folds and a cheek simply lies on top of
  it: nothing pokes through. Its stripes, knot and patterns are drawn by the shader
  on the cloth laid out flat as it lies asleep (`by_uv` in `toon_gear.gdshaderinc`).
  Rerun the tool after changing a dino's body or how it curls up (`Tune.CURL`).
  Bending the standing one under a cheek never worked: the chin melts into the
  neck, so it came out ragged. (Bramble's mend is only on the standing one.)
- Clothes asleep (make_models.py `PINNED`, `pin_clothes`): every point of the sweater,
  vest, jacket, raincoat, island shirt, overalls and cape is pinned to the spot of skin
  it sits on, and as far off that same spot once the dino has curled up, evened out a
  little; a cheek close by presses it flatter, and a collar settles lower at the throat,
  clear of the chin. Padded collars bend as a tube (`ROLLS`), the raincoat's hood keeps
  its shape (`WHOLE`), and what hangs off the body (the cape) swings along. It's the
  "curl" shape key (for a grown blob, "grown_curl" too), so the game does nothing new.
  The triceratops's are pinned to the body under its frill, the run dino's never to its
  spikes. Rebuild the dinos (`--only=blob`…) after changing it; the swim ring
  is moved as one piece (`WHOLE`), and only the swim dino's tutu needs pinning: the others'
  sits behind the bend. `rest_on_ground` then presses whatever of those two would go into
  the grass flat on it, standing and lying down (`REST_SINK` follows Tune.CURL's SINK).
  On four-legged dinos the tutu is worn round the waist, between the front and back legs
  (outfits.py `TUTU`), its frill shorter under the tummy and never lower than `CLEAR`.
- Ink lines on small things (`Tune.INK`, `outline.gdshader` `most` / `push_widths`): a
  line's thickness goes by the screen's height, so on phones held upright it's about
  twice as fat next to a dino. Horns, hats, glasses, outfits, dragon parts and rivals'
  painted bits therefore have a thickest line of their own (`Look.fine_line`, `Gear.material`),
  and every line on a dino sits further back the fatter it is, so no bits of it poke
  out through skin and hats. Horns' lines hardly sit back at all, so they touch the horn even
  seen from the front. Portraits keep their bold lines (`Look.bold_line`).
  A dino's bold line sits so far back (`BEHIND`) that no slivers show between its legs, so legs
  have a second, fine line (`LEG`) where they cross the body or each other. By the ground every
  part's line comes closer (`sole`), or it would end in a ragged fringe in the grass.
  The tutu ("frill" in `Tune.ACCESSORIES`) is a thin sheet with its own line
  (`outline_sheet.gdshader`): it spreads out from the middle and runs straight across the
  pleats, whose height is in the model's vertex alpha (`outfits.py`, `Gear._pleat`).
- The winter hat (`acc_winter_hat`, `WINTER_HAT`) is knitted like the sweater
  (`KNITS`: the same stitches, cream cuff and zigzag), so the two match in any
  color. Fin ears, spikes and crests poke out; the triceratops wears it on its frill.
- Eyewear is one piece across the front of the face, resting on the snout:
  `make_models.py` `acc_eyewear`, laid out on a curve in front of each head
  (`FaceCurve`, `EYEWEAR` per species, outlines `GOGGLES` / `AVIATOR` / `SHADES`). First
  drafts: `concepts/glasses/`. `Gear.renamed` keeps renamed items in old saves.
- Models: `make_models.py` builds them over each species' own body (rays cast
  onto it; `ACC` per species, `build_accessories`) and saves them inside the
  dino's glb as hidden parts `Acc_<kind>` with the body's shape keys copied on
  (`follow_body_keys`), so they curl up and lean with it. Colors come from
  `shaders/toon_gear.gdshader` (vertex mask: black = color, red = trim, blue =
  lenses/pompom, green = knit lines); the sweater uses the two-sided version.
  `scripts/gear.gd` shows and colors them (dinos and racers).
- Bandanas are plain (solid, like Bramble's). Patterned ones (polka dots,
  stripes, gingham: `bandana_dots`, `bandana_stripes`, `bandana_checks`)
  share the plain one's model (`"mesh": "bandana"`) and draw their pattern in
  the shader (`pattern`, `pattern_size` in `toon_gear.gdshaderinc`). They're
  🔒 in the shop until you beat Bramble in his rival races
  (`Tune.CUPS.CAST` "opens": race 1, 3, 5), kept in `Game.unlocks` (saved).
  `--unlock` opens them all for a test.
- Test flags: `--wear=kind:color,...` (dino 0), `--wear2=` (dino 1),
  `--about --page=wear`, `--shop=wear`, `--hidebody`.
- Garden shadows: a soft round shadow under every dino, plant, decor piece and
  egg (`Look.contact_shadow`, `Tune.SHADOW`); the sun shines from the front so
  its own shadows fall behind things (they looked like they floated before).
- The snail shell (`acc_shell`, `SHELL`) is from the owner's sketchover
  (`concepts/swim_dino/6_your_shell.png`): it winds up over the top and down
  the front, snug against the neck. It has its own slot, "back", stays in one
  piece while the dino curls up or bonks (`rigid`), and dragon spines tuck away
  under it. An accessory can have colors of its own besides the usual ones
  (`looks`: brown with a reddish-brown band, cream and coral; `Gear.colors`,
  `color_of`, `color_label`), and `first` is what the shop sells until you own it.

## Sheepy girl, the playable demo

Settings → Extras → "Play as sheepy girl" puts the player character in the garden (`player/girl.gd`, `player/girl.glb`, which is a copy of
`concepts/sheepy_girl/models/girl_console.glb`: build it with `make_dream.py -- --console` and copy it over again after changing her). She's
optional, in the published game too: off in a new game and after every reload, until you switch her on. She's loaded only then.

- **You steer her**: WASD / arrows, a stick under the left thumb on touch, or a tap on the grass. Dragging looks round her, zooming works as usual.
- **Sprint and jump**: Shift or the stick pushed right to its edge (it turns yellow) to run; Space or Jump to jump, also on the run and with a baby in her
  arms, unless it's asleep. She runs by herself to anywhere far off.
- **Her happy face**: eyes shut and a small smile while she pets, hugs and cuddles (`POSES` "shut"). She picks a side of the dino where you can see it (`_hidden`).
- **Up to four buttons** (X, C, V, B, plus Jump on Space; `_choices`) change with what's near. A dino: Pet, Pick up, Feed, Hug (grown ones). In her arms:
  Rock, Put down, Twirl, Feed. A tree or bush: Shake, Pick fruit; still growing: Water (needs the watering can). Fruit on the grass: Gather. The signpost:
  Gardens, Shop, Races. Nobody near: "Come here!", Ball. On upright phones they stand in pairs beside the stick, so they never cover who she's with.
- **Tapping** a dino, tree, bush, fallen fruit or the signpost sends her over (while she's out, a tapped tree sends her and not your dino). A tapped signpost
  keeps its buttons even with a dino beside her (`tapped_post`).
- **Any dino can be picked up**, grown ones and second evolutions too.
- **Trees and fruit**: `_shake` drops three ripe fruits at her feet; `_pick_fruit` puts one in her hands, and it counts in the basket straight away. She stands
  beside the trunk, a bit in front, and the view rises for the crown (`view_up`); what she's busy with doesn't fade (`busy_with`).
- **No dinos inside her**: each kind has its own distance from her while held, rocked and asleep (`FIT`, `_fit`), and swings out a little while she changes
  from one to the other (`_in_arms`). `tools/girl_clip.gd` measures how deep each kind goes into her head, hair, body and arms, in cm, and can look for
  better distances (`--fit`, `--search`, `--where`). Run it after changing a dino's body or her arms:
  `godot --path godot --fixed-fps 30 -- --shot=x.png --wait=9999 --girl=clip [--kinds=baby,flyno/fly]`. About 10 cm of "arms" is her sleeves holding on.
- **Feeding** (`_feed`, `_feed_held`): the dino eats from her hands or in her arms (`Dino.feed(id, by_hand, from)`). It leans in, bites, lifts its head and
  chews (`Tune.EATING.HAND`; `Dino.offered` is where its mouth wants the fruit). If she walks off, it finishes the fruit off the grass (`onto_grass`). She gives what she's holding, else its favorite,
  else whatever there's most of (`_food`); never special fruit by herself.
- **Joining in** (`girl_play.gd`, `fun`; one more button when there's something to join): she runs on the treadmill (Faster!) with a dino on the next one,
  bounces on the trampoline (Flip!), dances by the boombox (Spin), helps with sandcastles and snowmen, poses by the broken pillar, sits with a napping dino,
  joins a huddle, and cheers for a dino on a toy. `TOYS` and `WITH` say what goes with what: add new activities there. Tapping a treadmill, trampoline or boombox
  sends her while she's out, not your dino. Walking, tapping elsewhere or Stop ends it, and a dino may take its turn after.
- **Birthdays**: she comes along (`Life.birthday` → `fun.invited`, `celebrate`) in a striped party hat and toots a party horn (Toot!).
- **Her signpost** (`signpost.gd`, `SPOTS` per garden, else the nearest free spot) opens the Gardens wheel, the Shop and the races. Those, and bouts, keep the
  view they always had: she doesn't walk round in there (the owner's wish). A dino in her arms comes along to another garden if there's room (`travel`) and
  is the one picked for the races.
- **To the dinos she's "you"**: `garden.camera_position()` and `near_you()` answer with her while she's out, so they look at her and bring the ball to her.
- A baby in her arms has the action "carried" (so everything that leaves a carried dino alone leaves this one alone); `Dino.lulled` is asleep in her arms. It
  eases to a size that suits her arms (`_arm_scale`), and its ink line comes closer (`LINE_CLOSE`) or it would be lost inside her.
- Her own ball is never saved and can't be picked, moved or put away with the garden's things (meta "hers").
- She isn't saved either: she comes along to the next garden, and is gone after a reload.

Test: `--girl[=pet|hug|hold|rock|nap|up|down|ball|throw|call|walk|run|jump|runjump|holdjump|off|card|feed|trip|
give|feedheld|shake|pick|gather|water|post|travel|races|clip|swap|on|join|none]` with `--shot`, `--who=N` (-1: the newest dino, with `--baby=none`), `--near=6` (camera distance),
`--plant=N` (which tree; -1 the newest: `--tools --decor=apple_tree:sapling,0,1 --girl=water --plant=-1`), `--freeze=S` (stop S seconds in), `--fruit=ID`, `--to=GARDEN`, `--full` (no room there).
Joining in: `--girl=on --on=trampoline --decor=trampoline,0,3 [--press=1]`, `--girl=join --who=0 --huddle=4 --after=6`, `--birthday --girl=none` (she's just
there), `--awkward=away|gone|walk|tap|dino|trip|off` (things that interrupt her), `--girl=give --kind=blob --leave` (walks off halfway through feeding).

## How big dinos are

`Tune.DINO_SIZE` (0.5) is how big every dino is beside the world; it was 1 until sheepy girl came along. It goes into `DinoData.size()`, which the garden, races,
crowd, portraits, shop and wardrobe all measure with (`grown_by()` is the same without it: how grown a dino is). Besides that:

- `Tune.LITTLE`: quicker steps, a slightly slower walk and lower hops. `Dino.hop(v, true)` is exact, for reaching something (the bell, the trampoline's mat).
- `Tune.FITS`: nests, eggs, balls, trampolines, the treadmill, igloo, sled and chairs are smaller to match (`Decor.fit()`, which `radius()` includes). Trees,
  fruit, the sandcastle, the snowman, race tracks and other scenery kept their size.
- Cameras: `CAMERA.FOCUS_VIEW`, `DISTANCE`, `RACEWAY.CAMERA` and `MINIGAMES.CAMERA` are closer. What you tap a dino by stayed larger than it is, for phones.
