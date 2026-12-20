# Handoff: picking the conversation back up

Written 2026-12-20, when development moved to a new computer. A new Claude
Code conversation should read this file, then `CLAUDE.md` (the project's main
notes) and `godot/README.md` (the 3D version's notes and test flags).

## Where things stand

- **Two versions:** the 2D prototype (`Funky_Dino_World_Prototype.html`) and
  the 3D version in Godot (`godot/`). All recent work is in the 3D version.
- **Last snapshot (commit):** `501a8b9` (four gardens, and more). Everything
  after it was left uncommitted until the move. See "Snapshot" below.
- **Done since `501a8b9`, all tested with screenshots on the owner's own save:**
  - Shore and water: crease lines, dye fruit and its quirks.
  - Bramble: his rival races and patterned bandanas.
  - Races: timing presses and a folding races tray.
  - Fortune cards stack; prize eggs go to a garden with room.
  - Garden look: 3D clouds, and time of day from the computer clock.
  - 🏛️ The Colosseum: four tiers of five bouts, power-nap mashing.
  - The latest batch:
    - Dinos keep personal space (no merging).
    - Decor turns while placing or holding it (Q / E, wheel, ⟲ ⟳).
    - Each garden has its own themed decor in the shop.
    - Smoother cliffs; waterfalls step back into a notch instead of clipping.
    - An open Beach: low dunes and a sea that spills off the disk, which dinos swim in.
- **The owner hasn't replied to the latest batch yet.** Ask how it felt in play.
- `godot/scripts/colosseum.gd` changed on disk after Claude last touched it.
  The owner may have edited it. Treat the file as it is now.

## Small things noticed but left alone

- The Beach's foam line still zigzags very slightly in places.
- Dinos can walk through bushes, so one may stand partly inside the raspberry bush.

## What's next (the owner's words and plans)

- **Online play:** "Let's revisit the online after we polish things up a bit
  more." The outline Claude wrote is below, so it can be picked up later.
- **Open threads:** see the end of `CLAUDE.md`. The 3D version has no
  lifespan or rebirth yet.
- **The owner's habit:** they ask for a few polish items per message, then
  test in the game.

## Working with the owner

These are copied from Claude's memory on the old computer, which doesn't move
with the repo.

- **Who they are:** an artist, not a programmer. They draw the art in
  Procreate and send layered PSDs. Explain changes in plain language.
- **Local only:** never publish or update the claude.ai artifact unless they
  ask.
- **Snapshots:** "take a snapshot" means a local git commit. There's no
  remote, so never push. Suggest one after a tested feature, but commit only
  when they say to.
  - Commit messages end with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
- **New PSDs:** when they say there are new PSDs in `psd_inbox/`, run
  `python3 import_art.py` straight away without asking.
  - Report which poses and wing sizes changed, and any warnings.
  - If psd-tools or pillow is missing: `pip3 install psd-tools pillow`.
- **Favorite fruit:** stays visible (💖) for testing. They may later want it
  secret until a dino first tastes it.
- **Earlier offers:**
  - Offers they never answered (don't build these unless asked):
    - easier rivals for new dinos;
    - a playtest feedback form;
    - layered neck parts for a neck-length stat;
    - pale-blue blob wings so they'd tint.
- **Testing the 3D game:**
  - Use the screenshot runs in `godot/README.md`.
  - Afterwards, delete the test save: `~/Library/Application Support/Godot/app_userdata/Funky Dino World 3D/test_save.json`.
  - Never write the real `save.json` from a test. To test with the owner's
    dinos, copy `save.json` somewhere and pass `--load=<copy>`.
- **Ending a reply:** give the run command in its own block.

## Setting up the new computer

Install these, then fix the paths below if they differ. They're written into
CLAUDE.md and the README.

- **Godot 4.8:** the old path was `~/Downloads/Godot.app`.
  - Run the game: `cd godot && <Godot>/Contents/MacOS/Godot --path .`
  - After changing scripts or models, re-import once:
    `<Godot>/Contents/MacOS/Godot --headless --path godot --import`
- **Blender 5.2:** the old path was `/Applications/Blender.app`. It builds the
  models: `Blender -b --factory-startup --python tools/make_models.py -- --only=<pieces>`,
  run from `godot/`.
- **Python 3 with psd-tools and pillow:** for the art importers.
- **The 3D save:** copy
  `~/Library/Application Support/Godot/app_userdata/Funky Dino World 3D/save.json`
  and its `backups/` folder to the same place on the new computer.
- **The 2D save:** it lives in the browser (localStorage). Use ⚙️ Settings →
  "Save to a file" on the old computer, then "Load from a file" on the new one.

## Snapshot

Snapshot `e7f6020` holds everything up to the move. Copy the whole project folder, including the hidden `.git` folder. That
brings both the commits and any uncommitted work. If the work since `501a8b9`
was not snapshotted before the move, `git status` will list it. Ask the owner
whether to take a snapshot first.

## The online outline (written earlier, not built)

1. **Server tech:** a ready-made game backend (recommended: Nakama, or
   Supabase). It gives accounts, friends, cloud saves, leaderboards and live
   rooms, and works with Godot. The alternative is a custom Godot server.
2. **Accounts and friends:** friend codes like `DINO-7K3Q`. The save lives on
   the server, with a local copy for offline play.
3. **Racing friends' dinos (best first step):**
   - The server keeps a snapshot of each entered dino.
   - Friends race against it with the existing rival AI, so nobody needs to be
     online at the same time.
   - Add weekly cups and leaderboards.
   - Live races can come later.
4. **Shared gardens:**
   - The server owns what's true; players send what they want to do.
   - Movement syncs a few times a second and is smoothed on screen.
   - House rules: visitors pet, play and gift fruit; only the owner moves,
     breeds or releases dinos.
5. **Fairness:**
   - The server checks stats, coins and unlocks, and works out race results that matter.
   - Friends-only play avoids most moderation work.
   - Dino names may need a word filter.
6. **Order:**
   1. Accounts and cloud saves.
   2. Friends, and visiting a friend's garden.
   3. Racing friends' dino snapshots, with leaderboards.
   4. Gifts and trading.
   5. Live shared gardens.
   6. Live races.

   Step 1 changes the save format most, so it's worth doing before the save
   grows much more.
