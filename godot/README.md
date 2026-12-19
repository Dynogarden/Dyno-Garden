# Funky Dino World 3D (Godot)

The first 3D build of Funky Dino World, following the design doc's build
order: one garden with dinos you can pet, carry, feed and train, their needs
and stats, the stat card, fruit trees, the pond, and saving.

## Open it

Open Godot 4.8 (`~/Downloads/Godot.app`), choose **Import**, pick this
folder's `project.godot`, then press ▶ (or F5).

## Play

- Tap a dino: pet it (its tail ball turns into a heart). Hold: a long pet.
- Double-tap a dino: zoom in with its card (Play, Paddle, Fly at the bottom).
  ← / → pick the previous / next dino, Escape or a tap on the grass zooms out.
- Drag a dino to carry it; drop it in the pond and it paddles.
- Tap a tree or bush: the chosen dino bashes it and fruit falls on the grass.
  Tap fallen fruit to put it in the basket.
- 🍎 Food: tap a fruit to feed the chosen dino, or drag it onto any dino.
- Drag the grass (or rest the mouse at a side) to look around.

## Files

- `scripts/tune.gd`: every tuning number, with notes (same values as the prototype).
- `scripts/dino.gd`: a dino's model, colors, animations and behaviour.
- `scripts/dino_data.gd`: what's saved per dino (needs, stats, grades, exp).
- `scripts/garden.gd`: the 3D world, camera and touch.
- `scripts/hud.gd`, `scripts/card.gd`: menus, trays and the dino card.
- `scripts/game.gd`: coins, basket, saving (JSON in Godot's user folder, with backups).
- `shaders/`: the cartoon look (toon shading, ink outline, dino recoloring, water).
- `models/`: made by `tools/make_models.py` in Blender. Rebuild with
  `/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python godot/tools/make_models.py`
  (add `-- --dinos-only` to rebuild just the dinos), then
  `Godot --headless --path godot --import`.
  - Every dino is built on the baby, from the owner's baby paintover and 3D
    mock-up (`paintover_refs/Baby_paintover.png`; the
    shape is `BABY` in the script): big round head, thick short neck, a
    short body on fat stubby legs, a cream shield down the chest, a short
    upturned tail with a ball, plump petal wings, a rosy cheek and hip
    speckles. `blob.glb` is that model: babies and grown blobs both wear
    it (a grown blob is just bigger). `triceratops.glb` is the baby with
    the power hint built in plus a bumpy frill and three cream horns
    (`TRIKE`).
  - Wings: four shapes per side (`WingL_nub/_small/_medium/_big`,
    `BABY_WINGS` in the script): two plump petals, then bigger, then three,
    then a fan of five. The game shows the one for the dino's Fly stage.
  - The blob's Body has four shape keys, `power` / `run` / `swim` / `fly`:
    hints of what it evolves into (`body_elements(..., hint)`), smoothed so
    no specks show.
  - Asleep, the head and neck tip down to the side as one piece, chin on the
    ground (the `curl` shape key; `CURL` in the script and `Tune.CURL`, kept
    in step).

## Growing up and evolving

`Tune.EVOLVE`. Babies (from ⚙️ Settings → "🥚 Hatch a baby blob" for now)
start at 60% size and grow up over an hour of play (⚙️ "Fast growing": 3 min);
eating speeds it up. While growing, their body leans toward the stat they're
trained in most (Power, Run, Swim, Fly) by mixing the shape keys, plus longer
or stubbier legs, a paddle tail, bigger wings. At grown-up the most-trained
stat's grade goes up a step, and if one of those four stood out the baby
spends 15 s in a blue cocoon and comes out evolved, with that shape in full:
triceratops (its own model, built on the baby), or the flyno / run dino /
swim dino stand-ins (the blob model at full hint, `Tune.SPECIES`).

Test flags: `--baby=power|run|swim|fly|none` (adds a leaning baby; `none`:
no lean), `--grow=0.9`,
`--evolve`, `--cocoon=SECONDS`, `--fly=N` (sets every dino's Fly). Test runs
use their own save (`test_save.json`), never your real one.
- `art/`: the owner's 2D drawings the 3D game uses (card pieces, buttons,
  hand, clouds, fruit icons), copied by `python3 godot/tools/sync_art.py`.

## Testing from the command line

`Godot --path godot -- --shot=/tmp/a.png --wait=3` saves a screenshot and
quits. Extras: `--focus=0` (zoom in on a dino), `--about`, `--tray=food`,
`--feed`, `--paddle`, `--bash`, `--carry`, `--dbl`, `--turn=90`.

## The garden (land, water, decor)

- `tools/make_models.py` also builds `terrain.glb` (lawn, layered cliffs, two
  waterfalls, the river round the island, the creek, the plunge pool, the cave)
  and `garden_layout.json` (the same shapes for the game: `LAYOUT` in the
  script, read by `scripts/garden_map.gd`). Build only the land and decor with
  `-- --land-only`.
- `tools/import_models.py` turns the owner's own Blender models in
  `blender_src/` (bridge, pines, apple, peach) into game models, baking their
  colors into vertex colors (the bridge's wood grain into `bridge_wood.png`).
- Decor (`Tune.DECOR`, `scripts/decor.gd`; fruit plants are `Plant`s): bought
  in the 🛒 Shop by the coins, placed by tapping, moved by holding, put away by
  dropping on 📦. Saved as `decor` (placed) and `storage` (kept).
- Camera: drag the grass to slide; right-drag or Q/E (turn) R/F (tilt); wheel
  or +/- (zoom); W A S D (move); H (whole garden). Buttons at the top right.
- Dino style follows the owner's baby paintover and 3D mock-up (cream chest
  shield, pale petal wings and tail ball, short upturned tail). The tail ball pops into a pink
  heart when petted or very happy (`Tune.TAIL`). Backups of earlier dino
  models: `backups/` (with the script that made each).

More test flags: `--yaw= --pitch= --dist= --at=x,z` (camera), `--place=id`,
`--hold` / `--hold=drop` (move the apple tree), `--island` (walk dino 0 over
the bridge), `--pet`, `--debug` (prints dino 0's state).


## Races, cups and the egg shop

- 🏁 Races (on the dino card, or the tray): Beginner cups for Run, Swim, Fly
  and Power, five races each; race 1 is open and winning a race opens the
  next. Winning a cup's 5th race the first time gives its prize (`Tune.CUPS.PRIZES`:
  eggs, some two-tone, shiny or jewel; heart fruit). Winning a Beginner cup
  opens that event's Intermediate cup; all four open the Mixed cup (run →
  swim → fly → climb a wall). Progress is per dino (`DinoData.cups`).
- Rules (`Tune.RACE`) follow the prototype: speed from the stat, hold Space or
  the 💨 button to boost, an empty bar leaves you winded. Power: nudge a ball
  down the pitch into the goal. Rivals per course in `Tune.CUPS.RIVALS`.
- Code: `scripts/race.gd` (courses, made in code), `racer.gd` (the dino in a
  race), `cups.gd` (unlocks, rivals, prizes), `eggs.gd` (egg rolls and prices),
  `egg.gd` (an egg in the garden: tap to rock it).
- 🛒 Shop has two tabs: 🌳 Garden (decor) and 🥚 Eggs & treats (heart fruit and
  three eggs that restock every 5–6 min: rarer colors, rare mixes, two-tone,
  ✨ shiny and 💎 jewel finishes cost more, `Tune.EGGS`). Heart fruit is a
  big Affection treat until breeding comes to 3D.
- Test flags: `--race=beginner,run,0 --go --auto --fast=3 --stats=12
  --leave=SECONDS`, `--egg[=shiny|jewel] --hatch`, `--tray=shop --shoptab=eggs`,
  `--finishes`.


## Accessories

- Bandana, winter scarf (neck), party hat, earmuffs (head), aviator goggles,
  sunglasses (face) and sweater (body), in every dino color (`Tune.ACCESSORIES`,
  `Tune.GEAR`). Bought in the 🛒 Shop's 🧣 Accessories tab (owned items go in
  `Game.wardrobe`); worn from the dino card's 🧣 Wear page (one per slot,
  `DinoData.accessories`). The chosen dino tries a new one on if that slot is free.
- Models: `make_models.py` builds them over each species' own body (rays cast
  onto it; `ACC` per species, `build_accessories`) and saves them inside the
  dino's glb as hidden parts `Acc_<kind>` with the body's shape keys copied on
  (`follow_body_keys`), so they curl up and lean with it. Colors come from
  `shaders/toon_gear.gdshader` (vertex mask: black = color, red = trim, blue =
  lenses/pompom, green = knit lines); the sweater uses the two-sided version.
  `scripts/gear.gd` shows and colors them (dinos and racers).
- Test flags: `--wear=kind:color,...` (dino 0), `--wear2=` (dino 1),
  `--about --page=wear`, `--tray=shop --shoptab=wear`, `--hidebody`.
- Garden shadows: a soft round shadow under every dino, plant, decor piece and
  egg (`Look.contact_shadow`, `Tune.SHADOW`); the sun shines from the front so
  its own shadows fall behind things (they looked like they floated before).
