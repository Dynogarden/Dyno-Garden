# Funky Dino World

A web pet sim: hatch, raise, and race dinos whose personalities grow from how
they're raised. The owner is an artist building it incrementally; they draw all
the art in Procreate and send it as layered PSDs.

## Files

- `Funky_Dino_World_Prototype.html`: the whole game (HTML, CSS, and one script).
  Sections in the script are marked with `// ---- Name ----` banners.
- `assets/<species>/<pose>/<wing size>/{back_wing,body,front_wing}.png`: all dino art.
  Species: `blob`, `triceratops`, `flyno`, `bramble` (rival). Wing sizes: nub, small, medium, big
  (Flyno and Bramble only have nub: Flyno's wings are drawn full size, `fixedWings`,
  and grow gently with Fly instead, 85% → 100% by Fly 300: `wingGrowth`).
  A species can be shown bigger or smaller in the garden with `displayScale`
  (Flyno: 1.16, since its art is imported ~7% smaller), and can wear softer or
  lighter versions of the dino colors with `colorShift` (Flyno: a bit lighter;
  `speciesColor`). In import_art.py, a species' art can be nudged before
  trimming (`SHIFT`) or, if too wide, given its own wider window (`CROPS`;
  Flyno, whose poses span the bonk mark to the tail).
- `assets/garden/`: the owner's garden drawing, cut into pieces by
  `import_garden.py` from `psd_inbox/Garden*.psd` (sky, hill with horizon
  line, pond, stepping stones, grass tuft, a bare tree + each fruit, each bush
  + each berry cluster) plus `garden.js` (`window.GARDEN_ART`: sizes and fruit
  positions). Which layers make which piece is listed at the top of the
  script (some trees/fruit come from hidden layers). The game draws items
  from it (`itemArt`, `drawItem`, `fruitLayout`, `paintFruit`) and falls back
  to the old SVG drawings without it. The `garden` list follows the drawing's
  layout; trees and bushes hold 3 fruit (what's drawn). Scenery sorts by depth
  with the dinos (`.garden` has no z-index; items get the dino z formula,
  `flat` ones stay under). `.garden` vars `--ground-h` / `--hill-h` set the
  grass depth and the hill curve. The importer thins the horizon line
  (`HORIZON_THIN`, px per side). import_art.py skips Garden PSDs.
- `assets/accessories/<accessory>/<species>.png`: things dinos can wear,
  imported by import_art.py from `<species>_<accessory>.psd` (e.g.
  `trike_bandana.psd`; "trike" = triceratops). The owner draws the accessory
  on the standing pose next to a reference dino; the importer first lines
  the reference up with the game's standing sprite and moves the accessory
  with it (`line_up`, `REFERENCE_MIN_MATCH`; the trike reference sits 60 px
  off), then fits it to every
  other pose by matching the dino's shape around it (`fit_accessory`,
  `ACCESSORY_MIN_MATCH`; curled-up sleep poses don't wear it) and writes
  `window.ACCESSORY_ART` into manifest.js. bronto.png waits for the bronto.
- `assets/manifest.js`: lists every pose and wing size present. The game reads
  poses from here, so new art needs no code change.
- `assets/offline_art.js`: all PNGs packed as data URIs. Loaded only when the game
  is opened from disk (`file://`), because browsers won't let canvas read pixels
  from disk images, and recoloring needs that.
- `import_art.py`: PSDs dropped in `psd_inbox/` become asset PNGs, and it
  rewrites `manifest.js` and `offline_art.js`. Clipping masks are applied
  (a clipped layer only shows over the layer below it), and paint under ~3%
  opacity is dropped (`MIN_ALPHA`; soft-eraser leftovers showed up as ghosts). Groups named "Back Wing" and
  "Front Wing" are used as the wings when present (everything else is body);
  otherwise the body is the largest visible layer, layers below are the back
  wing and layers above the front wing. Files are named
  `<species>_teal_<pose>_<size>_wings.psd` (e.g. `flyno_teal_happy.psd`). It crops
  the 1808x1558 canvas to (183, 26, 1737, 1554) and halves it to 777x764 so every
  layer lines up. After changing art, always run it.

## Running

Serve the folder (`python3 -m http.server`) and open the HTML; double-clicking
it also works thanks to `offline_art.js`. Saves go to localStorage key
`funkyDinoWorld.save.v1`. Add `?colors=blue,pink` to start a fresh pair in
those colors without loading the save.

## How the game fits together

- **Art:** each pose is composed on a canvas from its three layers, recolored per
  dino color from the species' teal (or brown) base (`recolorPixels`, `TINT`;
  species can override with `SPECIES.<id>.tint`). Wings pivot where they overlap
  the body (`wingAnchor`, found automatically). Poses not drawn yet borrow
  another (`spritesFromPoses`).
- **Wings grow with Fly:** `WING_STAGES` (nub 0, small 25, medium 45, big 70),
  scaled 80% to 100% within each stage, full at `WINGS.FULL_AT` (150).
- **Needs** (affection, rest, fullness, 0 to 100) and **stats** (swim, fly, run,
  power, stamina, 0 to 4000). No Energy stat: it was removed on purpose.
  Needs drain over time (`DRAIN`), with gentler catch-up while away.
- **Stat levels:** training never adds points directly. It fills exp sections
  (`trainStat`), and 8 sections level the stat up by a random amount set by
  that stat's grade, E to S (`LEVELING`: 7 to 20 points). Levels cap at
  `LEVELING.MAX_LEVEL` (99), where the meter turns gold. Grades are rolled at
  hatch and saved along with exp and levels. Wings therefore grow in level-up jumps.
- **Favorite fruit:** each dino hatches with one (`d.favorite`). Eating it gives
  `FAVORITE_FRUIT.STAMINA` extra Stamina sections, and the basket marks it with 💖.
- **Home screen layout:** fits the window with no scrolling on desktop; the
  garden (`.home-main > .dino-stage`) fills it, full width. Everything about
  the dinos lives inside the game: at the top (`.stage-hud`) the name tabs
  (`#petTabs`; tapping a tab selects it, tapping the selected one opens its
  card), then the selected dino's needs at a glance (`#miniNeeds`,
  `renderMiniNeeds`, red below `MINI_LOW`) and Play / Paddle / Fly. The dino
  card (`#dinoCard`, `toggleCard`; ✕ or Escape closes) holds needs, a
  "📊 Show stats" button, personality, a fold-out Friends & family (bonds + family line) and the
  rename / move / let go tools; it stops above the menu buttons (`--menu-h`,
  set by `updateFloor`), and is a bottom sheet on phones.
  Stats have their own card (`#statsCard`), bottom left above the menu
  buttons: `trainStat` pops it up for whichever dino trained, with that stat
  lit up, for `STATS_CARD.SHOW_FOR` (6 s); "📊 Show stats" pins it open for the
  selected dino until ✕ (`showStatsCard`, `hideStatsCard`, `renderStats`).
  The grass grows with the garden's
  height (`.garden-ground`), and `DEPTH.LIFT` (.3) lets dinos roam deep into it.
  Four menu buttons sit along the bottom of the garden (`.stage-menu`,
  `.art-btn`), drawn by the owner in `UI Draft.psd` and cut out by hand into
  `assets/ui/btn_{settings,food,race,ring}.png` plus `btn_open.png` (the white
  outline shown around the open one; all five share one 300 x 192 canvas so
  it lines up). Everything on the ground (dinos, eggs, trees, bushes, the
  pond, fallen fruit) stands on a raised floor so the buttons don't cover it:
  `updateFloor` sets `--floor` / `floorLift` (garden px) from the buttons'
  size and `DEPTH.MENU_COVERS`; bottom-based positions add `var(--floor)`.
  Scenery items stand on the dinos' rows too: `depth` (0 front – 1 back) in
  `garden`, so trees and bushes sit near the horizon and shrink with distance. Each opens a short tray across the garden just above the
  buttons (`togglePop`, `positionPop`, `closePops`, `renderSideMenus`; on
  phones, along the bottom of the screen), and the garden slides up while it's
  open so the dinos stand above it (`setPopLift`, `camera.lift`,
  `CAMERA.POP_GAP` / `MAX_POP_LIFT`; the grass continues below the garden for
  this):
  ⚙️ Settings (volume, how-to-play hint, start over), 🍎 Food (fruit basket
  + Quick feed), 🏁 Race (the four races + difficulty; picking one opens the
  race screen), 🤼 Ring (opponents + difficulty). Coins and Shop sit top right.
- The personality panel has a Show/Hide toggle, remembered in localStorage.
- **Napping is automatic** at Rest <= `SLEEPY_AT` (20). There is no Sleep button;
  waking a dino early costs Affection.
- **Care actions:** tap a dino to pet it (`petDino`; there's no Pet button),
  Feed (from the fruit basket: the dino eats it in 4 bites, `eatSlowly`/`EATING`,
  with each fruit's `stamina` exp handed out along the way), Play, Fly
  (practice), Race, Ring. Tapping a tree sends the selected dino to bash it
  (Power); bushes are foraged. Hungry dinos raid on their own: bash a tree
  (`startBash`, hungry) or, about 40% of the time (playful dinos more),
  ransack a berry bush (`startRansack`, `FORAGE.RANSACK_*`), eating berries
  until Fullness 50 and sending the rest to the basket.
- **Depth** (`DEPTH`): dinos have `d.x` (px from the middle) and `d.y` (0 front –
  1 back); `placeAt(d, x, ms, y)` and `walkTo(d, x, { y })` move in both. Farther
  dinos sit higher, shrink a little and draw behind. Anything where dinos meet
  walks them to the same row. Bonks only happen within `DEPTH.ROW`.
- **Camera** (`CAMERA`, `camera`): everything in the garden lives in
  `#world` (`stageEl`) inside the bordered `#stage` (`stageFrameEl`). The
  world is 1 / `ZOOM_OUT` bigger than the stage and drawn at `ZOOM_OUT`, so
  the garden looks roomier. Tapping a dino (`petDino`) zooms in to `ZOOM_IN`
  and follows it (`zoomInOn`); the 🔍 button or tapping empty grass zooms
  back out (`zoomOut`), and switching gardens resets it. While zoomed in, other
  dinos and eggs fade the nearer they are to the middle of the view
  (`fadeAroundFocus`, `CAMERA.FADE_MIN` / `FADE_REACH`). The selected dino is always drawn
  on top of the others (`setDepthOrder`, `DEPTH.SELECTED_ON_TOP`). Garden positions are
  all in world px; anything measured with getBoundingClientRect must be
  divided by `camera.zoom` (see `fruitSpotOnStage`).
- **Pond** (`POND`): in the middle toward the back of each garden. 🌊 Paddle
  (`paddle`) builds Swim + Stamina; dinos also take dips on their own (a little
  Swim). Wandering avoids it (`inPond`). The swim race is a third race event
  (`SWIM_RIVALS`: Marina, Puddles, Tadpole).
- **Sounds** (`SFX`, `sfx(name)`): made with Web Audio, no files. Muted from
  ⚙️ Settings (localStorage).
- **Idle life and scenarios:** `IDLE`, `SCENARIOS` (follow, chase, hopWatch, bump,
  race). Scenarios are async scripts using `ctx.walk` / `ctx.wait` / `ctx.say`
  so they can be cancelled cleanly. `startTrip` is an affinity-driven event.
- **Affinity** between the two dinos (`AFFINITY`, −100 to 100) unlocks help-when-fallen and
  fruit sharing (`SHARING`): after a tree bash, a dino may carry a fruit to a
  hungry Good friend (shy dinos: Best friends only), with extra affinity if it's
  the friend's favorite. Scripts can pull a dino in partway with `joinScript`.
  Best friends curl up to nap together (`SNUGGLE`, `d.snuggleWith`): faster
  Rest and a little affinity, but waking one early wakes both.
  Sour moments (`sour()`, `AFFINITY.SOUR`) push it below zero: annoying bonks,
  giggling at a fall, sulking after a backyard race, being left out at snack
  time. Sour pairs get a `squabble` scenario (huff, or make up). Crossing back
  above zero is a special "made up" moment in `bond()`.
- **Personality:** `TRAITS` social, curious, playful, shy, brave. Dinos hatch with
  a small lean; experiences nudge traits (`PERSONALITY.NUDGES`, `experience()`);
  traits drive idle actions (`TRAIT_ACTIONS`), scenario choice and roles, and
  shy hesitation.
- **Races:** `RACE` (sprint uses Run, sky race Fly, swim race Swim), rivals in
  `RIVALS` / `SKY_RIVALS` / `SWIM_RIVALS`, per-race form tilted by care. The
  🏅 triathlon (`RACE_EVENTS.tri`, `mixed`) has four equal legs: run, swim,
  fly, run (`TRIATHLON.COURSE`, `triCourse`, `LEGS`, `legAt`); its length grows
  with difficulty (`TRIATHLON.LENGTH`: 1,000–2,500 m; `raceLength`).
  Each racer switches speed, look and stride per leg (`enterLeg`). Rivals
  `TRI_RIVALS`. It gives Run, Swim and Fly exp. The race loop never steps
  backward in time and ends the race (re-enabling Back) if anything throws.
  Boosting is hold-to-boost: hold Space or the 💨 button; the
  stamina bar (seconds of boost, from Stamina vs Run: `HOLD_SECONDS`) drains
  while held (`DRAIN_SPEED`, 5% slower than real time) and refills otherwise
  (`REFILL_SECONDS`, ~9.9 s); emptying it leaves the
  dino winded (`WINDED_SPEED`) until it's full again. No passive tiredness.
  Rivals boost by style (`RACE.AI`, `rivalWantsBoost`). Races give exp in
  their stat plus Stamina; Play and Fly practice give Stamina exp too, so it
  keeps up with Run. `RACE_DIFFICULTY` (Easy ~15, Normal ~60, Hard ~250,
  Champion ~1,000) moves rivals to each level while keeping their styles
  (`rivalRaceStats`, `rivalRingStat`); picked from the "🙂 Normal ▾" chip in
  the race and ring menus, saved.
  Balance changes were checked with quick simulations of win rates (rivals
  about a third each against each other; equal stats boosting sensibly ~25%;
  holding the button the whole race or never boosting loses).
- **Bonk Ring** (🤼 Ring button, `RING`): a one-on-one pushing match against
  a sprint rival (their `power`, `whenTired`, `ringStyle` in `RIVALS`). Clashes
  push the meeting point toward an edge (capped per clash, with momentum for
  clash streaks); a dino at the edge teeters and is out only if pushed again.
  Out of stamina your dino pushes on softly; the 💤 Power nap button (shown
  during bouts) naps it one clash per tap, refilling `NAP_REFILL` each clash.
  Rivals nap or push on by habit (`whenTired`). Earns Power and
  Stamina exp. Tuned with bout simulations (napping and pushing on come out
  about even; close bouts last ~10 clashes). Home
  life pauses whenever `homeView` is hidden (race or ring).
- **Breeding** (`BREED`): grown dinos have an invisible `mate` (0–100) that
  fills over ~2 h; a heart fruit (`FRUITS.heart`, special: the Feed button
  skips it; you start with 1) fills it and is shared with the nearest
  compatible partner. Two grown, non-family dinos who are at least Friends
  with full Mate court and lay an egg (`eggs`), which hatches after 2 min
  into a baby blob (`d.baby`, `d.size` 0.6 → 1 over 60 min) in a color mixed
  from both parents (`mixColors`, OKLab hue/chroma blend, registered in
  `COLORS` as `mix-<hex>` and saved under `customColors`). Babies take each
  grade from a parent, with a 1/6 chance (`MUTATION_CHANCE`) of a grade
  neither parent has, and some personality. Up to 6 dinos per garden
  (`BREED.MAX_DINOS`; eggs count). Anything that
  needs "the other dino" uses `otherPet(d, filter)` (the nearest one).
- **Gardens** (`GARDENS`, `gardens`, `currentGarden`): three gardens (Meadow,
  Orchard, Hilltop), each with its own dinos and eggs (6 max); `pets` and
  `eggs` always point at the shown garden's. Time only passes in the shown
  garden: leaving one stashes its dinos and eggs (`stashDino`, `pausedAt`), and
  coming back resumes them exactly as they were, shifting growing-up and egg
  timers by the pause (`resumeDino`, `resumeEgg`). Only the shown garden
  catches up on time away when the game is reopened (`catchUp`). The selected dino can be
  moved to another garden with room (`moveDino`). Coins, basket and shop are
  shared. Old saves load into the first garden.
- **Evolution** (`EVOLVE`): what a baby trains most over its whole
  childhood (`d.lateTraining`, named from when only the end counted) decides
  what it grows into. The last third of childhood (`EVOLVE.WINDOW`) only
  passes while you're watching: time away (game closed or tab hidden) stops
  a baby at its start (`holdGrowingUp`, from `catchUp` and on
  visibilitychange; `breedingTick` skips babies while hidden); mostly Power turns a
  blob into a triceratops, mostly Fly into a flyno (`EVOLVE.INTO`). Stamina is a background stat
  (`EVOLVE.BACKGROUND`): set aside when picking, unless the others are even.
  Growing up raises the grade of the stat trained most a step, even with no
  evolution for it yet (Run, Swim stay blobs for now); if nothing stood out,
  the species' specialty (`EVOLVE.GRADE_BONUS`: blob → Stamina).
  Other evolutions go in `INTO` later.
- **Dino tools** (row under the friendship meters): rename, move to another
  garden, let go (two taps; never the last dino), and a 👪 family line
  (parents, siblings, babies; `d.parentNames` remembers parents who left).
- **Accessories** (`ACCESSORIES`, `wardrobe`, `d.accessory`): drawn on top
  of each pose in `drawPose` (cached per accessory in `layeredLook`).
  "bandana" is Bramble's gold one, won once by winning a race Bramble runs in
  or a Ring bout against him (`bandanaPrize`; it goes on the winner if it
  wears nothing). "bandana:<color>" are recolors (`accessoryLayer`, the dino
  recolor) sold in the shop, 3 unowned colors per restock at 200 coins. Any
  dino it fits can wear anything owned: "🧣 Wearing" in the dino card shows
  the owner's menu art (`accessory_color_grid*.psd` → assets/accessories/menu,
  `window.ACCESSORY_MENU`): the bandana drawn big in the worn color
  (`menuArt`) over a hand-drawn grid of 12 boxes (found by the importer,
  read row by row) that fill with each owned color in `BANDANA_GRID` order;
  tap to wear, tap again to take off, locked boxes give a hint (`renderWear`,
  `wearHint`, `wearAccessory`). Saved as `wardrobe` and per dino.
- **Coins & shop** (`COINS`, `SHOP`): races and bouts pay coins by difficulty
  and placing. The 🛒 Shop (its own view, like races) always sells heart
  fruit (300) and 3 eggs (500) in random colors (1 in 3 a rare mix), restocked
  every 5–6 min. Bought eggs hatch like bred ones, with no parents.
- **Saving:** `saveGame` / `loadSave` every 5 s and on leave. Old saves missing
  newer fields get defaults (e.g. a freshly hatched personality).

## Working with the owner

- They ask for one feature at a time and test in the browser. Keep changes
  focused, keep tuning numbers in the named settings objects with short comments,
  and explain what changed in plain language (they're an artist, not a programmer).
- Test in a real browser (Playwright works well) before handing back: both
  served over http and opened from disk, and at phone width.
- For now they work locally only and preview the HTML in VS Code's preview
  (which opens it from disk, so `offline_art.js` must stay current). Don't
  publish or update the claude.ai artifact unless they ask.
- The folder is a local git repo with no remote. They call a commit "taking a
  snapshot". Suggest one after a feature they've tested and liked, after an art
  import, and before a big or risky change. Commit only when they say to.

## Open threads

- Missing art: Flyno has normal, happy, wag, bonk, run, sleep, stamina and
  stamina_run (walk borrows another pose until drawn). Its wings are
  its bottom and top layers (not groups), set in `WINGS_ARE_FIRST_AND_LAST`.
- Boost sprint poses: a species drawn with `stamina_run` (+ `stamina`) uses them
  while boosting on foot in races (`boostRun`/`boostStep`, `boostFrames`).
- Pose folders must be lowercase. macOS treats `Normal` and `normal` as the same
  name, so a hand-made `Normal` folder catches imports and the game can't find it.
- Small art notes: in `triceratops_teal_run.psd` (nub) there are two copies of
  the back nub; big wings sometimes overlap the head.
- Bramble's `bonk` and `sleep` came from an older 1371 × 1380 master file, so
  import_art.py skipped them. They were placed by hand (scaled 0.4925 and offset
  (33, 85) in the 777 × 764 asset space, fitted to his standing pose) with empty
  wing layers. New Bramble PSDs should use the 1808 × 1558 canvas.
- Plans: more evolutions (one per stat, in `EVOLVE.INTO`); starters are still
  one blob and one triceratops for practice. More things to buy in the shop.
- Ideas discussed but not built: a playtest feedback form, and more
  permutation stats shown in the art (like neck length).
