Funky Dino World art

The game builds every dino from the PNGs in this folder:

  assets/<species>/<pose>/<wing size>/back_wing.png
                                      body.png
                                      front_wing.png

Species: blob, triceratops, bramble (the rival). Wing sizes: nub, small,
medium, big. Layers stack bottom to top: back wing, body, front wing.

You don't need to make these PNGs by hand. Put your PSDs in the psd_inbox
folder (named like blob_teal_wag_small_wings.psd) and run:

    python import_art.py

It splits each file into the three layers, adds any new poses to
manifest.js (the game picks them up on its own), and refreshes
offline_art.js, the packed copy used when you open the game from disk.
Poses that aren't drawn yet borrow the closest drawn one.
