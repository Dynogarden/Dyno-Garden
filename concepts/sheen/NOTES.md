# Kinds of sheen for dinos

Drafts for the Shiny and Jewel finishes. The owner found today's shine a bit like a balloon
animal (a small, hard white dot and a white glow round the outline). They called these really
pretty, **Pearl especially captivating**, and asked for all of them to be kept.

| | Kind | What it is | Best on | `sheen` in `show_concept.gd` |
|---|---|---|---|---|
| A | Satin | a wide, soft glow in the dino's own color | every color; gentlest | 1 |
| B | **Pearl** | pink, peach, sky and lavender drifting round the edges, like the inside of a shell | every color, white too | 2 |
| C | Stardust | tiny flecks that twinkle as the dino moves | dark dinos; faint on white | 3 |
| D | Velvet | a deeper middle, edges lit up like peach fuzz | bright and dark; more soft than shiny | 4 |
| E | Pebbly scales | little scales that show where the light falls (none on wings or horns) | dark and bright | 5 |
| F | Pearly scales | the same scales, each its own shell color | dark ones above all | 6 |
| B + C, 1 | Pearl with white dust | Pearl and about half of Stardust's flecks | dark and bright; the dust hardly shows on white | 7 |
| B + C, 2 | Pearl with shell dust | Pearl, the flecks in shell colors too | every color, white too | 8 |
| B + C, 3 | Pearl with real glitter | the flecks are tiny mirrors, each tilted its own way: they flash only when they throw the sun or a lantern into the camera, and stay quiet in the shade; a little star gleam on the brightest (the owner asked for the dust to depend on the light) | dark and bright; on white only the quiet specks show | 9 |

Tried and dropped: a watercolor highlight (looked like a stain), a color shift to the accent color
(like icing), and burnished metal (even more of a balloon).

**In the game:** Pearl (once "Shiny") and Pearl with real glitter, called Opal (once "Jewel"). Its glitter is made a
cheaper way there (`flecks` in `toon_dino.gdshader`). The rest are kept for later.

To know when putting another one in the game:

- Near-white dinos are painted a touch deeper first, or nothing lighter than them could show.
  Only a touch: a sheen must not change a dino's color.
- Legs get less of the soft glow (`sheen_much`), or it shows where they join the body.
- Horns and nails stay plain.
- The flecks and scales are more work to draw: try them on a phone first.
- They look alike in the desktop and web versions (checked in the studio, not in a garden).

Pictures (made for the dino skin as it was before Pearl and Opal, so they need that version of `godot/`): `show_concept.gd` takes them, `make_sheets.py` lays them out.
