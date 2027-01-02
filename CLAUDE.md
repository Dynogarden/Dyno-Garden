# Funky Dino World

A web pet sim: hatch, raise, and race dinos whose personalities grow from how
they're raised. The owner is an artist building it incrementally; they draw all
the art in Procreate and send it as layered PSDs.

Two versions: the 3D game in Godot (`godot/`, where all work happens now) and
the 2D prototype, shelved and kept in `2dproto/` (the HTML, `assets/`,
`art_originals/`, `psd_inbox/`, `import_art.py`, `import_garden.py`,
`borrow_wings.py`). In the 2D sections below,
paths are inside `2dproto/` (run its importers as `python 2dproto/import_art.py`).
`godot/tools/sync_art.py` copies 2D art from `2dproto/assets` into `godot/art`.

## Testing: the web test server

The owner talks to Claude over Remote Control and tests on other computers and
phones on the local network, through a test server on this PC,
`tools/test_server.py` (port 8060; open `http://<this PC's address>:8060/`,
status page `/status`; the same over https on 8443, see "Secure address"
below). It starts by itself at login, hidden (pythonw), from a
shortcut in the Windows Startup folder made by `tools/autostart.ps1`
(`-Stop` ends the running server, `-Remove` drops the shortcut; run it again
to start it). Run the script from a Terminal tab, not from Claude's own
shell: the Startup folder is in %APPDATA%, which this app only sees a private
copy of. After changing test_server.py, restart it: `autostart.ps1 -Stop`
then `autostart.ps1` (it starts the server through Explorer, so closing
that Terminal tab doesn't end it; a server started any other way from a tab
dies with the tab). It claims the port exclusively, so a second copy just
logs "already in use" and exits.

- It watches `godot/` (not `.godot`, `tools`, folders with `.gdignore`, or
  `*.import` / `*.uid` / `*.md` / `export_presets.cfg`, which Godot rewrites
  while exporting). `QUIET_S` (3 s) after the last change it builds: first
  `godot/tools/check_scripts.tscn` (`-- --check`: loads every script with the
  autoloads present; `Game` neither reads nor writes a save in `--check`), because
  Godot exports broken scripts without complaint; then a debug web export into
  `web_build/builds/<n>/`, packed into a smaller download by `tools/squeeze/`
  (it remembers unchanged models in `web_build/squeezed/`, so only the first time or a changed
  model takes a while; if it can't, the log says NOT SQUEEZED and the build goes live unpacked). Only a clean build goes live; a failed one is thrown
  away, the last good one stays, and open games show a red note with the
  mistake (knock-on errors from scripts that use the broken one are left
  out). Logs: `web_build/server.log`, `web_build/build_<n>.log`; state in
  `web_build/state.json`. Builds take ~5 s once Godot has imported everything.
- Caching is "always check" (`Cache-Control: no-cache` + content-hash ETags;
  the page itself `no-store`), so devices never run an old build but don't
  re-download unchanged files (the 31 MB engine).
- The server adds `/__dev/reload.js` to the page (`window.FDW_BUILD`): a build
  number and the frames per second bottom-left, the failed-build note, and a check of `/__dev/version`
  every 2 s; when a newer build is live it calls `window.funkyDinoSave()`
  (registered by `Game._web_hooks` through JavaScriptBridge), waits 1.2 s and
  reloads.
- Web look: browsers only get the Compatibility renderer. Shaders branch with
  `#if CURRENT_RENDERER == RENDERER_COMPATIBILITY` (water depth; no
  `pow(COLOR, 2.2)` on vertex colors) and `Look.light()` dims every light by
  `Tune.WEB.LIGHT` (0.45) there. Check the web look on desktop with
  `--rendering-method gl_compatibility`. Browsers can't use the computer's
  fonts, so fonts are packed in `godot/fonts` (`Look.hand_font()`: Gaegu with
  Noto Color Emoji / Symbols 2 / Math / Symbols fallbacks), trimmed by
  `python godot/tools/make_fonts.py` (rerun after adding emoji or symbols; it
  lists characters no font has; full fonts in `fonts_src/`, not in git).
- Installable app (PWA): `godot/web_shell/` (has a `.gdignore`, so Godot
  skips it; the server still watches it) holds the manifest, `sw.js`,
  `offline.html` and `icons/`, copied next to every build; the export
  preset's `html/head_include` links them. The service worker never caches
  the game (always the newest build, reload.js keeps working); it only
  shows offline.html when the server can't be reached. `loading.js` and `loading/` are the loading screen. Installing needs a
  secure address (localhost or https): plain `http://10.x` on the LAN gets
  iOS "Add to Home Screen" (full screen) and an Android shortcut, not a real
  install; the secure address below is installable. The in-app browser can't run service workers (if it ever
  shows the "can't be reached" page with the server up, unregister the worker there); check them
  in a real Chrome / Edge. Icons: `python godot/tools/make_icons.py` (the
  loading screen's 3D baby blob; also `godot/icon.png`).
- Secure address: the server also serves everything at
  `https://<this PC>:8443/` (`HTTPS_PORT`, `SecureServer`), with
  certificates from `tools/local_https.py` (needs `pip install --user
  cryptography`; without it, plain http only and a log line says so). The
  first run makes a small private CA in `tools/certs/` (not in git: its key
  must never be shared; delete the folder to start over, and every device
  then installs again) and signs a certificate for `localhost`,
  `<hostname>.local`, 127.0.0.1, ::1 and the PC's LAN addresses. Every
  `CHECK_S` (60 s) it remakes that certificate with the same CA if the PC's
  address changed or it's within `RENEW_DAYS` of expiring, so devices
  install the CA only once. The CA is name-limited (`ALLOWED_NAMES`:
  localhost, .local, .lan, .home.arpa, .internal) so it can't vouch for
  real websites. Each device sets up once from `/https` (download
  `/__dev/funky-dino-test-ca.crt` + steps for iPhone, Android, Windows,
  Mac). Saves are per address, so the https game starts its own save on
  each device. Checking it here: Git's curl (schannel) needs
  `--ssl-no-revoke`, and can't match IP addresses (a bug in that curl), so
  use `https://localhost:8443/` with `--cacert tools/certs/ca.pem`, or
  Python's ssl with that cafile.
- Godot 4.8 web templates (no-threads only) are in
  `%APPDATA%\Godot\export_templates\4.8.stable`. Each device keeps its own
  save in the browser, separate from the desktop `save.json`.

### Web build steps

- **Usual way:** do nothing. Save a change in `godot/` and the test server
  builds it; confirm with `curl http://127.0.0.1:8060/__dev/version` (the
  `build` number went up, `error` is empty) or `/status`.
- **When a build fails:** the red note and `/__dev/version` say which script
  and line; the full Godot output is in `web_build/build_<n>.log`. Fix it and
  save: the next build goes live by itself. To run the same check by hand:
  `godot --headless --path godot res://tools/check_scripts.tscn -- --check`
  (prints SCRIPTS OK or SCRIPTS BROKEN; never leave out `-- --check`, or the
  game may write a real save).
- **After adding a script with a new `class_name`:** run
  `godot --headless --path godot --import` once and save again, or the server's check
  says the name isn't declared.
- **A build by hand** (no server): from the project's top folder,
  `godot --headless --path godot --export-debug "Web"` exports to
  `web_build/index.html` (the preset's path; pass a path after "Web" for
  another folder). Serve that folder (`python -m http.server 8061 --directory web_build`)
  and open it; opening index.html from disk doesn't work.
- **Before a build, if needed:** after adding emoji or symbols, run
  `python godot/tools/make_fonts.py` (it also gives the symbol fonts
  Gaegu's line height: their tall lines once made the dino card 30% too
  tall); after adding a non-resource file the
  game reads with FileAccess, add its pattern to `include_filter` in
  `godot/export_presets.cfg` (it has `*.json` for the garden layouts).
- **Setting up on a new computer:**
  1. Godot 4.8 on the PATH as `godot`.
  2. Export templates for the same version: in Godot, Editor → Manage Export
     Templates → Download and Install, or the official
     `Godot_v4.8-stable_export_templates.tpz` (1.35 GB); only
     `web_nothreads_debug.zip`, `web_nothreads_release.zip` and
     `version.txt` are needed, in `%APPDATA%\Godot\export_templates\4.8.stable`.
  3. Python with `pip install --user cryptography` (the test server's
     https; run it from a Terminal tab, as the user site-packages are in
     %APPDATA%) and `pip install fonttools brotli` (for make_fonts.py) and the
     full fonts in `fonts_src/` (Gaegu, Noto Color Emoji, Noto Sans Symbols 2
     from Google Fonts; Noto Sans Math and Noto Sans Symbols from Blender's
     `datafiles/fonts`); only needed to remake the packed fonts.
  4. `godot --headless --path godot --import` once, then
     `.\tools\autostart.ps1` from a Terminal tab to start the server and
     have it start at login.

## Files

- `Funky_Dino_World_Prototype.html`: the whole game (HTML, CSS, and one script).
  Sections in the script are marked with `// ---- Name ----` banners.
- `assets/<species>/<pose>/<wing size>/{back_wing,body,front_wing}.png`: all dino art.
  Species: `blob`, `triceratops`, `flyno`, `run_dino` (placeholder name; shown 10% bigger, `displayScale` 1.23 as its art
  is imported ~11% smaller through a wider `CROPS` window; every pose drawn:
  the standing pose in four wing sizes; bonk, happy, run and wag sent as just
  a body that borrows the standing pose's wings (`WINGS_FROM_NORMAL`); sleep
  as just a body with no wings; blink made automatically like the others),
  `swim_dino` (a plesiosaur, placeholder name; normal, happy, wag (from
  `…_happy_wag.psd`, `POSE_ALIASES`), bonk, sleep, plus the automatic blink;
  its little nub wings: the lowest and highest layers named "…Wings…"
  are the back and front wing and everything else is body
  (`WINGS_BY_NAME`); lowered 46 canvas px to stand on the ground, `SHIFT`; shown ~15% bigger, `displayScale` 1.155;
  heart tail), `bramble` (rival). A species
  name may contain `_`: import_art.py takes everything before `teal` in the
  file name as the species (`run_dino_teal_big_wings.psd`). Wing sizes: nub, small, medium, big
  (Flyno and Bramble only have nub: Flyno's wings are drawn full size, `fixedWings`,
  and grow gently with Fly instead, 85% → 100% by Fly 300: `wingGrowth`).
  Flyno currently wears the blob's Big Wings: `borrow_wings.py` (run it, then
  import_art.py) scales the donor's wings to the body and moves them to where
  the species' own front wing joined (`BORROW`, `NUDGE`; `SIZE` .9: 10% smaller); its own wings are
  kept in `art_originals/flyno/` and the spot is always taken from those.
  New Flyno wing art from PSDs replaces this (then delete art_originals/flyno).
  A species can be shown bigger or smaller in the garden with `displayScale`
  (Flyno: 1.16, since its art is imported ~7% smaller), and can wear softer or
  lighter versions of the dino colors with `colorShift` (Flyno: a bit lighter;
  `speciesColor`). In import_art.py, a species' art can be nudged before
  trimming (`SHIFT`) or, if too wide, given its own wider window (`CROPS`;
  Flyno, whose poses span the bonk mark to the tail).
- `assets/garden/`: the owner's garden drawing, cut up by `import_garden.py`
  (`python import_garden.py "psd_inbox/UI_Draft.psd"`, or the newest
  `Garden*.psd`): the sky, each cloud on its own, the land (hills, grass,
  fence), the pond (its
  water layer marks where dinos paddle), the plank path, each tree and bush
  without its fruit plus each fruit/berry cluster on its own (touching fruit
  are split), and `garden.js` (`window.GARDEN_ART`: every piece's place in the
  drawing, in drawing px; pictures saved at half size). Group/layer names it
  reads are listed at the top of the script. The game lays the garden out
  exactly as drawn at one scale (`--sk` = garden width / drawing width, set by
  `updateFloor`), anchored to the bottom, so overlapping pieces stay lined up
  (the raspberry bush framing the pond). `layoutGarden` gives each tree/bush a
  row from where its base is drawn (its z among the dinos), and sets
  `POND.X`/`POND.Y` from the water; dinos walk from the floor back to
  `scene.backRowY` (where the grass spans the full width; `liftPx`,
  `depthLift`). The drawing is lifted by `SCENE.RAISE` (6% of its height;
  `sceneRaise`, CSS `--raise`) with open lawn in its own grass color in front
  (the land's box-shadow), for a deeper, more 3D garden: drawn pieces add
  `--raise` to their `bottom`, and `rowAt` / `liftPx` count it. On narrow
  screens `--scene-aspect` includes it so the sky isn't cut off.
  Trees/bushes hold as many fruit as are drawn. On narrow
  screens the garden is as tall as the drawing (`--scene-aspect`). Without
  garden.js the old SVG scenery is used. Clouds drift left to right behind
  the hills and wrap around (`CLOUDS.ACROSS` seconds to cross; `drifting`,
  the `drift` animation; off with reduced motion). import_art.py skips Garden*/UI_Draft* PSDs.
  A tree with a hidden "<Tree> Empty" group uses it as the tree under its
  fruit (shaded for no fruit).
- `assets/ui/` UI art. From UI_Draft.psd, import_garden.py (`cut_ui`, names at
  the top of its UI section) cuts: the stat card's pieces into `assets/ui/card/`
  (card, need icons + fills, each stat's name, bar fill + frame, exp strip and
  its 8 boxes, one pink exp fill, digits 0–9, "Lv"; the example "Lv N" right of
  `LV_FROM` is dropped from the names, and small gaps in the card's fill are
  patched), `hand.png` / `hand_cursor.png` (the petting hand; the pointer over
  dinos) and `heart_tail.png` (the tail heart, with the fill painted on the
  example dino, sized from that triceratops to the game's art), listed in
  `assets/ui/ui_art.js` (`window.UI_ART`, card pieces in % of the card). Run
  import_art.py after it so offline_art.js picks them up.
- `assets/accessories/<accessory>/<species>.png`: things dinos can wear,
  imported by import_art.py from `<species>_<accessory>.psd` (e.g.
  `trike_bandana.psd`, `blob_party_hat.psd`; "trike" = triceratops; `_` in
  the accessory's name matches a space in its layer name). The owner draws the accessory
  on the standing pose next to a reference dino; the importer first lines
  the reference up with the game's standing sprite and moves the accessory
  with it (`line_up`, `REFERENCE_MIN_MATCH`; the trike reference sits 60 px
  off), then fits it to every
  other pose by matching the dino's shape around it (`fit_accessory`,
  `ACCESSORY_MIN_MATCH`, scored on the dino's shape only; sleep poses never
  wear accessories, `ACCESSORY_SKIP_POSES`; the scarf copies the bandana's fits,
  `ACCESSORY_FIT_LIKE`, else fits by its collar, `ACCESSORY_FIT_TOP`; one drawn a bit short
  for a species is stretched sideways on import, `ACCESSORY_STRETCH`: Flyno's
  scarf 1.18×, already applied to its PNG) and writes
  `window.ACCESSORY_ART` into manifest.js. bronto.png waits for the bronto.
  `Accessories….psd` (`import_accessory_groups`, `GROUP_SPECIES`): one group
  per dino (Trike, Blob, Bronto, Run Dino, Plessie, Flyno) with that dino
  for reference and its accessories; every accessory layer switched on in a
  group (even if the group itself is off) is imported for that dino, and an
  accessory that dino doesn't have yet is imported even if switched off (the
  Aviator Goggles layers). The Candy Cane layer isn't used yet.
  `<species>_accessories.psd` (`import_accessory_sheet`) holds every accessory
  drawn on one reference dino (the switched-on group): each is the layer named
  like it there, or a top-level layer named like it even if switched off
  (swim_dino_accessories.psd's "Scarf"). An accessory drawn on only one
  species (`BORROWED_SPOTS`: scarf ← the swim dino) is placed for every other
  species where it wears another one (the bandana), centered on that spot and
  scaled to its width (`borrow_spots`, each run; `borrowed.json` lists those,
  and a species' own drawing replaces it).
- Blinking: import_art.py also makes a `blink` pose for each species with
  `normal` and `happy` (not rivals, `BLINK_SKIP`): the standing body with the
  happy pose's closed eye patched over the open one (`find_eye`: the highest
  small solid dark shape in the body; `make_blink`; soft patch `BLINK_PATCH`
  px around it). Don't hand-edit assets/<species>/blink; it's rebuilt every
  run. The game flashes it every few seconds while a dino stands in its
  normal pose, awake and not looping frames (`BLINK`, `sprites.blink`).
- Heart tail: import_art.py finds each pose's tail ball for `HEART_TAIL`
  species (blob, triceratops; `find_tail_tip`: the rightmost small round light
  shape) and writes `window.TAIL_TIPS` (x, y, heart width as fractions;
  `HEART_VS_BALL`) into manifest.js. While petted (tap: `HEART_TAIL.TAP_MS`;
  long pet: until released), the game swaps in heart versions of the poses
  (`heartTail`, `heartLook`, drawn by `drawPose(..., heart)` in the dino's
  colors; `showPose` maps picture → heart picture; no blinking meanwhile).
- `assets/toys/`: toys, from `<toy>.psd` (`TOYS` in import_art.py:
  bouncy_ball → its "Bouncy Ball" group, trampoline → "Trampoline"), drawn on
  the dino canvas next to a reference dino (ignored). Cut out at the dino
  art's scale and listed in manifest.js as `window.TOY_ART` (x, y, w, h in the
  777 × 764 art, can be outside it), so the game sizes them like a dino.
- More import_art.py rules: when a wings group ("… Wings …") and another group
  are both switched on, only the wings group is used (a body duplicate left
  on); wings all above (or below) the body go all in front (or behind);
  `<species>_teal_…_placement.psd` holds accessories (layers named like them)
  drawn on a reference dino, each imported like `<species>_<accessory>.psd`.
  Sized poses import first, body-only ones next, placements last.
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
- `godot/`: the 3D version in Godot 4.8 (`godot` on the PATH, from Chocolatey; see
  `godot/README.md`). First slice of the design doc's build order: one garden, blob and
  triceratops, petting/carrying/feeding/bashing/paddling/play/fly, needs,
  stats with grades and exp, the card from the owner's card pieces,
  saving. Models are built from metaballs by
  `godot/tools/make_models.py` (Blender 5.2, run headless): each moving part
  is its own object with its pivot where it joins (legs, tail, tail ball,
  eyes, wings) and animated in code, no skeleton. Part names must match
  exactly (a leftover object made them "Body_001" once). Dino colors: vertex
  color mask (red = tummy, green = speckles, blue = wings; UVs: accent color and nails) recolored by
  `shaders/toon_dino.gdshader`. Per-object shader settings (dino colors,
  fading, fruit shine, water) go through `Look.param`, which gives the mesh
  its own copy of its material: never Godot's `instance uniform` (its
  shared pool got scrambled as things came and went: the "black flash").
  Fading dinos drop pixels in a dot pattern (`dither_fade.gdshaderinc`). Tuning lives in
  `scripts/tune.gd` (same values as the prototype). Test with
  `godot --path godot -- --shot=PATH --wait=3` plus flags in the README; a
  test run saves to Godot's user folder, so delete
  `%APPDATA%\Godot\app_userdata\Funky Dino World 3D\test_save.json`
  after (test runs use their own save; the real one is `save.json`). The
  stat card is drawn in code (`scripts/card.gd`), not from the card pieces.
  Interface (README "The interface"; from the draft in `concepts/ui/`): a
  black frame with a colored strip, slanted pill buttons and chunky lettering
  (`fonts/title.ttf`, swap the file for another font) in the owner's button
  colors (`scripts/ui.gd`). The round menu (`scripts/wheel.gd`: Dinos, Food,
  Gardens, Settings, Colosseum, Stadium) opens over the live garden without
  covering it: the owner asked to pick things, like food for a dino, while
  still in the garden, so don't put menus in front of it. Stadium and
  Colosseum go to the plaza (`scripts/plaza.gd`), a 3D race hub. It's a
  garden square: Temple Terrace's marble, blue and gold among cherry trees (the owner's
  pick), ready-made by `tools/bake_plaza.gd` (README "The plaza"; drafts:
  `concepts/calm_arenas/`). Buttons tap
  by themselves (`Sfx._hear`). Test `--wheel=food,1`, `--plaza=stadium`.
  The owner wants every screen in this style: build new ones from `Ui`
  (`tile`, `pill`, `shell`, `words`, `meter_button`) and `HudParts` (results and other cards over the game: `HudParts.Sheet`). Decor
  pictures: `tools/draw_things.gd` (rerun after changing decor models).
  The card's Food page feeds the dino there. Eating (README "Eating",
  `Tune.EATING`): dinos bend down to fruit on the grass; dinos with arms (the
  run dino) hold it in their hands.
  Eyewear (swimming goggles `swim_goggles`, sunglasses, shutter shades) is one
  piece across the front of the face, resting on the snout, from the owner's
  references (make_models.py `EYEWEAR`, `GOGGLES`, `SHADES`, `FaceCurve`;
  drafts in `concepts/glasses/`). Aviator goggles (two round lenses, brass
  and leather) are `pilot_goggles` in saves, because the swimming goggles used
  to be `aviator_goggles` (`Gear.renamed` carries old saves over). Round glasses
  (`round_glasses`) are a true circle of wire round each eye, with no lenses, so the
  eyes show (make_models.py `ROUND`). Esc backs out of everything
  (`hud.back_out`; keep new screens doing it) and Enter presses the main
  button (`Ui.confirm`; do that for new screens too). Flying through a ring in races
  plays a flying-fast burst (`racer.rush`, `Tune.RACE_SKILL.RUSH`,
  `race._burst_ring`).
  Wings (`WING_SHAPES`, from the owner's wing drawing) have a smooth front edge,
  one round tip and soft swoops down the back, one more at each Fly stage,
  growing smoothly between stages (a "grow" shape key; `DinoData.grow_wing`);
  never a scalloped fan. The Orchard's, Temple's and Neon Night's (in glowing purples) lawns are painted in
  patches of green with blades along their far edges, from the owner's grass
  sketch (`scripts/lawn.gd`, `Tune.LAWN`; rerun `tools/bake_lawn.gd` after
  changing the land). Every dino is built on the baby model, made from the
  owner's baby paintover + 3D mock-up (`paintover_refs/Baby_*.png`; `BABY`, in make_models.py): a grown blob is the same model
  grown into its own shape (rounded back, longer tapering legs, freckles:
  make_models.py `GROWN`, `scripts/grown.gd`, README "The grown blob, and toes"; `blob.glb`); the triceratops is the baby with the power hint
  built in plus a frill and horns (`TRIKE`). The blob (babies too)
  and triceratops wear the run dino's head, the owner's favorite face
  (`CUTE_HEAD` / `CUTE_FACE` in make_models.py: its pieces moved down to the
  baby's head spot, its eyes and cheeks; from the owner's paintover, a
  lower forehead and the back of the head sloping into the neck through a
  `nape` instead of bulging back over the wings (the run dino's own head
  is unchanged); the triceratops with a shorter
  snout, `TRIKE_SNOUT`, and its frill flaring out of the face
  into three soft lobes, from the owner's paintover: README "Triceratops frill"; the flyno has
  its own head, `FLY_HEAD`, from the owner's rival drawing: round and high
  with a short soft muzzle, and its own leaner, longer body, `FLY["frame"]`:
  deep chest, tucked waist, hips and thighs, never an even tube). `FACE_SLIM` 0.9 (the swim dino's
  own head isn't slimmed). Ink lines are 1.2x their old width and grow a
  little as the camera comes closer (up to 1.6x zoomed in on a dino) so
  they look about as bold at every zoom (`Tune.INK`,
  `shaders/ink_width.gdshaderinc`); small parts (horns, hats,
  glasses) get a finer line that fits them (`Look.fine_line`, README "Ink lines on small
  things"). Scenery look inspired by the owner's
  painted reference: turquoise water glowing paler at the shore with soft
  white brush-stroke ripples (`water_toon.gdshaderinc`), white waterfalls
  with turquoise streaks and a mist cloud (`Tune.SPRAY`), sunny yellow-green
  grass, pale cream cliffs with grass hanging over their tops
  (`CLIFF_DRAPE`) and moss on the ledges, beige stone edges where land
  meets water (theme `"shore"`), little pink flowers and grass tufts
  dotted over the lawn (`build_lawn_bits`, `LAWN_BITS`; meshes named
  `Plain_…` get no ink line), trees and bushes with sunlit tops
  (`plant_models.py`). Tree crowns are round clouds on curving
  branches, fruit bushes simple round domes of soft puffs. In the
  Orchard and Frostlands the pond is part of the one water sheet with an
  organic outline (`pond_wobble` / `pond_sx` in the layout, `pond_k`; the
  game's `GardenMap.in_pond` uses the same wobble), and little stones line
  every shore at the real waterline (`build_shore_stones`,
  `SHORE_STONES`; none where water runs into water, under bridges or at
  the cliffs). The temple keeps its marble basin (`garden_pond`). The water
  sheet's UVs are kept small (big UVs came out white in the game).
  Refined from the owner's second concept: bluer water, lily pads on the
  Orchard pond (`build_lily_pads`), chunky grey flat-topped boulders on the
  banks (`boulder`, theme `"boulder"`), crowns shaded clump by clump
  on sturdier trunks, flowers in white / yellow / pink / blue on leaf rosettes,
  broad-leaf plants by the cliffs and water, and stepping stones and
  boulders on the lawn (`LAWN_BITS`). Babies (⚙️ "Hatch a baby
  blob", "Fast growing", now in Settings → Extras) lean toward
  their evolution with the blob's shape keys (power, run, swim, fly) and
  evolve in a blue cocoon (`Tune.EVOLVE`), raising the grade of the stat they
  evolved for (Run for a run dino, even if Stamina was trained more); the run dino (`RUN`) and swim dino
  (`SWIM`) have their own models from the owner's drawings, and flyno
  (`FLY`) is built on Riff: a swooping crest, fluffy chest, soft round
  wings (`SOFT_WING`), an arching tail with a puffball. Wings fold back asleep
  (`Tune.CURL.WING_FOLD`).
  See godot/README.md.
  Garden: a lawn ringed by layered cliffs with two
  waterfalls, a river cutting off an island reached by the owner's wooden
  bridge, the pond fed by a creek (`terrain.glb` + `garden_layout.json` from
  make_models.py; `scripts/garden_map.gd`). The owner's .blend models live in
  `godot/blender_src/` and are converted by `tools/import_models.py`. Decor
  and fruit plants are bought in the 🛒 Shop (`Tune.DECOR`), placed, moved by
  holding, put away on 📦. Camera turns, tilts and zooms. Dinos follow the
  owner's baby paintover; the tail ball pops into a pink heart. Earlier dino
  models are kept in `godot/backups/`. Dino colors follow
  the owner's rules, for every new dino, rival and draft too (README "A dino's colors", `Look.paint`,
  `tools/accents.py`): the wings a much lighter, softer version of the main color; the tummy half as
  much lighter (it must show on pale dinos too: `Tune.TUMMY_SHOWS`); a soft accent color picked from the main color's harmonies at hatching, fading in softly over just the
  feet, hands, end of the tail and tips of frill, crest, spikes and ears (the tail ball fades on to the wings' color); where it starts on
  legs, arms, tail and frill, a soft band of a richer main color (`Look.rich`, `Tune.BAND`; the owner's pick, never neon); horns
  and nails between white, beige, brown and black, a bit paler than the body so they never stand out much. Asleep, the head and neck tip down
  to the side as one piece (a "curl" shape key on the body, split from it
  by a slanted line through the neck: `CURL` in make_models.py and
  `Tune.CURL`, kept in step). `--profile` makes a clean teal model shot; paintover
  references go in `paintover_refs/`. Races: Races on the card (or Stadium on the wheel) opens the plaza's cups
  (Beginner run/swim/fly/power, Intermediate + Mixed, Expert, Grand Tour; five races each, the
  5th gives a prize the first time; `scripts/race.gd`, `cups.gd`,
  `Tune.CUPS`); the shop's 🥚 tab sells heart fruit and eggs (rarity,
  two-tone, Pearl / Opal finishes, "shiny" / "jewel" in saves; `eggs.gd`, `Tune.EGGS`) that sit in the
  garden until they hatch (`egg.gd`). See the README's test flags. Accessories (bandana, scarf,
  party hat, earmuffs, swimming goggles, sunglasses, sweater, a winter hat knitted to match it, and a snail shell
  on the back from the owner's sketchover: `SHELL` in make_models.py) in every dino
  color, plus Neon Night's equalizer bandana, shutter shades and neon
  headphones (glowing, pulsing to the beat): the shop 🧣 tab sells a
  rotating stock of 6 kinds, each in one color (`Game.shop_gear`,
  restocked with the eggs), card 🧣 Wear page; modeled over each body inside the
  dino glbs (`Acc_<kind>`, `build_accessories`), shown by `scripts/gear.gd`.
  Trees and bushes dress for
  their garden (`Look.garden_dress`: neon teal leaves, Frostlands snow);
  pines get an unbroken ink line (`Look._smooth_outline`). Along the bottom (phones) the
  card takes up to `CARD_BOTTOM_SHARE` .63 of the garden. Placing decor: `Tune.PLACING` spacing, and
  `garden.spot_problem` says why a spot won't do (what it's too close to,
  the water, off the grass): anywhere on dry ground inside the cliffs
  (`GardenMap.on_ground`), fruit plants within `PLACING.PLANT_REACH` of
  where dinos walk on the same side of the river (`lawn_edge_near`). The
  Orchard / Neon / Frost walk area includes the strip in front of the
  river's bend; walks that would cut across the river go round
  (`_crosses_stream`, `_stream_detour`). Zoomed in, trees, decor and the
  land's own props in front of the dino fade (`_fade_around_focus`,
  `_gather_props`, `Tune.FADE_IN_FRONT`; scenery / neon / glass / portal
  shaders include `dither_fade`).
  Soft contact shadows under everything (`Tune.SHADOW`); the sun shines from
  the front so things don't look like they float. The garden is a round
  disk floating in space (`LAYOUT["disk"]`, `build_disk_side`, space sky;
  races keep a blue sky), ringed by cliffs that phase out where they'd
  block the view (`shaders/cliff.gdshader`). Cartoon water with shore foam
  (`water_toon.gdshaderinc`), pond and river sunk below the lawn. Hovering
  anything usable makes it glow with a hint (`Tune.TOUCH.PICK_RANK` picks
  what's on top). Friends and breeding: friendship per pair, hidden Mate,
  heart fruit, eggs with a parent's color or a mix and each grade from a
  parent (`Tune.FRIENDS`, `Tune.BREED`; README "Friends and breeding").
  Dinos together (`Tune.TOGETHER`): huddles (friends in a circle, noses
  touching; `garden.huddle`, test `--huddle=5`), tag, sharing fruit with hungry friends,
  accidental bonks (giggle or 💢), Good friends napping side by side.
  The pool, river and creek are one water sheet with foam at the real
  waterline; fruit trees have forked trunks and bumpy crowns; fruit shine
  (`Tune.FRUIT_SHINE`); lanterns glow (`Tune.LANTERN`) and stand 3/4 of a
  fruit tree tall (`Tune.DECOR` "scale"). Nests are straw beds (`NEST`
  in make_models.py). Heart fruit says why no egg is coming (too young,
  no partner, not Friends, garden full). Five gardens (Orchard, Sunny Shores (the Beach),
  Frosty Field (the Frostlands; its pines are the owner's own models under powdery snow), Temple Terrace (the Temple Garden) with Greek pillars, a bell to ring and stone
  overpasses over a long pond, and 🌴 Neon Night, a synthwave night
  garden: README "Neon Night"; `Tune.GARDENS`, make_models.py `LAYOUTS` /
  `THEMES` / `PROPS`, one terrain + layout file each), switched from the
  wheel's Gardens; each keeps its own dinos, decor and eggs (save v3,
  `Game.gardens`), plus the 📦 Dino Storage (`Game.box`). The card's 🏡 Home
  page moves a dino, stores it or lets it go (`garden.send_away`). Legs
  have rounded haunches (`BABY["haunch"]`, legs slimmed to `leg_r` .105);
  nests a soft straw edge. Placeholder music per garden plus the Fortune
  Teller's tent, composed by `tools/make_music.py` into `audio/`, played by
  the `Music` autoload (🎵 on/off in Settings). 🔮 Fortune Teller on the dino
  card (`scripts/fortune.gd`, `Tune.TAROT` / `TAROT_DECK`): one tarot card
  per life, upright buff or reversed quirk, shown on the About page
  (`DinoData.fortune`, `fortunes`, `lives`; a reborn dino draws anew). Dino outlines sit a little back in depth
  (`Look.DINO_LINE_PUSH`) so parts meeting don't draw black creases. Dye
  fruit (`scripts/dye.gd`, `Tune.DYE` / `DYE_BUZZ`; burps, hiccups, glitter
  sneezes, zoomies then a crash nap, shimmer, tummy aches). Every dino but the swim dino has three little toes per foot (`add_toes`).
  Bramble: a 5% smaller
  triceratops (a small blob leaning to Power as a baby) in pale brown with a `Frown` part, a plaster on one horn and a mended gold bandana
  (`Tune.CUPS.BRAMBLE`), a baby in the Beginner Power cup, then ⚔️ Rival
  races (level "rival"). Bandanas are solid; dots / stripes / gingham are
  drawn by the gear shader (`pattern`) and unlocked by beating Bramble
  (`Tune.CUPS.CAST` "opens", `Game.unlocks`). Riff, the Fly rival (the
  owner's drawing and name; he was Thistle, and "thistle" is still his id in the code and saves): an edgy flyno in black-rimmed
  sunglasses, a top fang, always a smug smirk, who shows his face only when
  you beat him in his 5th rival race (the owner wants the suspense; `race._unmask`,
  `tools/make_thistle.py`, `Tune.LOOKS`, `Tune.CUPS.CAST`).
  Burr (Run) and Nettle (Swim) are rivals too, and beating them in all five races
  opens the Top rivals, Teasel (Run) and Sundew (Swim): README "The Run and Swim
  rivals", `Tune.CUPS.CAST`, `tools/make_rivals.py`. So do Bramble and Riff:
  Holly (Power) and Edelweiss (Fly), `tools/make_top_rivals.py`.
  Balance: skills reach ~4000, rivals top out at 1700 (`OPPONENT_BEST`, the
  owner's number); race speed is a gentle curve (README "Balance"; simulate
  before changing it). The
  audience in the stands is tiny batched dinos (`crowd.gd`,
  `tools/make_crowd.py`: rerun after changing a dino). Special moves per species (`Tune.SPECIALS`), movement
  styles by skill (`gait.gd`, `Tune.GAITS`), and every egg hatches in its own
  tint (`Eggs.tint`).
  Rivals talk in a bubble beside a moving portrait (`RIVAL_LINES`: only
  words said out loud go in the bubble, descriptions on their own line). README: "Dye fruit", "Bramble", "Riff".
  Races have timing presses (`Tune.RACE_SKILL`, ⬆ / W / button): jump logs
  (Run), ring dashes (Fly), run-up shoves with oomph (Power; Power stat sets
  shove distance), strokes on the beat with streaks (Swim). Repeat tarot cards in
  later lives stack +10% per earlier draw (`Tune.TAROT.STACK`, `echoes`).
  Time of day follows the computer's clock (`scripts/daylight.gd`,
  `Tune.DAY`; sun, sky glow, ambient, cloud tint, brighter lanterns at
  night; test `--hour=H`); clouds are 3D puffs (`Tune.CLOUDS`). 🏛️ The
  Colosseum (`scripts/colosseum.gd`, `Tune.COLOSSEUM`, from the plaza):
  the prototype's Bonk Ring in 3D, four tiers (Beginner, Novice,
  Intermediate, Champion) of five bouts, power-nap mashing, Bramble last;
  progress in `d.cups["colosseum_<tier>"]`; test `--colosseum=T[,B] --go
  --auto`. Clashes are a head-swing bonk and a knockback (`Tune.BONK`,
  `racer.gd` `wind_up` / `bonk` / `knock`; the head turns by the `swing_a` /
  `swing_b` shape keys, make_models.py `SWING` = `Tune.HEAD_SWING`), and
  fighters are spaced by `Racer.reach` so they never overlap. Bouts are on a dock in a koi
  pond (`tools/bake_arena.gd`); a loser lands on its lower ring, never in the water (the
  owner's wish). Dinos keep personal space (`Tune.PERSONAL_SPACE`,
  `_keep_apart`, two circles per body). Decor turns while placed or held
  (Q / E, wheel, ⟲ ⟳; `Tune.DECOR_TURN`). Tapping a tree, bush or decoration
  picks it (`garden.pick_item`, it glows): Turn, Move, Another and Put away come up
  beside it until you tap the grass; but one a dino can
  use (trees, toys, nests) just sends your dino over, unless Decorate is open.
  Holding it moves and picks it any time. Things that are only to look at (not `Decor.used`) can be picked, hovered or moved only while Decorate is open. With the camera on a dino, Q / E always turn the camera. Neon
  accessories swell on the beat (`Tune.GEAR_PULSE`); the headphones' colored
  shells glow, not the speaker faces. The lantern, fence and nest have a
  version per garden (`<id>_<garden>.glb`, make_models.py
  `build_themed_decor`: lanterns in `tools/lantern_models.py`;
  driftwood-and-rope / log / marble balustrade / neon-tube fences; rattan,
  knitted, marble-and-cushion and beanbag nests; `--only=themed`; the
  lantern's light per garden in `Tune.LANTERN.THEMES`). Fences are grid
  pieces (`Tune.FENCE.CELL` 1 m): a post plus a "Rails" half-span the game
  copies toward each neighboring piece (`Decor.join`, `garden._join_fences`);
  a lone piece runs the way it's turned. Toys (`Tune.TOYS`, Tune.DECOR
  "toy"; models `deco_dream_ball` / `deco_trampoline` / `deco_treadmill`,
  in dreamy pastels: README "The toys"): a starry ball (a beach ball at the
  Beach) (tap kicks it away, hold-and-fling throws it, `Decor._roll`; dinos
  chase and nose-bop it, `Dino.chase_ball`, `garden.ball_noticed`), a
  trampoline (`bounce_on`: Stamina + Fly) and Neon Night's treadmill
  (`run_treadmill`: Run; one stands in Neon's front left corner, added once
  to older saves via `unlocks` "neon_treadmill"). Dinos use toys on their own
  (`garden.toy_for`); standing on one raises them (`_perch`). Test
  `--decor=trampoline,0,3 --toy=trampoline`. With the card along the bottom,
  opening a tray parks the card and the camera stays on the dino
  (`hud._card_parked`). Waterfalls: blue with white streaks, fraying and
  fading into the pool (`shaders/waterfall.gdshader` `fade`).
  Every garden's own props, flower clumps, grass patches, leafy plants and
  stones are separate pieces you can move, turn and put away like decor
  (make_models.py `scenery_<garden>.glb` + the layout's "scenery" list,
  `FIXED_PROPS` stay in the land: the temple bell; Tune.DECOR "scn_…" with
  "scenery"; `garden._add_scenery`, `_own` turns a moved piece into a saved
  decor entry and lists it in `Game.scenery_taken()`; "tiny" pieces never
  block placing or fade). Workouts tick by the second (`_workout_tick`:
  an exp section every `EXP_EVERY` 3 s, longer sessions when `bored()` or
  rested); treadmills side by side are group workouts (`Tune.TOYS.GROUP`,
  `garden.workout_mates` / `invite_workout`; pairs who don't get along
  become 🔥 Rivals, `DinoData.rivals`). Dancing round the boombox (any
  `"music"` decor, `garden.music_spot`; it bounces and floats notes,
  `Tune.BOOMBOX`) builds `DinoData.dance` skill (`Tune.DANCE` TICK…;
  taught by better dancers, friendship for dancing together); clumsy
  dancers `trip()` with a >~< face (`SquintL/R` + `Wobble` parts in every
  dino glb, `dino_squint` / `dino_wobble`) and others cheer, giggle or
  snicker (`garden.react_to_trip`). Grumpy moments and bullying
  (`Tune.MEAN`, the rare "bossy" trait): `bothered_by`, `bully`,
  `stand_up_for`, `garden.defender_for`; `sulk()` droops the tail.
  Test: `--trip`, `--bully`, `--workout [--rivals]`, `--oops`, `--sulk`.
  🎮 Garden minigames (`scripts/minigame.gd`, `Tune.MINIGAMES`; card
  🎮 Games → the "games" tray, `hud._fill_games`): 45 s, one per stat,
  played in the garden while the camera follows the dino (`_follow`,
  `MINIGAMES.CAMERA`; props in front fade, `_fade_around_focus` uses
  `garden.minigame`): ⭐ Star Dash (Run), 🐟 Fish Catch (Swim, pond / the
  Beach's shallows only, `_swimmable`), 🎈 Balloon Pop (Fly, ⛈️ storm
  clouds cost points), 🪨 Boulder Bash (Power, guard the 🧺). Hold a finger
  or the mouse where the dino should go, or steer with WASD / arrows; hold Boost (Space) while the stamina bar lasts (`MINIGAMES.BOOST`) (the minigame takes the pointer
  before the garden); the stat sets speed; combos up to x4. Score → exp
  (`POINTS_PER_SECTION`) + Stamina + coins; today's best and best ever in
  `Game.minigames` (saved), bonus for beating today's. Pieces are 3D
  (`tools/game_models.py` → `minigame.glb`), each with a shadow and a ring on the
  ground right below it so you can see where it is (`_mark`). Test:
  `--game=star|fish|balloon|boulder [--auto]`.
  🐉 Dragonfruit (`Tune.DRAGON`, `scripts/dragon.gd`, `DinoData.dragon`;
  README "Dragonfruit"): three kinds (pitaya, golden, moon) grow horns,
  spines, a tail tip and wings, a part at a time over ten fruit, each part in
  the look of the fruit that grew it (mixable); models from
  `tools/make_dragons.py` (rerun after changing a dino's body). Test:
  `--dragon=pitaya|golden|moon|mix[,N]`, `--feeddragon=LOOK`. First concept
  pictures in `concepts/dragonfruit/`.
  Race tracks in the gardens (`scripts/practice.gd`, `Tune.PRACTICE`; README "Practice
  course"; each garden's own pieces: `tools/bake_practice.gd` → `models/practice/`), each bought in the Shop for its own garden (`PRICE`, `Game.has_track`): a loop on the garden's front lawn (`SPOTS`; the Beach's is
  shorter): start gate with a lap clock, rings, splash pool, logs, a bag to
  bonk, a sparring mat in the middle. Tap a part, drop a dino on it or use
  the Games menu; dinos also go by themselves (`OWN_CHANCE`). The hoops are
  on the front straight so they stay behind the usual camera. Decor can't
  stand on it (`garden.spot_problem`; older saves' things step aside,
  `_beside_practice`). Best lap: `Game.minigames.lap`. Test
  `--practice=lap|swim|fly|power|spar`. Scrolling over a menu or the card
  never zooms the garden (`hud.over_panel`). A tray with a dino zoomed in on
  docks at the side (`Tune.SCREEN.TRAY_SIDE_W`) so the dino stays in view.
  Races run on raceway island (`scripts/raceway.gd`, `Tune.RACEWAY`; README
  "Raceway island"): one five-lane track network (the owner asked for wide
  tracks) round a stadium, four areas (Log Meadow, Boulder Quarry, Windy
  Cliffs, Lily Lagoon), a turntable after each that goes home or on by one of
  two ways: 60 courses. `Tune.RACEWAY.COURSES` says which each cup race runs.
  Levels: Beginner, Rival, Intermediate, Expert, Grand Tour and "custom"
  (Your own: flip the turntables on the map; `Game.minigames.raceway`). Land
  and network: `tools/make_raceway.py`, then `tools/bake_raceway.gd`
  (`models/raceway/`); its props are built by `scripts/race_shapes.gd`. Racers are `pos` meters along the course; five in a
  race. Power stretches push a ball into a goal (`race._goal`; the owner
  dropped the crates). Each race's own way is dressed when it's set
  (`Raceway.dress_route`): flags, balloons, running arrows and name signs,
  plus the "Next" sign on screen (`HudParts.Next`, `race._tell_next`).
  Racers with any Fly leap off the top of the Waterfall Slide and glide down,
  farther and a little faster the more Fly they have (the owner's wish);
  Fly 0 swims down it (`race._doing` "soar", `Tune.RACEWAY.LEAP`).
  The draft is in `concepts/tracks/`. Test
  `--race=grand,mixed,1 --go --auto --stats=300`, `--race=custom,free,0`.
  Renaming: tap the name or pencil on the dino card (`card.rename`,
  `Game.rename_dino`, `DinoData.clean_name`); on phones the web page's own
  text box asks (`scripts/name_box.gd`: iPhones only open their keyboard for
  one of those). Best times per race: `DinoData.times` and `Game.records`
  (`Cups.time_key` / `clock`), shown by `HudParts.Times` in the plaza and on
  the map before a race.
  Save files (Settings → Save; `scripts/save_box.gd`, `Game.check_save` /
  `switch_to` / `backups`): on the web the page's own buttons save, share and
  pick files. A dino's life (`scripts/life.gd`, `Tune.LIFE`): birthdays with
  cake and party hats, old age, then a pink cocoon and an egg that hatches as
  the same dino (`DinoData.reborn`). "Passing on" (Settings → Extras) is off
  by default, so every dino comes back; on, some leave a flower instead.
  Music: "race" (200 bpm: two beats = one swim stroke, `BEAT_S`; strokes follow
  the music as heard, `Music.steady`), "colosseum"
  and `Music.sting` tunes. Family races (level "custom", event "family",
  `Cups.pals`). Smoothness: races draw everything new behind the cover first
  (`race._warm`), don't autosave (`Game.hold_saves`), and `Screen.place` /
  `_keep_smooth` softens the 3D on slow phones.
  How to play (the ? button under Decorate, `scripts/how_to.gd`): lessons with looping clips
  recorded from the real game (`tools/make_howto.py`; README "How to play").
  Never mention the hole, Riff's face or dragonfruit there: surprises.
  The Shop is its own screen (`scripts/shop.gd`, `garden.open_shop`; README
  "Races, cups and the egg shop"): tabs, a list and a big card; new things to
  sell go in its `_stock`. Test `--shop[=eggs|treats|wear|use|decor]`. Buying
  an accessory never puts it on a dino (the owner's wish): that's done on the
  card's Wear page or in the wardrobe (`scripts/wardrobe.gd`), a screen like the
  shop with the dino on a stand. Both list each accessory once, in its default
  color, with its colors behind a tap (the owner's wish). Test `--wardrobe=head --wear=party_hat:red`.
  Dino portraits in round frames (`HudParts.face`) stay inside the circle with
  the frame's line over them; only heads, hats and horns poke out on top.
  Neon glow lights its surroundings (`scripts/glow.gd`,
  `shaders/glow_light.gdshaderinc` in every lit shader, `Tune.NEON.LIGHT`;
  glow spots from make_models.py `glow_points` → `models/glows.json`;
  README "Neon Night"; test `--noglow`). Decorate (`scripts/decorate.gd`; README
  "Decorate"): a slim strip along the bottom with tabs, the same piece staying in
  hand to place several (paid for as each goes down), buttons beside a tapped
  thing, and Undo; the owner likes it as drafted (`concepts/decorate_menu/`). Garden-themed decor per garden
  (`Tune.DECOR` "garden", make_models.py `DECO_PROPS`). Cliff layers roll
  softly, grass hangs over the rim in rounded tongues, and streams run in a bed
  between stones before pouring over (`LAYERS`, `CHANNEL`, README). The Beach is
  open: low dunes at the back and a sea at the front right that spills off
  the disk; dinos swim in it (`SEA`, `build_sea`, `GardenMap.has_sea`).
  Any screen, one adaptive layout (README "Any screen"): the `Screen`
  autoload (`scripts/screen.gd`, `Tune.SCREEN`) sets the interface size
  from the window and pixel density (1280 × 720-like on computers, never
  under 0.75 CSS px on phones), widens camera views on narrow screens
  (`Screen.fov`), and tracks touch (`Screen.touch`, two-finger buttons
  `multi_touch` / `held`, `key_hint`, `fit_text`). Every screen lays
  itself out from `Screen.size()` each frame (`hud._layout`, `card.fit`,
  race / colosseum `_layout`, fortune `_fit`): no fixed anchors or
  offsets, button rows are HFlowContainers. The card docks at the side or,
  on narrow screens, along the bottom; the zoomed-in camera frames the dino
  in `hud.open_space()`. Touch: pinch zoom, twist turn, two-finger tilt,
  tap/drag to place decor. Test sizes with `--resolution 750x1624` +
  `--dpr=2`. No gamepad support yet ("console" = TV-size scaling only).

## Running (2D prototype)

Serve `2dproto/` (`python -m http.server`) and open the HTML; double-clicking
it also works thanks to `offline_art.js`. Saves go to localStorage key
`funkyDinoWorld.save.v1` (separately per web address). Add `?colors=blue,pink`
(or `blue/yellow` for a yellow tummy)
to start a fresh pair in those colors; that test game saves to its own key
(`….save.v1.test`, `TESTING`, `saveKey`) and never touches the real save.

Keeping saves safe ("Keeping your save safe" in the script): backups in
`funkyDinoWorld.backups.v1` (`BACKUPS`: made on opening the game, every 10 min
of play, and before starting over, restoring or loading a file; the newest 6
are kept). A save that exists but can't be opened is kept as a backup that's
never dropped, before the new game saves over it. ⚙️ Settings: "Save to a
file" / "Load from a file" (`switchToSave`) and 🕘 Backups with Restore
(two taps). Anything that replaces the save sets `starting` so the leave-page
save can't write the old one back.

## How the game fits together

- **Art:** each pose is composed on a canvas from its three layers, recolored per
  dino color from the species' teal (or brown) base (`recolorPixels`, `TINT`;
  species can override with `SPECIES.<id>.tint`). Wings pivot where they overlap
  the body (`wingAnchor`, found automatically). Poses not drawn yet borrow
  another (`spritesFromPoses`).
- **Two-tone dinos** (`TUMMY`, `d.tummy`, a color id or null): the pale
  parts (tummy, horns, tail tip, Flyno's crest, pale wing feathers) take a
  second color; on wing layers the cream feathers of medium and big wings
  (hue around `TUMMY.WING_HUE`, outside the body's hue) are tinted too
  (`recolorPixels`' `wings`, set by `artLayer` for *_wing.png); one-color
  dinos keep cream wings. (`recolorPixels`' `tummy`; `TUMMY.MIN_SAT`/`MAX_SAT`/
  `LIGHT_PULL`). A dino's paint is "color|tummy" (`paintOf`), passed as the
  color id through `layeredLook` / `artLayer`, so it's cached like any color.
  Eggs carry `tummyId` and show it as bigger speckles (`.egg.two-tone`,
  `--speck`, `speckColor`). Babies take a two-tone parent's tummy
  (`BREED.TUMMY_INHERIT` .75) or now and then a new one (`TUMMY_MUTATION`
  1/8; `babyTummy`); shop eggs are two-tone 1 in 8 (`SHOP.TWO_TONE_CHANCE`),
  cup/tier prize eggs always, reborn dinos keep theirs. Saved per dino
  (`tummy`) and egg (`tummyId`); custom mix colors used as tummies are saved
  too. Test: `?colors=blue/yellow,pink/purple`.
- **Wings grow with Fly:** `WING_STAGES` (nub 0, small 25, medium 45, big 70),
  scaled 80% to 100% within each stage, full at `WINGS.FULL_AT` (150).
- **Needs** (affection, rest, fullness, 0 to 100) and **stats** (swim, fly, run,
  power, stamina, 0 to 4000). No Energy stat: it was removed on purpose.
  Needs drain over time (`DRAIN`), with gentler catch-up while away.
- **Stat levels:** training never adds points directly. It fills exp sections
  (`trainStat`), and 8 sections level the stat up by a random amount set by
  that stat's grade, E to S (`LEVELING.GAIN`: E 10–12 … S 20–23 points; raised by 3 from 7–9 … 17–20). Levels cap at
  `LEVELING.MAX_LEVEL` (99), where the meter turns gold. Grades are rolled at
  hatch and saved along with exp and levels. Wings therefore grow in level-up jumps.
- **Huge fruit** (`HUGE`): each fruit has a `HUGE.CHANCE` (1 in 12) of
  ripening huge (rolled per spot in `growFruit`, `item.huge`, saved as
  `fruitHuge`): drawn bigger with a glow, and it's its own fruit kind
  (`hugeApple` etc., `hugeId`, `baseFruit`; twice the fullness and stamina
  exp; counts as the favorite of its base kind). The basket shows a ✨ chip
  only when you have one; Quick feed saves them. Code that drops fruit uses
  the fallen element's `dataset.fruit`, not the tree's kind.
- **Dye fruit** (`DYE`, `FRUITS.dyeRed/Yellow/Blue/White/Black`, special like
  the heart fruit, so Quick feed skips them): bought in the shop in bundles
  (`DYE.BUNDLE` for `BUNDLE_PRICE`, one "Dye fruit" tile with a button per
  dye). Eating one nudges the dino's main color (never the tummy) a step
  toward that palette color around the color wheel (`dyedHex`: hue turns
  π / `DYE.STEPS` per fruit, the short way, so ~75 to go from one side to
  the other; colorfulness `CHROMA_STEP`; white / black change lightness,
  `LIGHT_STEP`). The new shade is a custom color (`dyedColorId`, "mix-<hex>",
  saved while in use), the look is redrawn (`refreshLook`), with a puff of
  the dye's color (`dyePuff`). Each fills `DYE.FULLNESS` (15) and a full dino (`FULL_THRESHOLD`) turns them down, so it's a few at a time.
  Too many have side effects ("Too many dye fruit" in the script, `DYE_BUZZ`):
  each dye fruit adds to a hidden buildup (`d.dyeBuzz`, halving every
  `HALF_LIFE_MIN` of play in `lifeTick`; saved with `dyeHex`, the last dye's
  color, and `tummyAcheUntil`). Tiers (`TIERS`, `dyeTier`): a little much →
  dye burps (a puff of the dye's color) and a fidgety tail; too much → also
  the zoomies (fast laps, then a crash nap: Rest dropped to `SLEEPY_AT`) and
  distracted training (`trainStat` loses `DISTRACTED` of the exp; the exp
  toast says "(distracted…)"); way too much → also tummy aches (won't eat,
  by hand or on its own, for `TUMMY_MIN`). A quirk may happen every
  `CHECK_S` (`CHANCE` by tier, at most one per `GAP_S` per dino; not with
  reduced motion). Nothing lasting. Hints, no spoilers: the card's age pill
  adds "🎨 feeling a bit… colorful" (more by tier, `dyeNote`), and the shop's
  dye tile says "Contains artificial colors. Enjoy in moderation." `d.originalColor` remembers its color before
  any dye (saved). Placeholder fruit drawing: `.dye-fruit` (a CSS fruit in
  the dye's color) until they're drawn; their own row in the Food tray
  (`.dye-row`).
- **Favorite fruit:** each dino hatches with one (`d.favorite`). Eating it gives
  `FAVORITE_FRUIT.STAMINA` extra Stamina sections, and the basket marks it with 💖.
- **One screen, no scrolling** (any window size, phones both ways): home
  is exactly the window's height (`.home-main`, `100dvh`), all garden: there's
  no top bar (gardens and dinos are picked from the menu trays; coins and 🛒
  Shop sit in the garden's top-left corner, `.stage-hud .wallet`; 🛒 without
  "Shop" on phones). Race and ring: on wide windows (≥ 1000
  px), and short ones (≤ 560 px tall), the course / tier tiles sit in a column
  on the left (`.race-main` holds the rest); racers (and the ring's dinos)
  shrink to fit the window (`fitScreen` / `fitRows`, `FIT.MIN_RACER` /
  `MIN_RING`, on resize and a ResizeObserver on `.game`); on small screens
  racers' cards drop the stat numbers and lane names sit at the lane's end.
  The shop shrinks its items on small screens.
- **Home screen layout:** the garden (`.home-main > .dino-stage`) fills the window, full width. Everything about
  the dinos lives inside the game: at the top (`.stage-hud`) just coins and
  Shop (the needs and Play / Paddle / Fly live in the dino card now; the old
  `#miniNeeds` row is hidden, `.hud-row[hidden]`). The dinos' name tabs
  (`#petTabs`, `buildTabs`) are in the 🦕 Dinos tray: tapping one picks that
  dino and zooms in on it with its card. In the garden, one tap on a dino just
  pets it (`petDino`, no zoom, doesn't change who's chosen); a double tap
  (`TOUCH.DOUBLE_TAP_MS`, `lastTap`) picks it and zooms in with its card
  (`focusDino`); ← / → go to the previous / next dino in the list (also
  zooming in; not while typing a name). The dino card
  (`#dinoCard`, `toggleCard`) opens whenever the camera zooms in on a dino
  (`zoomInOn`) and closes when it zooms out; its ✕ and Escape zoom out. It's laid out as a stat panel (`CARD`, `buildCard`, from the owner's
  drawn pieces in `UI_ART.card`: the card frame as a border-image, stat names,
  digits, "Lv", need icons and the bar fill color; everything measured in
  `--u`, a size unit sizeCard sets, so it all scales together). Up top the
  name (Gaegu, `--hand-font`, white with a gold outline; Chalkboard / Comic
  Sans offline) and the need icons (fill empties from the top, pulsing below
  `CARD.LOW_NEED`); then a row per stat (`.card-row`, teal):
  its drawn name, its grade letter (S magenta, A red, B orange, C yellow, D
  green, E blue; `.row-grade`), its value in the drawn digits (4 digits) on
  the right; under them "Lv" + level, the stat's bar (`.card-bar`, the drawn
  fill in a gold CSS frame, toward `STAT_MAX`) and 8 CSS exp boxes
  (`.exp-box`, pink, gold when maxed). It's a tall card (one column of
  stats), docked on the side of the garden away from the dino (`.side`,
  `.right`, chosen in `zoomInOn`; it swaps sides if the dino wanders under
  it, `cardOutOfTheWay`), clear of the menu buttons, at most
  `CARD.SIDE_SHARE` of the width; in gardens narrower than
  `CARD.BOTTOM_BELOW` (phones held upright) it sits along the bottom
  (`.bottom`, ≤ `SHEET_SHARE` of the height). It slides in and out
  (`toggleCard`, `.away` / `.leaving`, `CARD.SLIDE_MS`; `cardShowing()` is
  false while it slides away). The camera only drifts sideways (and up, for
  the bottom card) to put the dino in the open space, with a gentle zoom
  (`CAMERA.FOCUS_ZOOM`, 2.3), keeping the dino at the height it was on screen
  (`camera.anchor`). Along the card's bottom (`.card-foot`) the page tabs,
  then Play / Paddle / Fly on their own line. Coins and Shop hide while it's
  open (`#stage.card-open`). With the card open (docked on a side), a menu tray is a tall panel
  docked on the other side of the garden (`positionPop`, `.pop.docked`,
  `CARD.TRAY_W`; one column; only if it can be `TRAY_MIN_W` wide while
  leaving `TRAY_MIDDLE` open, else across the bottom), the garden isn't
  lifted, and the camera frames the dino in the middle between the two (zoomed to fit that space's height and width). Docks in windows down to ~700 px (`TRAY_MIN_W` 120, `TRAY_MIDDLE` 200). A
  dino at the garden's edge under the tray trots into the middle
  (`stepOutFromUnder`, using its drawn bounds, `spriteRect`). The open tray
  re-docks when the card opens, closes or swaps sides (`repositionOpenPop`).
  On phones a tray closes the bottom card. The picked dino has a gold ring around its feet
  (`.dino-walker.selected .dino-shadow`).
  Picking a dino up (carrying) zooms out, so no card then. Tabs along the
  bottom (`showCardPage`) flip to 🌱 About (personality, then ⭐ Talents:
  each stat's grade with its gain per level; `renderTalents`), Wearing,
  Friends & family and Name & home (rename / move / let go); those pages
  scroll inside the card. The card is see-through with a blur behind. When a dino trains, a small note pops up bottom left above
  the menu buttons with just the stats it trained (level + exp meter, latest
  glowing) for `EXP_TOAST.SHOW_FOR` (4 s): `trainStat` → `showExpToast`.
  The grass grows with the garden's
  height (`.garden-ground`), and `DEPTH.LIFT` (.3) lets dinos roam deep into it.
  Four menu buttons sit along the bottom of the garden (`.stage-menu`,
  `.art-btn`), drawn by the owner in `UI Draft.psd` and cut out by hand into
  `assets/ui/btn_{settings,food,race,ring}.png` plus `btn_open.png` (the white
  outline shown around the open one; all share one 300 x 192 canvas so
  it lines up). Left to right: 🦕 Dinos, 🍎 Food, 🏡 Gardens, ⚙️ Settings.
  Dinos and Gardens aren't drawn yet: they use the Ring and Race blobs with
  the words painted out (`btn_blank_blue.png`, `btn_blank_purple.png`) and
  the word written over them in the hand font (`.art-btn-word`); replace
  with drawn buttons when they come. btn_race / btn_ring aren't used now. Everything on the ground (dinos, eggs, trees, bushes, the
  pond, fallen fruit) stands on a raised floor so the buttons don't cover it:
  `updateFloor` sets `--floor` / `floorLift` (garden px) from the buttons'
  size and `DEPTH.MENU_COVERS`; dinos' rows start there. (With the garden
  drawing, the scenery is placed as drawn instead; see `assets/garden/`.)
  The menu buttons each open a short tray across the garden just above the
  buttons (`togglePop`, `positionPop`, `closePops`, `renderSideMenus`; on
  phones, along the bottom of the screen), and the garden slides up while it's
  open so the dinos stand above it (`setPopLift`, `camera.lift`,
  `CAMERA.POP_GAP` / `MAX_POP_LIFT`; the grass continues below the garden for
  this):
  🦕 Dinos (pick one), 🍎 Food (fruit basket + Quick feed), 🏡 Gardens
  (`#gardenSwitch`), ⚙️ Settings (volume, how-to-play hint, start over).
  Races and the Ring are in the 🏟️ Stadium: a round button (`#stadiumBtn`,
  a placeholder emoji for now) that appears on the right of the garden only
  while you carry a dino (`startCarry`; `overStadium` lights it up); drop the
  dino on it (`onDinoPointerUp`) and the Stadium tray opens for that dino
  (`openStadium`, `#stadiumPop`: the Beginner races and Jewel cups, and the
  Ring's four tiers; picking one opens that screen). `closePops` closes
  every tray in `#homeView`.
- **Trays** are kept slim: the 🍎 Food tray ("🍎 Feed <name>") shows only the
  fruit you have, as small tiles (`.fruit-tile`: the drawn fruit, `fruitPic`,
  with the count on a badge, ✨ for huge, 💖 for the favorite) that wrap
  onto more rows instead of scrolling. Two rows (`.basket-row`): the
  everyday fruit (and heart fruit), then the huge ones on their own row
  (`.huge-row`), on gold tiles with the fruit drawn too big for
  the tile (poking out over the top) and a gold count (`.fruit-tile.huge`). It's a grid
  (`#foodPop`: the title with Quick feed under it, the fruit taking the rest
  of the width; phones: fruit full width, Quick feed below), because as a
  flex row the fruit could get squeezed into one column. An empty basket
  says so. The Gardens tray
  closes once you pick one. Calm motion: back from a race, the ring or the
  shop the view is set at once (`settleCamera`, no slide); the message line
  under the garden is a fixed two lines (`.home-main > .status`); the
  empty-garden note floats over the garden (`.empty-garden`).
- **Napping is automatic** at Rest <= `SLEEPY_AT` (20). There is no Sleep button;
  waking a dino early costs Affection.
- **Touch** (`TOUCH`, pointer events on `.dino-hitbox`): tap a dino to pet
  it, double-tap to zoom in on it (`focusDino`); press and hold for a long pet (the hand stays on the spot and pats,
  Affection each `PET_EVERY`); press and drag to carry it (`d.carried`, which
  `isBusy` respects; the camera holds still meanwhile). Letting go sets it
  down on the row under the drop (`setDown`); over the pond it paddles.
  Fruit can be dragged (`draggableFruit`, a `.fruit-ghost` follows the
  pointer) from the Food tray or off the grass onto any dino (`dinoAt`).
  A drag suppresses the click that follows it (`dataset.dragged`). Moving
  and letting go are listened for on the whole page (not the dragged
  element), so a drag always ends even if the element vanished or pointer
  capture failed; a fallen fruit being held (`.lifted`) isn't grazed or
  rolled into the basket until it's let go.
- **Care actions:** tap a dino to pet it (`petDino`; there's no Pet button),
  Feed (from the fruit basket: the dino eats it in 4 bites, `eatSlowly`/`EATING`,
  with each fruit's `stamina` exp handed out along the way), Play, Fly
  (practice), Race, Ring. Tapping a tree sends the selected dino to bash it
  (Power); bushes are foraged. Fruit ripens (`FRUIT_GROWTH`, `item.growth`
  per spot: null empty, 0–1 growing, 1 ripe; `growFruit`, `growingLook`
  draws growing fruit smaller and greener; `item.fruitCount` = ripe ones):
  a picked spot buds after ~45 s and ripens over 150 s, also while away.
  Only ripe fruit falls or is foraged; bashing an unripe tree gives 1 Power
  exp. Knocked-down fruit (and berries a ransacking dino doesn't eat) lies on
  the grass (`groundFruit`, `FALLEN`): the basher eats one if Fullness <
  `EAT_BELOW`, peckish dinos wander over to eat it (`startGrazing`), a tap
  puts it in the basket, and after `LIE_FOR` it rolls into the basket (also
  when leaving the garden or the game: `gatherGroundFruit`). Saved as
  `fruitGrowth`. Hungry dinos raid on their own: bash a tree
  (`startBash`, hungry) or, about 40% of the time (playful dinos more),
  ransack a berry bush (`startRansack`, `FORAGE.RANSACK_*`), eating berries
  until Fullness 50 and sending the rest to the basket.
- **Depth** (`DEPTH`): dinos have `d.x` (px from the middle) and `d.y` (0 front –
  1 back); `placeAt(d, x, ms, y)` and `walkTo(d, x, { y })` move in both. Farther
  dinos sit higher, shrink a little and draw behind. Anything where dinos meet
  walks them to the same row. Bonks only happen within `DEPTH.ROW`.
- **Camera** (`CAMERA`, `camera`): everything in the garden lives in
  `#world` (`stageEl`) inside the bordered `#stage` (`stageFrameEl`). The
  world is always `CAMERA.WORLD_W` (1600) px wide and the garden drawing's
  shape (`worldSize`: as tall as the drawing plus `SCENE.RAISE`; CSS
  `--world-w` / `--world-h`), and the camera always fills the window with it
  (`fitZoom`, like CSS "cover"; `--zoom-out`): a wide window shows its whole
  width (a little sky cut off the top, which you can pan up to), a tall one
  (phones, a narrow preview) its whole height and you drag sideways. The
  garden fills the window's height at every width now. So dinos, scenery,
  fruit, eggs and toys keep the same sizes relative to each other on every
  screen (the old phone-only smaller `--pet-w` is gone). Zooms are relative:
  the usual view is `CAMERA.VIEW` × the whole-garden zoom (1: all of it;
  `viewZoom`), zoomed in a dino is `ZOOM_IN` of the window's height but at
  most `ZOOM_IN_WIDE` of its width (`dinoHeight`). With the card open the
  dino is framed beside it, or under it when there isn't room beside it
  (tall, narrow windows). The usual view starts
  at `START_Y` (1 = bottom-aligned, so the dinos' ground is just above the
  menu buttons; `floorLift` is figured at `VIEW`), and you look around it
  (`camera.free`, `freeView`, kept inside the garden by `clampFree` /
  `cameraBounds`): mouse hovering near an edge pans that way (`EDGE`,
  `EDGE_SPEED`, after `EDGE_DELAY`), and dragging the garden (mouse or
  finger; not on dinos, toys, fruit, eggs or UI, `notForPanning`) moves it
  and lets it glide on (`GLIDE`; "Looking around (panning)" in the script;
  the click after a drag is skipped). Panning while zoomed in lets go of
  the dino (`letGoOfFocus`, the card closes). Zooming out keeps looking
  at the same spot. Double-tapping a dino (`focusDino`) zooms in
  and follows it (`zoomInOn`), framed in the open space between the top
  panel and the menu buttons (and beside the dino card when it's open;
  `cameraTarget`, `CAMERA.HEAD_ROOM` / `BELOW`); a cartoon hand pats where
  you tapped (`patHand`: the owner's hand, `UI_ART.hand`; `PAT_HAND` is the
  old stand-in), and the pointer is that hand over a dino. Tapping empty grass, the card's ✕ or
  Escape zooms back out (`zoomOut`; there's no zoom-out button), and switching gardens resets it. While zoomed in, other
  dinos and eggs fade the nearer they are to the middle of the view
  (`fadeAroundFocus`, `CAMERA.FADE_MIN` / `FADE_REACH`); one standing in
  front of the focused dino and overlapping its drawing (`spriteRect`, the
  sprite's drawn bounds) fades out completely, ramping in with the overlap
  (`OVERLAP_FADE` px) and with how far in front it is (`FRONT_FADE`). The selected dino is always drawn
  on top of the others (`setDepthOrder`, `DEPTH.SELECTED_ON_TOP`). Garden positions are
  all in world px; anything measured with getBoundingClientRect must be
  divided by `camera.zoom` (see `fruitSpotOnStage`).
- **Pond** (`POND`): in the middle toward the back of each garden. 🌊 Paddle
  (`paddle`) builds Swim + Stamina; walks never cross it: `walkTo` goes
  around the front (`pathAroundPond`, `pondZone`, `PATHS`, `POND.FRONT`), and
  only paddling walks (`wade: true`) go into the water; dinos also take dips on their own (a little
  Swim). Wandering avoids it (`inPond`). The swim race is a third race event
  (`SWIM_RIVALS`: Marina, Puddles, Tadpole).
- **Sounds** (`SFX`, `sfx(name)`): made with Web Audio, no files. Muted from
  ⚙️ Settings (localStorage).
- **Idle life and scenarios:** `IDLE`, `SCENARIOS` (follow, chase, airChase,
  wrestle, hopWatch, bump, race). Flying around (`FLYING`, `canFly`: grown
  wings, Fly ≥ `MIN_FLY` 45, or `fixedWings`): now and then (brave/playful
  more) a dino takes off (`flyAround`, `takeOff`/`landDino`: the `.dino` is
  lifted with CSS `translate` and bobs, its shadow shrinks;
  its run pose with wings flapping, `flyUp`/`flyDown`), loops around in straight swoops that may cross the
  pond (`flyLeg`, `skySpot`; landings avoid it), and lands; a little Fly exp.
  airChase is chase in the air for two fliers. wrestle (`WRESTLE`): two
  grown dinos with Power ≥ 60 who get along shove back and forth, then flop
  over; Power + Stamina exp each and friendship, no sulking. Scenarios are async scripts using `ctx.walk` / `ctx.wait` / `ctx.say`
  so they can be cancelled cleanly. `startTrip` is an affinity-driven event.
- **Affinity** between the two dinos (`AFFINITY`, −100 to 100) unlocks help-when-fallen and
  fruit sharing (`SHARING`): after a tree bash, a dino may carry a fruit to a
  hungry Good friend (shy dinos: Best friends only), with extra affinity if it's
  the friend's favorite; the friend eats it bite by bite with the fruit in
  front of it (`eatBites`, the same bites as eating from the basket, usable
  inside any script). Every way a dino eats uses it: the basket, a shared
  fruit, grazing fruit off the grass, the fruit a hungry basher eats
  (`quiet`: the bash message stays, the exp is added to it), and berries
  while ransacking (`FORAGE.RANSACK_BITES` quick bites each). There's no
  instant eating any more. Scripts can pull a dino in partway with `joinScript`.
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
  with the Emerald Cup's stages (`CUPS.TRI_LENGTH`: 1,000–2,500 m; `raceLength`).
  Each racer switches speed, look and stride per leg (`enterLeg`). Rivals
  `TRI_RIVALS`. It gives Run, Swim and Fly exp. The race loop never steps
  backward in time and ends the race (re-enabling Back) if anything throws.
  Boosting is hold-to-boost: hold Space or the 💨 button; the
  stamina bar (seconds of boost, from Stamina vs Run: `HOLD_SECONDS`) drains
  while held (`DRAIN_SPEED`, 5% slower than real time) and refills otherwise,
  a little faster than it empties (`REFILL_VS_DRAIN` 1.1; on trial, was a
  fixed ~9.9 s for a full bar); emptying it leaves the
  dino winded (`WINDED_SPEED`) until it's full again. No passive tiredness.
  Rivals boost by style (`RACE.AI`, `rivalWantsBoost`). A boosting racer (`.racer.boosting`)
  glows, leans forward (`BOOST_FX.LEAN_DEG`, half in the water) and trails
  speed lines (CSS stand-ins in `.racer::after`; a drawing can replace them,
  `BOOST_FX.LINES_ART` → `--speed-art`). The old 💨 puff is gone (the boost
  button keeps its 💨). Races give exp in
  their stat plus Stamina; Play and Fly practice give Stamina exp too, so it
  keeps up with Run. There's no difficulty setting: the course you pick sets
  the rivals' scale (`currentScale`, about 20 × scale; `rivalRaceStats`,
  `rivalRingStat` keep their styles). See **Cups & belts**.
  On the race and ring screens the controls are inside the game box, on top
  (`.race-box`, `.race-hud`): Start/Race again, Hold to boost (its fill is
  your stamina bar; Power nap in the ring) and Back home, with the result
  message under them; nothing needs scrolling to. A stamina wheel riding
  next to your racer also exists, switched off (`RACE.STAMINA_WHEEL`).
  Balance changes were checked with quick simulations of win rates (rivals
  about a third each against each other; equal stats boosting sensibly ~25%;
  holding the button the whole race or never boosting loses).
- **Toys** (`TOYS`, `toys`, `setupToys` from `bringOutDinos`): unlocked in
  every garden the first time anyone wins a Jewel cup (`TOYS[].unlock`:
  ball ← Ruby Cup "sprint", trampoline ← Sapphire Cup "sky"; checked against
  `firstClears`, `toyUnlockNote` from `raceWon`; test with `&toys=all` on a
  `?colors=` address). Each is drawn in a dino-sized `.toy` box where it sits
  in the dino art (`placeToy`, like `placeAt`); the ball (`onGround`) sits on
  the ground (`TOYS.GROUND`; `scale`: the ball is drawn 5% bigger than in its PSD). Bouncy ball (`BALL`): rolls and hops
  (`ballStep`, its own animation loop), slowing down, bouncing off the
  garden's sides, the front/back of the lawn and the pond (`WALL_KEEP`).
  Tap it to launch it away from your tap (`kickBallFrom`; a tap on it wins
  over a dino drawn on top). Press and hold (`BALL.HOLD_MS`) or press and
  move (`DRAG_PX`) to pick it up (`grabBall`, `pickUpBall`, `.toy-ball.held`):
  it follows the pointer, held `CARRY_Z` above the row under it
  (`carryBall`, `gardenPoint`); letting go throws it with the last ~0.1 s of
  the pointer's speed (`throwBall`: sideways, flicking up = toward the back
  and up in an arc, `THROW_KEEP` / `THROW_MAX` / `THROW_DEPTH` / `THROW_UP`;
  held still = it just drops), and the nearest free dino likely chases it
  (`throwNotice`, `THROW_NOTICE`). Dinos can't bop it out of your hand. Rolling, it may be noticed by a nearby dino
  (`noticeBall`, playful more) who chases it (`chaseBall`: short legs
  toward where it's going, a nose-bop `kickBall`, maybe again;
  `MISS_CHANCE`: misses, stares, wanders off); playful dinos also go bop it
  when it's resting; a little Run exp. Trampoline (`TRAMPOLINE`): a dino
  (playful more; `startTrampoline`, or tap it to send your chosen dino)
  climbs onto the mat (`matLift`, `MAT_Y`; press and drag the trampoline to move it anywhere on the lawn but the pond, not while someone's on it: `grabToy`; saved per garden as `toySpots`, x as a share of the garden's width), maybe with a playful friend
  (`TWO_CHANCE`); they take turns bouncing (`bounce`: `.dino` lifted with
  CSS `translate`; winged dinos flap with flyUp/flyDown at the top; Power ≥
  `WOBBLE_POWER` wobbles it, else the mat squashes). Two excited dinos may
  bounce at once and bump (`BUMP_CHANCE`), ending it with a giggle. Shy dinos
  sniff it first and may skip it (`SHY_CHECK`, `SHY_SKIP`). Stamina exp (and
  Fly for winged dinos), friendship for pairs.
- **Cups & belts** (`CUPS`). Progress is per dino
  (`d.cups` via `progressOf`: Beginner wins, Jewel stages won, Ring tiers
  cleared; saved with the dino; older saves rebuild it from its emblems,
  `progressFromEmblems`), so every dino climbs from Beginner, a reborn one
  too. Opening the race or ring keeps to the dino's unlocks (`fitCourse`,
  `fitTier`). `firstClears` (saved) remembers cups and tiers anyone has ever
  cleared: the rare prize egg is only for the first time; the coin bonuses
  are per dino. Course tiles (`fillRaceTiles`, `fillRingTiles`, showing the
  chosen dino's progress) in the race and ring screens and their trays.
  Races: a 🌱 Beginner race per event (`BEGINNER_SCALE`, rivals ~9, and they're
  all nub-winged blobs, `BEGINNER_RIVAL`, keeping their names, colors and styles,
  as are the ring's Beginner tier opponents; at the top level, a cup's last
  stage (`TOP_STAGE`) and the ring's last tier, rivals are the event's own
  type (fliers with their full wings, the others small wings), `TOP_RIVALS`: run dinos (Ruby), flynos (Sapphire), one
  of each run dino / flyno / triceratops (Emerald), triceratops (Super tier);
  swim keeps its usual rivals until there's a swim type; open from
  the start; first win +`BEGINNER_BONUS` coins and opens that event's Jewel
  cup) and the 💎 Jewel cups (`JEWELS`: Ruby/Sapphire/Pearl/Emerald,
  placeholder names; 5 stages, `STAGES` scales → rivals ~20/60/140/320/700).
  1st place wins a stage and opens the next (`raceWon`; the big button
  becomes "On to stage N", `raceNext`); stage buttons under the title
  (`#stageRow`) replay won stages. Ring: four tiers (`TIERS`, each five bout
  scales; Beginner ~8→17 … Super ~280→700) of five bouts in a row against
  `RING_LINEUP` (Bramble last). Lose once and the run ends; between bouts
  your dino's stamina carries over, refilled by `BOUT_REFILL` (`ringRun`,
  `applyCarry`, `afterBout`, `loadTier`; `ringNext` drives the big button).
  Clearing a tier opens the next. Winning a Beginner race, a cup or a tier
  gives that dino an emblem (`awardEmblem`, `EMBLEMS`, `d.emblems`, shown on
  the 🌱 About page); a cup or tier also pays `CLEAR_BONUS` × a win's coins
  (the first time that dino clears it) and, the first time ever, a rare mixed-color egg (`prizeEgg`: this
  garden, another with room, or its price in coins). Coins per win:
  `COINS_PER_SCALE` × √scale.
- **Bonk Ring** (🤼 Ring button, `RING`): a one-on-one pushing match against
  a rival (their `power`, `whenTired`, `ringStyle` in `RIVALS` / `SWIM_RIVALS`). Clashes
  push the meeting point toward an edge (capped per clash, with momentum for
  clash streaks); a dino at the edge teeters and is out only if pushed again.
  Out of stamina your dino pushes on softly. The 💤 Power nap (button, or
  Space; shown during bouts) is a button masher (`napTap`):
  a tap curls your dino up at the next clash, then each tap or Space adds
  `RING.MASH_REFILL` of its stamina (at most `MASH_PER_CLASH` per clash;
  `f.mashed`). It naps on while you mashed during the last clash and wakes
  at the next once you stop or it's full. The button's fill is its stamina
  (`--bar`). Rivals still nap `NAP_CLASHES`, refilling `NAP_REFILL` each.
  Rivals nap or push on by habit (`whenTired`). Earns Power and
  Stamina exp. Tuned with bout simulations (napping and pushing on come out
  about even; close bouts last ~10 clashes). Home
  life pauses whenever `homeView` is hidden (race or ring).
- **Breeding** (`BREED`): grown dinos have an invisible `mate` (0–100) that
  fills over ~2 h; a heart fruit (`FRUITS.heart`, special: the Feed button
  skips it; you start with 1) fills it and is shared with the nearest
  compatible partner. Two grown, non-family dinos who are at least Friends
  with full Mate court and lay an egg (`eggs`; tap an egg to rock it:
  `rockEgg`, `EGG_ROCK`: each rock hatches it `SOONER_S` sooner, up to
  `MAX_SOONER` of its time (12 s and .95: ~10 rocks and it hatches seconds later), and gives the baby +`AFFECTION`, up to
  `MAX_AFFECTION`; saved as the egg's `rocks` / `sooner`), which hatches after 2 min
  into a baby blob (`d.baby`, `d.size` 0.6 → 1 over 60 min; food helps,
  every point of Fullness eaten, bite by bite, moves growing up
  `BREED.FEED_SECONDS` sooner (an apple ~20 s), or for a grown dino adds that
  much time's worth of Mate; `feedTime` from `eatBites`) in a color mixed
  from both parents (`mixColors`, OKLab hue/chroma blend, registered in
  `COLORS` as `mix-<hex>` and saved under `customColors`). Babies take each
  grade from a parent, with a 1/6 chance (`MUTATION_CHANCE`) of a grade
  neither parent has, and some personality. Up to 6 dinos per garden
  (`BREED.MAX_DINOS`; eggs count). Anything that
  needs "the other dino" uses `otherPet(d, filter)` (the nearest one).
- **Gardens** (`GARDENS`, `gardens`, `currentGarden`): four gardens (Meadow,
  Orchard, Hilltop, Frostfield; add one by adding a line to `GARDENS`;
  `tint` gives one a color filter on its scenery until it has its own art,
  e.g. Frostfield's frost: `#stage[data-tint="frost"]` rules, applied per
  piece of scenery so depth sorting still works), each with its own dinos and eggs (6 max); `pets` and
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
  blob into a triceratops, mostly Fly into a flyno, mostly Run into the run
  dino, mostly Swim into the swim dino (`EVOLVE.INTO`). Stamina is a background stat
  (`EVOLVE.BACKGROUND`): set aside when picking, unless the others are even.
  Growing up raises the grade of the stat trained most a step, even with no
  evolution for it yet; if nothing stood out,
  the species' specialty (`EVOLVE.GRADE_BONUS`: blob → Stamina).
  Other evolutions go in `INTO` later.
- **Evolving in a cocoon:** a growing-up baby that evolves curls up in a 💙
  blue cocoon for `LIFE.COCOON_SECONDS` (`cocoon`, `openCocoon`; its new
  species is saved right away and shown when it opens). Growing up without
  evolving is still instant.
- **Life** (`LIFE`, `BOND`): dinos age only while the game
  is open and their garden shown (`lifeTick` from the needs tick; `d.ageMin`,
  `LIFE.YEAR_MINUTES` = 3 h; `?years=fast` makes a year a minute for testing).
  Birthdays (`startBirthday`, `d.birthdays`): the dino and up to 3 Good
  friends gather, wear party hats (`d.partyHat`, through `wornAccessories`),
  share a cake (`showCake`; `UI_ART.cake` if drawn, else an emoji) and get
  closer. Bond (`d.bond`, hidden, 0–100) grows with care (`BOND.EVENTS`, via
  `experience()`, at most `PER_HOUR`) and slips when a need is very low; it
  sets the lifespan (`lifespanYears`: 4 → 8 years). Grown dinos also grow a little with
  age (`AGE_GROWTH`: +3% a year, up to +12% at 4 years; `ageGrowth` in
  `applySize`, refreshed each `lifeTick`). The last fifth of life
  shows age (`d.elderly`: slower walks, sleepier, card says "getting on in
  years", the odd sigh). At the end (`endOfLife`): 💗 pink cocoon and reborn
  if Bond ≥ `REBORN_BOND` and a Good friend (or ⚙️ Settings "Passing on" is
  off, `passingOn`, saved; or it's the last dino anywhere) → an egg
  (`egg.reborn`, the dino's saved data; glows pink) that hatches as the same
  dino (`hatchReborn`, `rebornDino`: same id, name, color, accessories,
  emblems, family, personality, grades, favorite; `REBORN_STATS` of its stats,
  some Bond, `d.lives` + 1). Otherwise 🩶 gray cocoon: it passes on and a 🌸
  flower marks the spot (`memorials` per garden, saved; tap for a note).
  Gardens can't be switched, nor a cocooned dino moved, raced or let go,
  until its cocoon opens. The card's top pill shows age (or growing up, or
  the cocoon) and the life number.
- **Dino tools** (row under the friendship meters): rename, move to another
  garden, let go (two taps; never the last dino), and a 👪 family line
  (parents, siblings, babies; `d.parentNames` remembers parents who left).
- **Accessories** (`ACCESSORIES`, `wardrobe`, `d.accessories`): bandana
  and scarf (neck), aviator goggles and cool specs (face: their own slot, so
  they go with a hat and a scarf; as drawn only, 200 / 225 coins), party
  hat, antennae and earmuffs (head). The scarf
  (green stripes, white snowflakes) and earmuffs (green plaid, pale green
  muffs) are drawn forest green (`drawnAs`), 11 recolors, 175 coins each;
  drawn for every dino in Accessories_Testing.psd. A dino wears one per slot
  (`d.accessories.neck` / `.face` / `.head`), drawn on top of each pose in `drawPose`
  (neck, then face, then head; cached per combination in `layeredLook`). Items: a kind as
  drawn ("bandana" = Bramble's gold; "party_hat" = red stripes, filling the
  red box; "antennae") or recolored "kind:color" (`accessoryLayer`, the dino
  recolor with `ACCESSORY_TINT`: only the near-black outline is kept, so dark stripes and plaid recolor too; `colors` lists each kind's). Bramble's bandana is won once by
  winning a Jewel cup race Bramble runs in (not Beginner) or a Ring bout
  against him (`bandanaPrize`;
  it goes on the winner's neck if bare); everything else is sold in the
  shop's 🧣 Accessories tab (`shopTab`, `renderAccessoryShop`):
  `ACCESSORY_SHOP_SLOTS` (5) accessories you don't own yet, each a kind in
  one color (`shopAccessories`), swapped for a new pick at each restock, on
  the same timer as the eggs (shown on both tabs); each kind's `price`.
  The 🥚 Eggs & treats tab has the heart fruit, dye fruit and eggs. Any dino it fits can wear anything owned: "🧣
  Wearing" in the dino card has a tab per kind (`wearTab`), the item drawn
  big in the worn color (`menuArt`: the owner's bandana menu drawing, or the
  item cropped from a dino's art), and the owner's hand-drawn grid of 12
  boxes (`accessory_color_grid*.psd` → assets/accessories/menu,
  `window.ACCESSORY_MENU`; read row by row) filling in per owned version in
  `accessoryItems` order; antennae (one version) get a single button. Tap
  to wear, tap again to take off, locked boxes give a hint (`renderWear`,
  `wearHint`, `wearAccessory`). Saved as `wardrobe` and per dino (old
  single `accessory` saves become the neck slot).
- **Coins & shop** (`COINS`, `SHOP`): races and bouts pay coins by the course
  (`CUPS.COINS_PER_SCALE`) and placing. The 🛒 Shop (its own view, like races) always sells heart
  fruit (300) and 3 eggs, restocked every 5–6 min. Eggs are priced by rarity
  (`EGG_RARITY`, `eggRarity`, `eggPrice`): common
  colors 250, uncommon 400, rare (black, white) 600, a rare mix 800
  (`SHOP.RARE_MIX_CHANCE` 1/5); rarer colors turn up less often (`weight`);
  two-tone (`SHOP.TWO_TONE_CHANCE` 1/8) adds 500. Bought eggs hatch like bred
  ones, with no parents.
- **Saving:** `saveGame` / `loadSave` every 5 s and on leave. Old saves missing
  newer fields get defaults (e.g. a freshly hatched personality).

## Working with the owner

- They ask for one feature at a time and test in the browser. Keep changes
  focused, keep tuning numbers in the named settings objects with short comments,
  and explain what changed in plain language (they're an artist, not a programmer).
- They test the 3D game on their devices through the test server (see
  "Testing: the web test server"), which rebuilds by itself after every
  change. Before handing back, check the live build number went up with no
  red note (`/__dev/version` or `/status`), and look at it in a browser
  (also at phone width) when the change is visible.
- Don't publish or update the claude.ai artifact unless they ask.
- Snapshots and publishing: see "Git: snapshots and publishing" below.

## Git: snapshots and publishing

The repo is public on GitHub (`origin`, Dynogarden/Dyno-Garden), so treat
everything in a commit as public: no emails, private links, home network
addresses, keys, or other people's material, in files or in messages.

- **Work on `dev`.** Stay on it; never commit straight to `main`. The test
  server builds whatever is in the folder, so the owner always tests dev.
- **"Take a snapshot"** = commit to `dev`, check for leaks, push `dev`:
  1. Commit everything (look over new files first).
  2. `git fetch origin`, then `python tools/check_leaks.py`: scans every commit
     GitHub doesn't have yet, each on its own (something added and later
     removed would still be public). Also read through
     `git log -p origin/dev..dev` for private things a script can't recognize.
  3. Only if both are clean: `git push -u origin dev`. If something turns up,
     don't push: fix the commits themselves (a later commit that removes it
     isn't enough) and tell the owner.
- **"Publish"** = merge `dev` into `main`, which puts the game online:
  1. Everything meant to go out is in a snapshot, and the test server's build is clean.
  2. `git fetch origin`, `python tools/check_leaks.py`, push `dev`.
  3. `git fetch . dev:main` (moves main up to dev without touching the
     folder; if it refuses, main has something dev doesn't: merge main into
     dev first), then `git push origin main`.
  4. Check that the "Publish the game" run on GitHub finishes.
- Snapshot and publish only when they say to. Suggest a snapshot after a
  feature they've tested and liked, after an art import, and before a big or
  risky change. ("Publish" never means the claude.ai artifact.)
- **Leak check** (`tools/check_leaks.py`): `--all` scans the whole history;
  `--install` (once per computer) makes git run it before every push. Private
  words to look for go in `.git/private_words.txt`, which git never uploads;
  never write them in the repo.
- **The published game:** `.github/workflows/publish.yml` builds `main` with
  GitHub Actions and puts it on GitHub Pages
  (https://dynogarden.github.io/Dyno-Garden/), on every push to `main` or by
  hand (Actions → "Publish the game" → Run workflow). It imports a fresh copy,
  runs the script check, exports a release build and adds `godot/web_shell/`,
  like the test server but without its dev extras (build number, auto-reload),
  and packs it smaller with `tools/squeeze/` (which knows Godot 4.8's pack format; check it when Godot is updated).
  A build with mistakes doesn't go out. Pages must be set to "GitHub Actions"
  once (Settings → Pages). When Godot is updated, change the version and
  checksums at the top of that file. Saves are per web address, so the
  published game has its own.

## Open threads

- "How to play" clips: they show older looks (dinos without toes, old lanterns and
  race props). The owner wants them re-recorded once, after all the visual and
  gameplay changes are done, not after each one (`tools/make_howto.py`).
- Sleeping bandanas and scarves are cut from the dino's own skin (README "Asleep,
  dinos wear a second version"; `tools/bake_naps.gd`: rerun after changing a dino's body
  or curl; drafts in `concepts/sleepy_scarves/`). Clothes with
  collars (sweater, vest, jacket, raincoat, island shirt, overalls, cape) are pinned to
  the skin asleep: README "Clothes asleep", make_models.py `PINNED` / `pin_clothes`
  (first draft: `concepts/sleeping_collars/`). The swim ring keeps its shape
  whole, the tutu sits at the waist (outfits.py `TUTU`), and both rest on the grass
  instead of going into it (`rest_on_ground`): keep new low-hanging outfits clear of it too.
- The hole gag (README "The hole, and Dino Storage"): a hole in every garden you
  can drop dinos into; after three, a peek finds them fine in an enormous
  cardboard box, which opens Dino Storage (it used to be called the Dino Box).
  It's a dark parking garage inside that box, in the reveal too (`scripts/garage.gd`,
  `Tune.GARAGE`; README "The hole, and Dino Storage"; test `--garage=7`).
- The bronto who lifts dinos out of Dino Storage (the owner's idea; README "The
  hole, and Dino Storage", `scripts/lift.gd`, `bronto.gd`, `Tune.LIFT`,
  `tools/make_bronto.py`; test `--garage=5 --lift[=short]`). Only ever a big head
  and a ridiculously long neck: never show his body. He always comes up the
  very middle of the hole, and no grass grows over it. First drafts:
  `concepts/bronto_lift/`.
- Faces and starting eggs (README "Faces, and the two starting eggs",
  `scripts/dino_face.gd`, `Tune.FACES`, `tools/make_faces.py`: rerun after
  changing a dino's head). The owner's rules: short mouths, never wide ones; special
  eyes built on the standard slim eye, never wider (`concepts/standard_eyes/`); and
  a dino with no strong leaning keeps the plain round-eyed, mouthless face.
- Personality (README "Personality", `scripts/nature.gd`, `Tune.NATURE`): raising
  shapes it, babies take after their parents, and each trait has habits, moments
  with others, a way of greeting you and race poses. Use `lean` / `manner` for new
  things; add what new activities do to `NATURE.FROM` and call `Game.live`. Nothing
  in it mentions the hole.
- Share codes (README "Racing friends' dinos", `scripts/dino_code.gd`,
  `visitors.gd`): a dino sent as a link, raced at the Stadium; no server. Never
  change the order of what's in a code, and never trust one. Friends' dinos
  can't visit the garden yet; an online service hasn't been started: ask first.
- Relay races, saved for the online part (the owner's idea; don't build yet): pick
  four dinos and each runs a quarter of the race; online, people team up, bringing
  dinos of their own, to race other teams. The four areas of raceway island already
  split a course into quarters, with a turntable between them for the handover.
- New rivals, drafted in `concepts/fly_power_rivals/`: **Holly** (top Power rival) and
  **Edelweiss** (top Fly rival; a flyno in its Fly evolution, the owner's idea) are in the game. Keep Holly's head calm (the owner's
  wish): candy cane horns with just a few stripes and one sprig of holly, no teacup, no
  berries on the horns, no eyebrows, subtle lashes joined to the eye, a soft v mouth.
- Bramble wears the owner's two picks, and should stay this subtle: a plaster on one horn
  (`horn_plaster`) and a mended patch on his own bandana (`bandana_mend`,
  `mended_bandana` in `Tune.ACCESSORIES`: only he has it). Six drafts are in the same folder.
- More rivals saved for later, both liked: **Briar** (Power: Bramble's big, glamorous sister, a
  gold bandana under her champion's belt) and **Dandelion** (Fly: a scatterbrained
  mail carrier who goes from golden flower to white fluff to one big sneeze).
- Wings only ever turn through `Gait.wing` (README "How wings turn"): it keeps them out of the head and each other.
- Dinos left alone train all four stats about evenly (README "Keeping fit by themselves", `Dino.exercise`,
  `Tune.EXERCISE`): the owner noticed they were always off swimming. Keep it even when adding things they train at by themselves.
- Floating (README "Floating", `Dino.float_about`, `Tune.FLOAT`): the owner wanted swim time
  that's just for relaxing, so it must never give exp, and only ever as the dinos' own idea (no button on the card). The ponds were made bigger so several dinos fit; after
  changing a pond, use `--keep-scenery` (README) or moved flowers and stones in saves get mixed up.
- Fetch and cat-like play (README "Fetch, "what now?" and pounces",
  `scripts/play.gd`, `Tune.POUNCE`): the owner wants more cat-inspired
  behaviors; use `_crouch_goal` / `leap` for them.
- Speed (README "A small download, a quick start and light menus" and "Keeping the
  garden smooth on phones": set shape keys with `Look.shape`, draw icons with a `Pen`,
  rerun `tools/bake_small.gd` after changing a garden's scenery): new scripts that
  use Tune a lot start with `const Tune := preload("res://scripts/tune.gd")`;
  anything a menu sets every frame goes through `Ui.px` / `Ui.ink`; models import
  without shadow copies. In browsers a loading screen (README "The loading screen",
  `scripts/loading.gd`, `web_shell/loading.js`; the owner likes having one) covers the opening
  and first trips: use `Loading.over` for anything new that makes the game stop, and put looks
  that show up right after opening in `garden._firsts`. Trips to the Stadium and races ("Going to the Stadium, races
  and the Colosseum"): new looks there go in `WarmUp._looks`, and whatever a race changes
  on raceway island is put back in `Raceway.put_away`. Fewer things casting real shadows
  was tried and isn't worth it: little to gain, and without any the light changes.
- Rivals show themselves in front of the Stadium when their race is picked or
  pointed at; locked ones only as a shadow (README "Rivals at the Stadium").
- The grown blob is draft A, "Big kid", of `concepts/blob_growing_up/` (README "The
  grown blob, and toes"), since given a slightly bigger head and a smaller, less lanky
  body: I in `concepts/blob_first_design/`. Its first design, and
  drafts closer to it (E, F, G), are in that folder too. The same folder has a tidied baby the owner hasn't decided
  on: today's baby stays until they do.
- The triceratops's wings grow less with Fly than the others' (`Tune.SPECIES` "wings_to"):
  the owner wants them clear of the frill.
- Flyno is built on Riff now (README "Flyno"; the owner's pick, "swoops", with wings like his but smaller; Riff keeps
  his big ones). Keep its height about as it is: the owner found the "Little dragon" drafts in
  `concepts/flyno_dragon/` (longer legs, tucked waist) too tall.
- Second evolutions (README "Second evolutions", `scripts/evolved.gd`, `Tune.LEANING`,
  `tools/trike_evolutions.py`): a triceratops leans toward Swim, Fly, Run or Power, or a mix, as far as
  its training since it evolved and its age say (`DinoData.align`, `leaning`). The looks are the approved draft,
  `concepts/trike_evolutions_dynamic/`. The owner calls Fly and Run perfect: don't change those two. Their
  rules: always keep its frill, horns and tail; Power's scales are the main color with accent tips. Whatever is
  added to a triceratops (clothes, dragon parts) has to follow the four shape keys: rebuild as the README says.
  Test `--lean=run:1 --focus=0`.
- The grown blob has second evolutions too (`tools/blob_evolutions.py`; the owner's picks are in
  `concepts/blob_evolutions/8_final_four.png`): Swim a spinosaur's sail with an axolotl's gills, Fly a pteranodon, Run a
  parasaurolophus whose ringed crest curls down behind its head (so players can't mix it up with Fly's), Power an
  ankylosaur (the owner's favorite: keep it as it is). Dinosaurs, not other animals, and easy to tell apart: the owner's rules for
  the next dinos' too. All keep the round mouthless face and petal wings. Clothes and dragon parts follow all four:
  rebuild as the README says. Test `--evolving=blob --lean=run:1 --focus=0`.
- The flyno has second evolutions too (`tools/flyno_evolutions.py`; the owner's picks are in
  `concepts/flyno_evolutions/12_final_four.png`), all with the feathered wings: Swim the sea dragon
  (whiskers stay, no fins on its tail), Fly the sky dragon without horns (dragonfruit gives those), Run the feathered one, Power the
  shaggy mane plus ridge plates. Each has its own chest mane: Swim fins opened out like an umbrella (body color,
  a middle one, then pale), Fly a collar of cloud, Run frills of two colors that melt into each other (the owner's pick: not one long fade). Power has no pale patch on its
  chest (the owner's wish: it stuck out between the feathers). The earlier sets (6: feathered, 7: dragons) are kept there too.
  Clothes tuck the manes in instead of putting them away (the owner's idea; README "Manes and clothes", `tools/tuck_manes.py`; the plain Flyno's chest too).
  Test `--evolving=flyno --lean=swim:1 --focus=0`; asleep, half-grown (.2, .45) and dressed too after changing a mane.
- The swim dino has second evolutions too (`tools/swim_evolutions.py`; the owner's picks are in
  `concepts/swim_evolutions/6_final_four.png`), each a real sea reptile: Swim an elasmosaurus (a swan's neck), Fly four broad
  fins like wings, Run an ichthyosaur (its tail curves up as half a crescent with the ball at its point), Power a henodus
  (a tall, broad shell). The owner's wishes: the tail ball always ends the tail and is easy to make out, and the two fins on its head
  have their own shape for each. Test `--evolving=swim_dino --lean=swim:1 --focus=0`; asleep too (`--sleep`) after changing Swim's neck.
- The run dino has second evolutions too (`tools/run_evolutions.py`; the owner's picks are in
  `concepts/run_evolutions/1_in_color.png`), each a two-legged dinosaur: Swim a baryonyx (long snout, hooked claws, a soft fin), Fly a
  microraptor (feathers on arms, legs and tail), Run a dilophosaurus (two tall crests), Power a pachycephalosaurus (a round
  helmet bordered with knobs). The owner's wishes: Run mustn't look like it will topple over, and Power's helmet has to read as a
  helmet, line up with its head and never peek out past its forehead. Test `--evolving=run_dino --lean=power:1 --focus=0`.
- The regular trampoline (`trampoline_plain`) is back beside the cloud one. The
  owner's 2D drawing of a trampoline (`2dproto/assets/toys/`) has a rainbow rim and
  a yellow star, if they'd like the 3D one to match.
- Ink lines are only for what dinos use (`Decor.used`); scenery gets none. The
  owner asked for this: keep it for anything new.

- Outfits (README "Outfits", `tools/outfits.py`, `Tune.ACCESSORIES`): overalls,
  raincoat, hero cape, tutu, swim ring, puffer vest, island shirt, and the champion's
  jacket, which is only ever won, and only in the toughest contests, so it lives up to its name
  (the owner's wish): Expert cups, Top rivals, Grand Tour, the Colosseum's Champion
  tier (`Tune.CUPS.JACKETS`).
- Bows, hats and things for the back (README "Bows, hats and things for the back",
  `tools/make_wear.py`: rerun it for a dino whose shape changed; pictures in `concepts/bows_and_more/`).
  The owner's wish: hats sit straight on the middle of the head (on the triceratops they
  slope with its frill, without cutting into it); bows stay by the ear.
- Decor of the Beach, Frosty Field and Temple (`tools/decor_models.py`: low poly
  with a tad more detail, the owner's wish) and what dinos do with it (README
  "Pastimes", `scripts/pastimes.gd`, `Tune.PASTIMES`): sandcastle, snowman, igloo,
  sled, chairs, broken pillar, bell. The owner wants feelings shown with body
  language, not floating words like "oops": use `Dino.strike` poses for new things
  (`Dino.gesture` for a moment). A nap in a nest leaves a dino well rested (`Tune.COZY`). No dino says a word over its head any more; emoji,
  hearts, notes and the "Lv" of a level up still float up.
- Fruit trees, berry bushes and cherry trees are "cloud boughs" now (`tools/plant_models.py`,
  README "Fruit trees and berry bushes"; all the drafts are in `concepts/tree_styles/`): round
  clouds of leaves on curving branches, in several shapes and sizes, because the owner doesn't
  want them to look all the same, especially in scenery. Bushes are one simple round shape with
  soft puffs: never lumpy, low on the grass, the stems mostly hidden.
- Fruit trees and bushes are bought as seeds and grow up (README "Fruit trees and berry bushes", `Tune.PLANT_STAGES`,
  `tools/plant_stages.py`; the owner's pick, "looked after": pebbles, a name tag, a stake with a ribbon). Nothing wilts and tending is never a
  chore. The first Beginner cup wins a shovel (it digs seeds in by itself), the second a watering can (tap a growing plant): the owner's idea,
  `Tune.TOOLS`, `scripts/garden_tool.gd`, `tools/garden_tools.py`, test `--tools`; they only ever speed growing up. Dinos
  help too, each in its own way by personality (`scripts/plant_care.gd`, `Tune.CARE`, test `--tend=shy`; no personality is better at it: keep it so). Planned next, only when the
  owner says so: a player character. Anything dinos do with a tree: check `Plant.grown()`.
- Wishes (README "Wishes", `scripts/wishes.gd`, `Tune.WISHES`): little things a dino
  would love to do today, by personality. A suggestion, never a chore: no penalty,
  no streaks, at most two at a time in a garden. When adding something new to do,
  think about a wish for it. Never one that gives a surprise away.
- The scrapbook (README "The scrapbook", `scripts/scrapbook.gd`, `book.gd`, `snaps.gd`, `Tune.BOOK`, `tools/make_stickers.py`: rerun after changing how a
  dino, rival or plant looks): a sticker album, the owner's pick of `concepts/scrapbook/`. Stickers for dinos, second evolutions, rivals and plants, real
  photos of big moments, and a prize for a full page. New kinds, rivals, plants and moments need a sticker or a line there. Never hint at surprises in it.
  Dino dreams (`concepts/dino_dreams/`) were drafted as another tab: only if the owner says so.
- Sheepy girl is playable (`godot/player/`: `girl.gd`, `girl.glb`, `signpost.gd`; README "Sheepy girl, the playable demo"), in the published game too, but only
  as an option: Settings → Extras → "Play as sheepy girl", off until switched on (the owner's wish). Nothing outside that folder may `preload` from it, so she's only loaded when wanted. Test `--girl=hold --baby=none --who=-1`.
- Dinos are half the size they were (`Tune.DINO_SIZE` 0.5; the owner's wish, everywhere: gardens, races, Colosseum). `DinoData.size()` is how big one is in
  the world, `grown_by()` how big for a dino. What's made for dinos is sized by `Tune.FITS` / `Decor.fit()` (nests, eggs, toys, chairs): do the same for new
  things, measure gaps with the dino's own size, and bring cameras in close. README "How big dinos are".
- She joins in with what dinos do (`godot/player/girl_play.gd`, README "Sheepy girl, the playable demo": treadmill, trampoline, dancing, huddles, naps, birthdays with a party
  hat and horn). Dinos mustn't clip into her in her arms (the owner noticed): after changing a dino's body or her arms, measure with `tools/girl_clip.gd`.
- She can shake trees, pick fruit, feed dinos by hand, water growing plants, carry any dino, and use her signpost for other gardens, the Shop and the races. The plaza, Shop, races and
  bouts keep the view they have: no walking round in there as her (the owner's wish, for now). The owner may send more characters to prototype: keep `girl.gd` easy to reuse.
- The player character (sheepy girl, the owner's own) is being drafted in `concepts/sheepy_girl/`. The goal is the owner's
  "dream" picture (soft clay: big petal locks with hooked tips, C-shaped horns, hair-colored ears, whites in her eyes, chunky cuffs and pleats): `make_dream.py` is
  modeled from it (`show_dream.gd`, `clay.gdshader`, sheets 16 to 32). Never put that picture or their sketches in the repo. Earlier drafts: G, H, G2. The owner
  likes wide round cheeks. The clay model is far too detailed for the game.
  The owner wants her to mesh with the dinos' early-2000s console feel: `make_dream.py -- --console` makes `girl_console.glb`, the same girl in about 34,000
  triangles with flat colors and hair that fades to an accent color at its tips, shown with the dinos' own shading and line (`con_…` views and `--garden=`
  in `show_dream.gd`; sheets 33 to 42). The bold line goes only round her outside: across her face it looked like cross eyebrows.
  Her side profile is traced from the owner's picture (`SIDE` in `make_dream.py`: keep it). She has to be able to pick up, cuddle and rock at least baby dinos
  (the owner's wish): her arms bend by shape keys (`HOLDS`: "Reach", "Under", "Round"), poses `reach`, `cuddle`, `rock` in `show_dream.gd`. A baby fits in her arms at about 40%
  of its size in the game, where dinos beside her are 60%.
  The dinos are a kind of pet to the people of this world, so they may be a bit smaller next to her than real dinosaurs would be (the owner's idea; the newest try, sheet 32, shows them at 60% of their size in the game).
- Pearl and Opal dinos (README "Pearl and Opal"; once Shiny and Jewel, which looked like balloon animals): Pearl is the
  owner's favorite, and Opal is pearl with glitter that flashes only where the light catches it (the owner's wish). The
  other sheens drafted, all liked and kept for later, are in `concepts/sheen/` (`NOTES.md`).
- Long-neck dinos: the owner plans a long-neck shape key for bronto-like dinos.
  The swim dino's first, long-necked body and its measurements are kept in
  `godot/backups/swim_dino_long_neck/` as the starting point (the game's swim
  dino now has a bigger head and a short neck, from their sketch).
- Dino sizes in the 3D game: `Tune.SPECIES` "scale". The swim dino is 1.28 (it was
  1.12, which looked small beside the others); grown dinos should look about the
  same size. Its portrait height is in `portraits.gd`.
- Swim dino: no walk or run drawn yet (it sways along: `.dino.walking.sway`,
  added whenever a species has no run/walk art, `hasStride`, and flies
  flapping in its standing pose: `flyUp`/`flyDown` fall back to
  `flapUp`/`flapDown`); the sleep pose is a first pass the owner plans to
  redo. Its nub wings are drawn once (`fixedWings`) and grow gently with Fly
  (`wingGrowth` .85 → 1 by Fly 300); being nubs (`nubWings`), it needs Fly ≥
  `FLYING.MIN_FLY` to fly, like a small-winged dino (`canFly`). No accessory
  art for it yet. It's the top-stage rival of the swim race
  (`CUPS.TOP_RIVALS.swim`).
- Missing art: Flyno has normal, happy, wag, bonk, run, sleep, stamina and
  stamina_run (walk borrows another pose until drawn). Its wings are
  its bottom and top layers (not groups), set in `WINGS_ARE_FIRST_AND_LAST`.
- Boost sprint poses: a species drawn with `stamina_run` (+ `stamina`) uses them
  while boosting on foot in races (`boostRun`/`boostStep`, `boostFrames`).
  Species without them get them made by import_art.py (`make_strains`,
  `STRAIN_POSES`: run → stamina_run, normal → stamina): the open eye painted
  out with the skin around it and Flyno's straining eye + sweat drop stamped
  on (`strain_stamp`, from Flyno's normal vs stamina faces, ink lines only;
  sized to the eye, `STRAIN_SIZE`). Those folders hold `made_automatically.txt`
  and are rebuilt every run; a drawn pose replaces one (and removes the note).
  A species without a run pose (the swim dino) gets just `stamina`.
  Boosting strains in every race (`boostFramesFor`, per kind of leg): on foot
  [stamina_run, stamina]; swimming [stamina_run or stamina, stamina]; flying
  the stamina pose with wings flapping (`strainUp` / `strainDown`, drawn in
  `layeredLook`). No straining art: the usual frames.
- Pose folders must be lowercase. Windows (like macOS) treats `Normal` and `normal` as the same
  name, so a hand-made `Normal` folder catches imports and the game can't find it.
- Small art notes: in `triceratops_teal_run.psd` (nub) there are two copies of
  the back nub; big wings sometimes overlap the head.
- Bramble's `bonk` and `sleep` came from an older 1371 × 1380 master file, so
  import_art.py skipped them. They were placed by hand (scaled 0.4925 and offset
  (33, 85) in the 777 × 764 asset space, fitted to his standing pose) with empty
  wing layers. New Bramble PSDs should use the 1808 × 1558 canvas.
- Plans: more evolutions (one per stat, in `EVOLVE.INTO`); new games in the 3D version
  start with two eggs (the 2D one: a blob and a triceratops). More things to buy in the shop.
- Ideas discussed but not built: a playtest feedback form, and more
  permutation stats shown in the art (like neck length).
