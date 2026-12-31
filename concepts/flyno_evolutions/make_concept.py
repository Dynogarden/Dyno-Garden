"""Concept only: second evolutions for the flyno, each like a real feathered animal of the dinosaurs' time. Each is
today's flyno (make_models.py's FLY) with some of its numbers changed: the same round face, leafy crest, angel wings and puffball.
blender -b --factory-startup --python-exit-code 1 --python concepts/flyno_evolutions/make_concept.py -- [today swim fly run power]
Models go in models/ (not in git); show_concept.gd takes the pictures."""
import copy, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.abspath(os.path.join(HERE, "..", "..", "godot", "tools", "make_models.py"))
_text = open(TOOL, encoding="utf-8").read().rstrip()
assert _text.endswith("main()")
__file__ = TOOL
exec(compile(_text[:-len("main()")], TOOL, "exec"))
OUT = os.path.join(HERE, "models")
os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.dirname(TOOL))
import accents
import numpy as np

BASE, WINGS = copy.deepcopy(FLY), copy.deepcopy(ANGEL)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# In m, Blender's way up (z up, facing -y). lift: how much longer its legs are; move: how far the head goes (back, up)
# besides; frame, wing and the rest replace the flyno's own numbers (before the lift).
KINDS = {
    "today": {},
    # A hesperornis, a bird that dove for fish: a soft, flat duck bill, a plump boat of a body on short legs with
    # big webbed feet, its crest slicked back, round wings like scallop shells, a flat paddle of feathers for a tail.
    "swim": {"lift": -0.075, "move": (0.0, -0.01),
             "snout": ((0, -0.690, 0.895), (0.240, 0.225, 0.150)), "nose": ((0, -0.880, 0.866), (0.285, 0.165, 0.092)), "jaw": ((0, -0.53, 0.875), (0.270, 0.25, 0.140)),
             "crest": (), "slick": True,
             "frame": {"torso": ((0, 0.00, 0.545), (0.245, 0.31, 0.225)), "more": (((0, 0.20, 0.560), (0.215, 0.24, 0.180)), ((0, 0.36, 0.560), (0.200, 0.20, 0.175))),
                       "chest": ((0, -0.25, 0.545), (0.205, 0.21, 0.235)), "leg_r": 0.082, "foot": (0.112, 0.150, 0.070), "speckles": ()},
             "tail_tip": (0, 1.12, 0.86), "tail_bend": (0, 0.05, -0.13), "tail_r": (0.165, 0.115, 0.075, 0.052, 0.040),
             "shoulder": (0.02, 0.70), "wing_size": 0.86,
             "wing": {"arm_r": (0.066, 0.064, 0.058, 0.046), "feathers": ((0.15, 1.45, 0.26, 0.150), (0.38, 1.15, 0.36, 0.155), (0.60, 0.85, 0.43, 0.160), (0.80, 0.52, 0.45, 0.155), (0.97, 0.15, 0.40, 0.140))},
             "web": True, "paddle": True, "dots": [(-0.02, 0.575, 0.040), (0.11, 0.560, 0.048), (0.24, 0.560, 0.040), (0.35, 0.575, 0.030)]},
    # A confuciusornis: big, broad wings with colored tips, two long ribbons streaming from its tail, a plume of a crest.
    "fly": {"lift": 0.02, "move": (0.0, 0.01),
            "crest": (),
            "frame": {"torso": ((0, -0.02, 0.560), (0.200, 0.27, 0.200)), "more": (((0, 0.20, 0.615), (0.135, 0.22, 0.105)), ((0, 0.35, 0.585), (0.175, 0.19, 0.160))), "chest": ((0, -0.26, 0.57), (0.175, 0.20, 0.235)), "leg_r": 0.072, "foot": (0.086, 0.116, 0.078)},
            "wing_size": 1.22, "wing_up": (0.40, 0.12, 0.90),
            "wing": {"feathers": ((0.12, 1.45, 0.30, 0.105), (0.28, 1.27, 0.40, 0.110), (0.44, 1.08, 0.48, 0.115), (0.58, 0.88, 0.55, 0.115), (0.71, 0.67, 0.60, 0.112), (0.83, 0.46, 0.61, 0.106), (0.93, 0.26, 0.57, 0.098), (1.0, 0.06, 0.48, 0.090))},
            "plumes": True, "ribbons": True},
    # A sinosauropteryx, the first dinosaur whose colors anyone knew: a fuzzy mane from its brow to its tail, a ringed
    # tail, long legs with little feathers at the heels, narrow wings swept back.
    "run": {"lift": 0.085, "move": (-0.055, -0.035),
            "crest": (),
            "frame": {"torso": ((0, -0.03, 0.560), (0.190, 0.28, 0.190)), "more": (((0, 0.20, 0.605), (0.130, 0.24, 0.110)), ((0, 0.37, 0.580), (0.175, 0.19, 0.165))), "chest": ((0, -0.29, 0.56), (0.165, 0.20, 0.215)),
                      "legs": {"FL": (-0.165, -0.20), "FR": (0.165, -0.20), "BL": (-0.170, 0.39), "BR": (0.170, 0.39)}, "thigh": (0.112, 0.180, 0.205), "leg_r": 0.070, "foot": (0.088, 0.128, 0.076), "speckles": ()},
            "tail_base": (0, 0.50, 0.600), "tail_tip": (0, 1.42, 0.860), "tail_bend": (0, 0.03, -0.12), "tail_r": (0.150, 0.118, 0.092, 0.068, 0.046),
            "shoulder": (0.00, 0.70), "wing_size": 0.88, "wing_up": (0.36, 0.52, 0.78),
            "wing": {"feathers": ((0.20, 1.20, 0.26, 0.090), (0.42, 1.00, 0.36, 0.095), (0.62, 0.74, 0.46, 0.095), (0.80, 0.46, 0.54, 0.092), (0.96, 0.18, 0.56, 0.085))},
            "mohawk": True, "rings": (0.30, 0.47, 0.63, 0.78), "heels": True},
    # A yutyrannus, a tyrannosaur in a feather coat: a great shaggy mane, a broad chest, feather boots and a bigger puffball.
    "power": {"lift": 0.0, "move": (-0.03, 0.025),
              "crest": (),
              "frame": {"torso": ((0, -0.02, 0.555), (0.270, 0.31, 0.240)), "more": (((0, 0.20, 0.575), (0.215, 0.25, 0.180)), ((0, 0.37, 0.560), (0.230, 0.21, 0.200))), "chest": ((0, -0.26, 0.56), (0.240, 0.23, 0.260)),
                        "shoulders": ((0, -0.10, 0.68), (0.215, 0.22, 0.185)), "legs": {"FL": (-0.225, -0.18), "FR": (0.225, -0.18), "BL": (-0.225, 0.37), "BR": (0.225, 0.37)},
                        "haunch": (0.130, 0.150, 0.17), "thigh": (0.145, 0.190, 0.205), "leg_r": 0.108, "foot": (0.130, 0.165, 0.092), "speckles": ()},
              "tail_base": (0, 0.52, 0.590), "tail_tip": (0, 1.24, 0.930), "tail_bend": (0, 0.05, -0.15), "tail_r": (0.190, 0.145, 0.100, 0.070, 0.050), "tail_ball": 0.150,
              "shoulder": (0.12, 0.74), "wing_size": 0.98, "wing_up": (0.42, 0.22, 0.88),
              "wing": {"arm_r": (0.074, 0.070, 0.062, 0.050)}, "mane": True, "boots": True},
}
# The same flyno leaning toward dragons (with --riff=soft): round-ended horns, webbed wings with soft finger bones, its fluff and puffball.
KINDS.update({
    # A sea dragon: low and long, a wavy fin all down its back, webbed ears, long whiskers, a tall fin before its puffball.
    "swim_dragon": {"lift": -0.055, "move": (0.0, 0.0), "crest": (), "web": True,
                    "frame": {"torso": ((0, -0.01, 0.550), (0.205, 0.31, 0.200)), "more": (((0, 0.21, 0.580), (0.165, 0.25, 0.135)), ((0, 0.38, 0.565), (0.185, 0.21, 0.165))), "leg_r": 0.080, "speckles": ()},
                    "tail_base": (0, 0.50, 0.590), "tail_tip": (0, 1.46, 0.760), "tail_bend": (0, 0.03, -0.17), "tail_r": (0.165, 0.128, 0.094, 0.066, 0.046), "tail_ball": 0.125,
                    "dragon": "sea", "sail": True, "ears": True, "whiskers": 0.50, "tail_fin": True, "dots": [(-0.02, 0.575, 0.036), (0.11, 0.560, 0.044), (0.24, 0.560, 0.036)]},
    # A sky dragon: great webbed wings, two long horns sweeping back through its mane, a kite of a fin before its puffball.
    "fly_dragon": {"lift": 0.02, "move": (0.0, 0.01), "crest": (),
                   "frame": {"torso": ((0, -0.02, 0.560), (0.200, 0.27, 0.200)), "chest": ((0, -0.26, 0.57), (0.175, 0.20, 0.235)), "leg_r": 0.074},
                   "tail_tip": (0, 1.42, 0.86), "tail_bend": (0, 0.03, -0.17), "wing_up": (0.40, 0.12, 0.90),
                   "dragon": "sky", "horns": "swept", "kite": True, "swoops": True},
    # A wind dragon, the long kind that rides on clouds: little antlers, whiskers, a mane flowing down its back to its tail.
    "run_dragon": {"lift": 0.055, "move": (-0.05, -0.02), "crest": (),
                   "frame": {"torso": ((0, -0.03, 0.560), (0.185, 0.29, 0.185)), "more": (((0, 0.21, 0.600), (0.135, 0.25, 0.115)), ((0, 0.39, 0.580), (0.172, 0.20, 0.160))), "chest": ((0, -0.29, 0.56), (0.165, 0.20, 0.215)),
                             "legs": {"FL": (-0.165, -0.20), "FR": (0.165, -0.20), "BL": (-0.170, 0.41), "BR": (0.170, 0.41)}, "leg_r": 0.070, "speckles": ()},
                   "tail_base": (0, 0.52, 0.600), "tail_tip": (0, 1.50, 0.80), "tail_bend": (0, 0.02, 0.10), "tail_r": (0.145, 0.112, 0.086, 0.064, 0.044),
                   "shoulder": (0.00, 0.70), "wing_up": (0.36, 0.52, 0.78),
                   "dragon": "wind", "horns": "antlers", "whiskers": 0.34, "river": True, "heels": True},
    # A mountain dragon: broad and sturdy, stout horns, big round plates down its back and tail, a heavier puffball.
    "power_dragon": {"lift": 0.0, "move": (-0.03, 0.02), "crest": (),
                     "frame": {"torso": ((0, -0.02, 0.555), (0.265, 0.31, 0.240)), "more": (((0, 0.20, 0.575), (0.215, 0.25, 0.180)), ((0, 0.37, 0.560), (0.228, 0.21, 0.200))), "chest": ((0, -0.26, 0.56), (0.230, 0.23, 0.255)),
                               "shoulders": ((0, -0.10, 0.68), (0.210, 0.22, 0.185)), "legs": {"FL": (-0.225, -0.18), "FR": (0.225, -0.18), "BL": (-0.225, 0.37), "BR": (0.225, 0.37)},
                               "haunch": (0.130, 0.150, 0.17), "thigh": (0.145, 0.190, 0.205), "leg_r": 0.108, "foot": (0.130, 0.165, 0.092), "speckles": ()},
                     "tail_base": (0, 0.52, 0.590), "tail_tip": (0, 1.28, 0.880), "tail_bend": (0, 0.05, -0.15), "tail_r": (0.190, 0.148, 0.106, 0.076, 0.054), "tail_ball": 0.155,
                     "shoulder": (0.13, 0.74), "wing_up": (0.46, 0.24, 0.86),
                     "dragon": "mountain", "horns": "stout", "plates": True},
})
# The owner's picks (with --riff=soft), all with the feathered wings: the sea dragon without its tail fins, the sky
# dragon without its horns, the feathered Run ("run" above), and the shaggy Power with the mountain dragon's plates behind its mane.
def pick(base, drop=(), **more):
    return {**{k: copy.deepcopy(v) for k, v in KINDS[base].items() if k not in drop}, "feathered": True, **more}


KINDS["swim_pick"] = pick("swim_dragon", ("tail_fin",))
KINDS["fly_pick"] = pick("fly_dragon", ("horns",), tipped=True)
KINDS["power_pick"] = pick("power", plates="back", dragon="mountain")
# Chest manes to pick from, a different idea for each (their crests stay as they are):
KINDS["swim_wave"] = pick("swim_pick", locks="wave", bare=True)     # rolling waves, each curling up at its end
KINDS["swim_cape"] = pick("swim_pick", locks="cape", bare=True)     # a soft bib of fins in two tiers, like its ears
KINDS["swim_brolly"] = pick("swim_pick", locks="brolly", bare=True) # the same, opened out like an umbrella, from its main color to pale
KINDS["fly_puff"] = pick("fly_pick", locks="puff", bare=True)       # a collar of cloud, like a condor's
KINDS["fly_drops"] = pick("fly_pick", locks="drops", bare=True)     # sleek plumes, each ending in a round drop of color, like a peacock's
KINDS["run_wind"] = pick("run", locks="wind", bare=True)            # long feathers blown back along its sides
KINDS["run_bands"] = pick("run", locks="bands", bare=True)          # short, neat feathers in bands of two colors, like its ringed tail (and a killdeer's chest)
# Softer wings to pick from (--wings=petals, round or cloud; without it, the flyno's own). Outlines: (back, up) in m from
# the shoulder; a third number marks a notch between two feathers. Panes: a second, smaller row of feathers on top.
SOFT = {
    # petals: plump rounded feathers fanned out, each its own, like a flower's petals.
    "petals": {"feathers": ((0.10, 1.42, 0.27, 0.125), (0.33, 1.12, 0.38, 0.135), (0.55, 0.80, 0.47, 0.140), (0.77, 0.46, 0.52, 0.135), (0.97, 0.12, 0.47, 0.120))},
    # round: one soft sheet with a scalloped edge and a small row of scallops inside, the rival's big wings at a flyno's size.
    "round": {"edge": [(0.0, 0.0), (0.00, 0.20), (0.05, 0.42), (0.15, 0.62), (0.28, 0.75), (0.41, 0.79), (0.50, 0.73), (0.515, 0.64), (0.475, 0.575, 1),
                       (0.55, 0.53), (0.585, 0.44), (0.56, 0.355), (0.485, 0.325, 1), (0.53, 0.26), (0.53, 0.175), (0.475, 0.11), (0.39, 0.105, 1), (0.385, 0.04), (0.325, -0.015), (0.23, -0.02), (0.10, -0.03)],
              "pane": [(0.045, 0.06), (0.075, 0.24), (0.145, 0.42), (0.235, 0.525), (0.315, 0.525), (0.340, 0.455), (0.300, 0.405, 1),
                       (0.365, 0.365), (0.370, 0.285), (0.305, 0.245, 1), (0.335, 0.195), (0.315, 0.125), (0.245, 0.105, 1), (0.215, 0.055), (0.13, 0.03)], "tint": 0.86},
    # cloud: only three big round swoops, thick and pillowy, with a fluffy little cloud of down at the shoulder.
    "cloud": {"edge": [(0.0, 0.0), (0.00, 0.22), (0.06, 0.46), (0.17, 0.66), (0.31, 0.77), (0.45, 0.76), (0.535, 0.66), (0.535, 0.54), (0.460, 0.455, 1),
                       (0.535, 0.40), (0.545, 0.285), (0.475, 0.205), (0.375, 0.200, 1), (0.390, 0.10), (0.325, 0.015), (0.21, -0.02), (0.08, -0.03)],
              "pane": [(0.02, 0.03), (0.01, 0.15), (0.06, 0.26), (0.145, 0.29), (0.205, 0.235), (0.195, 0.185, 1), (0.255, 0.155), (0.255, 0.075), (0.190, 0.035), (0.10, 0.00)], "thick": 0.046},
}
# A dragon's: webbed, dipping softly between its fingers; bones: from the wrist to each round tip.
WEB = {"edge": [(0.0, 0.0), (-0.01, 0.20), (0.02, 0.42), (0.10, 0.64), (0.22, 0.80), (0.33, 0.845), (0.405, 0.80), (0.415, 0.70), (0.435, 0.610), (0.52, 0.575), (0.615, 0.545), (0.645, 0.475), (0.600, 0.405),
                (0.520, 0.350), (0.490, 0.275), (0.530, 0.210), (0.560, 0.140), (0.520, 0.075), (0.430, 0.060), (0.330, 0.075), (0.235, 0.030), (0.130, -0.030), (0.05, -0.03)],
       "bones": [[(0.02, 0.02), (0.015, 0.22), (0.075, 0.44)], [(0.065, 0.41), (0.155, 0.62), (0.325, 0.785)], [(0.065, 0.42), (0.30, 0.50), (0.580, 0.480)], [(0.065, 0.42), (0.26, 0.30), (0.500, 0.135)]]}
WEBS = {"sea": (0.80, 0.80), "sky": (1.22, 1.24), "wind": (0.90, 0.72), "mountain": (0.98, 0.92)}
FORMS = {"swim": (0.86, 0.90), "fly": (1.16, 1.24), "run": (1.06, 0.80), "power": (1.0, 0.98)}   # how long (back) and tall each evolution's are
STYLE = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--wings=")), "")
# --riff=swoop, fluff or curl: a flyno built on Riff (the Fly rival, whose head and body are the flyno's): his long, low tail
# (still with the puffball), his fluffy chest and the "round" wings, with a softer crest. On the evolutions (--riff=soft): the
# chest, the wings, and round tips on all their feathers.
RIFF = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--riff=")), "")
STYLE = "round" if RIFF else STYLE
RIFF_TAIL = {"tail_tip": (0, 1.38, 0.60), "tail_bend": (0, 0.03, 0.15), "tail_r": (0.150, 0.110, 0.080, 0.058, 0.042), "tail_ball": 0.135}
# Each feather of a crest: where on the head it starts (x, y), which way it sets off, which way it curls, how much, length, half its width.
CRESTS = {
    # swoop: his mane with every point rounded off, like the owner's own drawing of him.
    "swoop": (((0.0, -0.50), (0, -0.25, 0.97), (0, -0.80, -0.65), 0.85, 0.29, 0.120), ((0.0, -0.43), (0, 0.22, 0.97), (0, 0.6, -0.8), 0.48, 0.33, 0.128), ((0.0, -0.34), (0, 0.72, 0.70), (0, 0.4, -0.9), 0.42, 0.40, 0.126),
              ((0.0, -0.22), (0, 0.95, 0.28), (0, 0.1, -1.0), 0.40, 0.38, 0.116), ((0.0, -0.13), (0, 0.95, -0.20), (0, 0.0, -1.0), 0.25, 0.30, 0.100),
              ((-0.11, -0.37), (-0.42, 0.80, 0.42), (0, 0.2, -1.0), 0.40, 0.30, 0.090), ((0.11, -0.37), (0.42, 0.80, 0.42), (0, 0.2, -1.0), 0.40, 0.30, 0.090)),
    # curl: a few long, soft feathers combed back over its head, one over the other.
    "curl": (((0.0, -0.58), (0, 0.62, 0.78), (0, 0.5, -0.86), 0.50, 0.40, 0.098), ((0.0, -0.44), (0, 0.86, 0.52), (0, 0.15, -1.0), 0.36, 0.46, 0.104), ((0.0, -0.28), (0, 0.99, 0.12), (0, 0.1, -1.0), 0.12, 0.40, 0.096), ((-0.13, -0.46), (-0.22, 0.95, 0.24), (0, 0.1, -1.0), 0.30, 0.38, 0.082), ((0.13, -0.46), (0.22, 0.95, 0.24), (0, 0.1, -1.0), 0.30, 0.38, 0.082)),
}


def outline(points, n=7):
    """A smooth closed line through the points, sharp at the notches."""
    P, sharp = [Vector(p[:2]) for p in points], [len(p) > 2 for p in points]
    out, N = [], len(P)
    for i in range(N):
        p1, p2 = P[i], P[(i + 1) % N]
        p0 = P[i - 1] if not sharp[i] else p1 - (p2 - p1) * 0.4
        p3 = P[(i + 2) % N] if not sharp[(i + 1) % N] else p2 + (p2 - p1) * 0.4
        for j in range(n):
            t = j / n
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return out


def cushion(name, points, place, thick, puff, step=0.026):
    """A soft flat cushion of an outline. place(p, h): where a point of it goes, h m off the sheet."""
    from mathutils.geometry import delaunay_2d_cdt
    loop = outline(points)
    n = len(loop)
    edge = lambda p: min((p - geometry_closest(p, loop[i], loop[(i + 1) % n])).length for i in range(n))
    inside = lambda p: sum((loop[i].y > p.y) != (loop[(i + 1) % n].y > p.y) and p.x < (loop[(i + 1) % n].x - loop[i].x) * (p.y - loop[i].y) / (loop[(i + 1) % n].y - loop[i].y) + loop[i].x for i in range(n)) % 2 == 1
    pts, xs, ys = list(loop), [p.x for p in loop], [p.y for p in loop]
    y, row = min(ys), 0
    while y < max(ys):
        x = min(xs) + (step / 2 if row % 2 else 0)
        while x < max(xs):
            p = Vector((x, y))
            if inside(p) and edge(p) > step * 0.45:
                pts.append(p)
            x += step
        y += step * 0.87
        row += 1
    vs, _e, fs, *_ = delaunay_2d_cdt(pts, [], [list(range(n))], 1, 1e-6)
    bm = bmesh.new()
    top, bot = [], []
    for i, p in enumerate(vs):
        q = 0.0 if i < n else edge(p)
        h = thick * math.sqrt(max(0.0, 1 - (1 - min(1.0, q / puff)) ** 2)) + 0.004
        top.append(bm.verts.new(place(p, h)))
        bot.append(bm.verts.new(place(p, -h)))
    for f in fs:
        bm.faces.new([top[i] for i in f])
        bm.faces.new([bot[i] for i in reversed(f)])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[j], top[i], bot[i], bot[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm)
    paint(o, solid(ACCENT))
    material(o, "Skin")
    return o


def geometry_closest(p, a, b):
    d = b - a
    return a + d * max(0.0, min(1.0, (p - a).dot(d) / max(1e-12, d.length_squared)))


def petal(bm, root, d, out, L, W, T, bend=0.0):
    """A plump feather with a round end: narrow where it starts, widest near its tip."""
    d = d.normalized()
    w = out.cross(d).normalized()
    res = bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=14, radius=1.0)
    for v in res["verts"]:
        x, y, z = v.co
        t = (x + 1) / 2
        wide = 0.62 + 0.38 * ease(t, 0.05, 0.75)   # (times the ball's own roundness at both ends)
        v.co = root + d * (L * t) + w * (y * W * wide + bend * L * t * t) + out * (z * T * wide)


def soft_wing(side, body, S, kind):
    """One of the SOFT wings, where the flyno's own would be."""
    style, dragon = SOFT[STYLE], KINDS[kind].get("dragon") if not KINDS[kind].get("feathered") else None
    stat = kind.split("_")[0]
    s = 1 if side == "R" else -1
    sy, sz = S["shoulder"]
    hit, normal = surface_point(body, (s * 0.9, sy, sz), (0, sy, sz))
    root = hit - normal * 0.03
    k = 0.96 if stat in FORMS else 1.0
    long, tall = WEBS[dragon] if dragon else FORMS.get(stat, (1.0, 1.0))
    ux, uy, uz = S["wing_up"]
    u = Vector((s * ux, uy, uz)).normalized()
    b = Vector((s * 0.10, 1, 0.1))
    b = (b - u * b.dot(u)).normalized()
    out = u.cross(b) * s
    out = out if out.x * s > 0 else -out
    place = lambda p, h: root + u * (p.y * tall * k) + b * (p.x * long * k) + out * (h + 0.10 * (p.x ** 2 + p.y ** 2))
    name = "Wing%s_big" % side
    if dragon:
        o = cushion(name, WEB["edge"], place, 0.020, 0.07, 0.024)
        bones = [o]
        for i, line in enumerate(WEB["bones"]):   # soft finger bones in the dino's own color
            bones.append(rod("Bone", [place(Vector(q), 0) for q in line], 0.040 if i == 0 else 0.034, 0.024 if i else 0.036))
        join(name, bones)
        SHOW[name] = lambda p: 0.85 * ease((p - root).length / (0.5 * long + 0.5 * tall), 0.44, 0.86)
    elif "edge" in style:
        o = cushion(name, style["edge"], place, style.get("thick", 0.034), 0.085, 0.022)
        lift = style.get("thick", 0.034) * (1.40 if style.get("tint") else 0.80)
        for i, sg in enumerate((1, -1)):
            pane = cushion("Pane", style["pane"], lambda p, h, g=sg: place(p, h + g * lift), 0.026, 0.05)
            bpy.ops.object.select_all(action="DESELECT")
            pane.select_set(True), o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.join()
        o.name = name
        if style.get("tint"):   # its inner row a soft blush of the accent color
            line, was = outline(style["pane"]), SHOW.get(name)

            def tint(p):
                q = p - root
                x, y = q.dot(b) / (long * k), q.dot(u) / (tall * k)
                h = abs(q.dot(out) - 0.10 * (x * x + y * y))
                on = sum((line[i].y > y) != (line[(i + 1) % len(line)].y > y) and x < (line[(i + 1) % len(line)].x - line[i].x) * (y - line[i].y) / (line[(i + 1) % len(line)].y - line[i].y) + line[i].x for i in range(len(line))) % 2
                on = on or min((Vector((x, y)) - geometry_closest(Vector((x, y)), line[i], line[(i + 1) % len(line)])).length for i in range(len(line))) < 0.005
                return max(style["tint"] if on and h > lift - 0.007 else 0.0, was(p) if was else 0.0)
            SHOW[name] = tint
    else:
        arm = [(0.0, 0.0), (0.01, 0.20), (0.05, 0.38), (0.15, 0.52), (0.27, 0.58)]
        along = lambda t: Vector(arm[min(int(t * 4), 3)]).lerp(Vector(arm[min(int(t * 4), 3) + 1]), t * 4 - min(int(t * 4), 3))
        bm = bmesh.new()
        for i in range(33):   # its rounded front edge
            q = along(i / 32 * 0.97)
            res = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=10, radius=1.0)
            for v in res["verts"]:
                v.co = place(q, 0) + v.co * (0.078 - 0.018 * i / 32)
        F = style["feathers"]
        for i, (t, ang, L, W) in enumerate(F):
            way = b * math.cos(ang) * long - u * math.sin(ang) * tall
            petal(bm, place(along(t), 0) + out * 0.014 * (i - 2) - way.normalized() * 0.05, way, out, L * k * way.length, W * k, 0.040)
        for i in range(4):   # a short row of down over them
            t = 0.12 + 0.72 * i / 3
            way = b * 0.80 - u * (0.95 - 0.22 * i)
            for sg in (1, -1):
                petal(bm, place(along(t), 0.026 * sg) - way.normalized() * 0.01, way, out, 0.200 * k, 0.085 * k, 0.034)
        o = bm_object(name, bm)
        paint(o, solid(ACCENT))
        material(o, "Skin")
    for v in o.data.vertices:
        v.co -= root
    o.location = root
    for f in o.data.polygons:
        f.use_smooth = True
    return o


SHOW, NAIL = {}, {}   # how much accent color (and horn color) each part shows, by where


def ease(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def line_through(points, n=10, count=34):
    """A smooth curve through the points, evened out."""
    P = [Vector(p) for p in points]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return even_points(out + [P[-2]], count)


def loft(name, rings, at):
    bm = bmesh.new()
    rows = [[bm.verts.new(p - at) for p in r] for r in rings]
    n = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for j in range(n):
            bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:   # (a thin one can come out inside out)
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    o = bm_object(name, bm, at)
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    return o


def blade(name, line, wide, thick, shape, face_to, back=0.0, at=None):
    """A flat, soft leaf along a line. wide: half its width; face_to: which way its flat side looks;
    back: how much its wide part leans over to the back edge."""
    L = line_through(line)
    n, rings = len(L) - 1, []
    for i, p in enumerate(L):
        t = i / n
        go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
        side = Vector(face_to).cross(go).normalized()
        flat = go.cross(side).normalized()
        k = max(0.03, shape(t))
        c = p + side * wide * back * (k - shape(0))
        th = thick * (0.45 + 0.55 * k) * (1 - 0.45 * t) if k > 0.031 else thick * 0.03
        rings.append([c + side * math.cos(a) * wide * k + flat * math.copysign(abs(math.sin(a)) ** 1.15, math.sin(a)) * min(th, wide * k) for a in (math.tau * j / 20 for j in range(20))])
    return loft(name, rings, Vector(at) if at is not None else L[0])


def feather(name, a, way, long, wide, face_to, droop=0.0, at=None, thick=0.020):
    """One soft, round-tipped feather."""
    way = Vector(way).normalized()
    a = Vector(a)
    pts = [a + way * long * t + Vector((0, 0, -droop * t * t)) for t in (0, 0.33, 0.67, 1.0)]
    return blade(name, pts, wide, thick, lambda t: (0.45 + 0.55 * ease(t, 0.0, 0.5)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.55) / 0.45) ** 2.4)), face_to, at=at)


def soft_tip(t):
    """Fuller toward its end, which is round."""
    return (0.60 + 0.40 * ease(t, 0.0, 0.55)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.56) / 0.44) ** 2.2))


def repaint(o, color):
    for a in list(o.data.color_attributes):
        o.data.color_attributes.remove(a)
    paint(o, solid(color))
    return o


def join(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name
    return objs[0]


def rod(name, line, r0, r1, at=None):
    """A round, tapering rod with a round end."""
    L = line_through(line, count=30)
    n, rings, up = len(L) - 1, [], None
    for i, p in enumerate(L):
        t = i / n
        go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
        up = (X if abs(go.x) < 0.8 else Z) if up is None else up
        up = (up - go * up.dot(go)).normalized()
        side = go.cross(up)
        k = (r0 + (r1 - r0) * t) * math.sqrt(max(0.004, 1 - max(0.0, (t - 0.84) / 0.16) ** 2))
        rings.append([p + (up * math.cos(a) + side * math.sin(a)) * k for a in (math.tau * j / 16 for j in range(16))])
    return loft(name, rings, Vector(at) if at is not None else L[0])


def dragon_parts(d, body, legs, tail, go, mid, along, over, fat):
    """What makes it a dragon. Returns (parts on its body, (part, what it moves with))."""
    parts, kids = [], []
    crown = lambda x, y: surface_point(body, (x, y + go.y, 2.4), (x, y + go.y, 0.4))
    def on_tail(t):   # (the top of its tail, or of its rump where the tail starts inside it)
        spots = [surface_point(o, mid(t) + over(t) * 0.6, mid(t))[0] for o in (tail, body)]
        return max((q for q in spots if q is not None), key=lambda q: (q - mid(t)).dot(over(t)))
    tips = lambda p0, L, a=0.35, b=0.98: (lambda v, q=Vector(p0): 0.95 * ease((v - q).length, L * a, L * b))
    if d.get("horns") == "swept":
        for s in (-1, 1):
            p, n = crown(s * 0.150, -0.36)
            o = rod("Horn%d" % s, [p - n * 0.05, p + Vector((s * 0.045, 0.10, 0.105)), p + Vector((s * 0.085, 0.25, 0.170)), p + Vector((s * 0.095, 0.42, 0.265))], 0.062, 0.026)
            NAIL[o.name] = lambda v: 1.0
            parts.append(o)
    if d.get("horns") == "antlers":
        for s in (-1, 1):
            p, n = crown(s * 0.135, -0.38)
            main = [p - n * 0.05, p + Vector((s * 0.050, 0.055, 0.115)), p + Vector((s * 0.115, 0.115, 0.215)), p + Vector((s * 0.130, 0.215, 0.310))]
            o = join("Horn%d" % s, [rod("H", main, 0.044, 0.027), rod("H", [main[1], main[1] + Vector((s * 0.03, -0.055, 0.065)), main[1] + Vector((s * 0.035, -0.080, 0.135))], 0.032, 0.024), rod("H", [main[2], main[2] + Vector((s * 0.075, 0.03, 0.035)), main[2] + Vector((s * 0.115, 0.060, 0.095))], 0.030, 0.023)])
            NAIL[o.name] = lambda v: 1.0
            parts.append(o)
    if d.get("horns") == "stout":
        for s in (-1, 1):
            p, n = crown(s * 0.175, -0.40)
            o = rod("Horn%d" % s, [p - n * 0.06, p + Vector((s * 0.085, 0.030, 0.060)), p + Vector((s * 0.150, 0.010, 0.150)), p + Vector((s * 0.140, -0.040, 0.250))], 0.085, 0.032)
            NAIL[o.name] = lambda v: 1.0
            parts.append(o)
        p, n = crown(0.0, -0.80)
        o = rod("NoseHorn", [p - n * 0.05, p + n * 0.05 + Y * 0.01, p + n * 0.115 + Y * 0.035], 0.062, 0.034)
        NAIL[o.name] = lambda v: 1.0
        parts.append(o)
    if d.get("whiskers"):
        for s in (-1, 1):
            y, z = -0.855 + go.y, 0.880 + go.z
            p, n = surface_point(body, (s * 0.9, y, z), (0, y, z))
            L = d["whiskers"]
            o = rod("Whisker%d" % s, [p - n * 0.03, p + Vector((s * 0.050, -0.020, -0.030)) * (L / 0.4), p + Vector((s * 0.095, 0.000, -0.100)) * (L / 0.4), p + Vector((s * 0.140, 0.050, -0.145)) * (L / 0.4), p + Vector((s * 0.190, 0.105, -0.120)) * (L / 0.4)], 0.019, 0.014)
            SHOW[o.name] = tips(p, L * 0.6)
            parts.append(o)
    if d.get("ears"):   # webbed ears, like a fan each
        for s in (-1, 1):
            foot = [surface_point(body, (s * 0.9, y + go.y, z + go.z), (0, y + go.y, z + go.z))[0] - X * s * 0.03 for y, z in ((-0.36, 1.145), (-0.27, 1.06), (-0.24, 0.965))]
            far = [foot[0] + Vector((s * 0.170, 0.12, 0.170)), foot[1] + Vector((s * 0.245, 0.24, 0.055)), foot[2] + Vector((s * 0.160, 0.21, -0.055))]
            o = repaint(fan("Ear%d" % s, foot, far, 3, 0.030, deep=0.17), ACCENT)
            SHOW[o.name] = lambda v, q=foot[1]: 0.95 * ease((v - q).length, 0.10, 0.31)
            parts.append(o)
    if d.get("sail"):   # one wavy fin from its brow to its hips, on over its tail
        spots = []
        for y, h in ((-0.56, 0.02), (-0.46, 0.13), (-0.32, 0.185), (-0.20, 0.175), (-0.09, 0.15), (0.06, 0.155), (0.22, 0.155), (0.36, 0.12), (0.46, 0.05)):
            if d["sail"] is not True and y < d["sail"]:
                continue
            p, n = crown(0, y) if y < -0.15 else surface_point(body, (0, y, 2.4), (0, y, 0.2))
            spots.append((p, (n + Y * 0.35).normalized(), h))
        o = repaint(ridge("Sail", spots, 0.036, spots[len(spots) // 2][0], waves=len(spots)), ACCENT)
        line = [q[0] for q in spots]
        SHOW[o.name] = lambda v, L=line_through(line, count=40): 0.95 * ease(min((v - q).length for q in L), 0.05, 0.17)
        parts.append(o)
    if d.get("tail_fin"):   # a tall soft fin over and under its tail, just before the ball
        for s, n_ in ((1, "Up"), (-1, "Down")):
            foot = [mid(t) for t in (0.46, 0.66, 0.90)]
            far = [mid(0.60) + over(0.60) * s * 0.23, mid(0.82) + over(0.82) * s * 0.30, mid(0.99) + over(0.97) * s * 0.235]
            o = repaint(fan("TailFin" + n_, foot, far, 3, 0.032, deep=0.18), ACCENT)
            SHOW[o.name] = lambda v, L=line_through(foot, count=30): 0.95 * ease(min((v - q).length for q in L), 0.08, 0.25)
            kids.append((o, tail))
    if d.get("kite"):   # a flat kite of a fin each side
        for s, n_ in ((-1, "L"), (1, "R")):
            o = repaint(fan("Kite" + n_, [mid(t) for t in (0.52, 0.70, 0.93)], [mid(0.60) + X * s * 0.16, mid(0.76) + X * s * 0.265, mid(0.97) + X * s * 0.120], 1, 0.032, deep=0.0, moon=3), ACCENT)
            SHOW[o.name] = lambda v: 0.95 * ease(abs(v.x), *((0.03, 0.13) if d.get("feathered") else (0.09, 0.24)))
            kids.append((o, tail))
    if d.get("river"):   # a mane flowing from its brow all down its back and tail, each lock curling into the next
        for i, y in enumerate(np.linspace(-0.55, 0.44, 11)):
            f = i / 10
            p, n = crown(0, y) if y < -0.15 else surface_point(body, (0, float(y), 2.4), (0, float(y), 0.2))
            n = (n + Z * 0.6).normalized()
            k = float(np.interp(f, (0, 0.2, 0.45, 1), (0.78, 1.05, 1.12, 1.0)))
            way = (n * 0.75 + Y * 0.66).normalized()
            o = blade("Lock%d" % i, [p - n * 0.05 + way * 0.33 * k * t + (Y * 0.10 - n * 0.16) * k * t * t for t in (0, 0.33, 0.67, 1.0)], 0.108 * k, 0.050, soft_tip, X)
            SHOW[o.name] = tips(p, 0.31 * k)
            parts.append(repaint(o, ACCENT))
        for i, t in enumerate((0.06, 0.20, 0.34, 0.48, 0.62)):
            p, k = on_tail(t) - over(t) * 0.04, 0.92 - 0.075 * i
            way = (along(t) * 0.8 + over(t)).normalized()
            o = blade("TailLock%d" % i, [p + way * 0.33 * k * u - over(t) * 0.10 * k * u * u for u in (0, 0.33, 0.67, 1.0)], 0.105 * k, 0.044, soft_tip, X)
            SHOW[o.name] = tips(p, 0.31 * k)
            kids.append((repaint(o, ACCENT), tail))
    if d.get("plates"):   # big round plates, tallest over its shoulders
        for i, (y, h) in enumerate((((0.09, 0.430), (0.37, 0.440)) if d["plates"] == "back" else ((-0.52, 0.120), (-0.37, 0.190), (-0.17, 0.260), (0.07, 0.400), (0.33, 0.430)))):
            p, n = crown(0, y) if y < -0.10 else surface_point(body, (0, y, 2.4), (0, y, 0.2))
            n = (n + Z * 0.5 + Y * 0.25).normalized()
            o = blade("Plate%d" % i, [p - n * 0.06 + n * (h + 0.06) * t for t in (0, 0.33, 0.67, 1.0)], h * (0.32 if d["plates"] == "back" else 0.56), 0.052, lambda t, w=0.45 if d["plates"] == "back" else 0.80: (w + (1 - w) * ease(t, 0.0, 0.5)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.44) / 0.56) ** 2.0)), X)
            SHOW[o.name] = tips(p, h, *((0.30, 0.72) if d["plates"] == "back" else (0.30, 0.95)))
            parts.append(repaint(o, (0, 0, 0) if d["plates"] == "back" else ACCENT))
        for i, t in enumerate((0.13, 0.41, 0.66) if d["plates"] == "back" else (0.14, 0.38, 0.60)):
            p, n, h = on_tail(t), (over(t) + along(t) * 0.25).normalized(), 0.360 - 0.070 * i if d["plates"] == "back" else 0.350 - 0.075 * i
            o = blade("TailPlate%d" % i, [p - n * 0.05 + n * (h + 0.05) * u for u in (0, 0.33, 0.67, 1.0)], h * (0.34 if d["plates"] == "back" else 0.56), 0.042, lambda t, w=0.45 if d["plates"] == "back" else 0.80: (w + (1 - w) * ease(t, 0.0, 0.5)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.44) / 0.56) ** 2.0)), X)
            SHOW[o.name] = tips(p, h, *((0.30, 0.72) if d["plates"] == "back" else (0.30, 0.95)))
            kids.append((repaint(o, (0, 0, 0) if d["plates"] == "back" else ACCENT), tail))
    return parts, kids


def riff_crest(body, kind):
    parts = []
    for i, (at, way, curl, much, long, wide) in enumerate(CRESTS.get(kind, ())):
        p, n = surface_point(body, (*at, 2.4), (*at, 0.5))
        way, curl, q = Vector(way).normalized(), Vector(curl).normalized(), p - n * 0.06
        flat = X if abs(at[0]) < 0.01 else Vector((math.copysign(0.9, at[0]), 0.1, 0.55))
        o = blade("Crest%d" % i, [q + way * long * t + curl * long * much * t * t for t in (0, 0.25, 0.5, 0.75, 1.0)], wide, 0.062, soft_tip, flat)
        SHOW[o.name] = lambda v, a=p, L=long: 0.9 * ease((v - a).length, L * 0.42, L * 0.98)
        parts.append(repaint(o, ACCENT))
    if kind == "fluff":   # a cloud of little puffs from its brow to its neck
        for i, (x, y, size) in enumerate(((0, -0.60, 0.098), (0, -0.49, 0.125), (0, -0.36, 0.132), (0, -0.23, 0.122), (0, -0.13, 0.100), (-0.115, -0.53, 0.090), (0.115, -0.53, 0.090), (-0.135, -0.40, 0.105), (0.135, -0.40, 0.105), (-0.130, -0.26, 0.098), (0.130, -0.26, 0.098))):
            p, n = surface_point(body, (x, y, 2.4), (x, y, 0.5))
            o = lump("Crest%d" % i, p + n * size * 0.38, (size, size, size * 0.96))
            SHOW[o.name] = lambda v, a=p, m=n, k=size: 0.9 * ease((v - a).dot(m), k * 0.65, k * 1.5)
            parts.append(repaint(o, ACCENT))
    return parts


def chest_fluff(body, up, small=1.0):
    """His fluffy chest: round-tipped tufts lying over each other, down from under its chin."""
    tufts = []
    for row, (z, half, count, L, W) in enumerate(((0.50, 26, 3, 0.25, 0.092), (0.60, 52, 5, 0.27, 0.098), (0.70, 84, 6, 0.27, 0.104))):
        for i in range(count):
            a = math.radians(-half + 2 * half * i / (count - 1))
            hit, n = surface_point(body, Vector((math.sin(a) * 0.8, -0.24 - math.cos(a) * 0.8, z + up)), Vector((0, -0.24, z + up)))
            if hit.y < -0.52 or not hit:   # (that's its chin)
                hit, n = surface_point(body, Vector((math.sin(a) * 0.8, -0.24 - math.cos(a) * 0.8, z + up - 0.07)), Vector((0, -0.24, z + up - 0.07)))
            way = (Vector((math.sin(a) * 0.35, 0.45 * abs(math.sin(a)) ** 2, -1.0)) + n * (0.30 + 0.03 * row)).normalized()
            p, long = hit - n * 0.040 + Z * 0.05, L * small * (1.0 - 0.12 * (i % 2))
            tufts.append(repaint(blade("Tuft", [p + way * long * t - n * 0.03 * t * t for t in (0, 0.33, 0.67, 1.0)], W * (0.5 + 0.5 * small), 0.050, lambda t: (0.70 + 0.30 * ease(t, 0.0, 0.35)) * max(0.0, 1 - max(0.0, (t - 0.38) / 0.62) ** 2.3) ** 0.62, n), ACCENT))
    return join("Ruff", tufts)


def curl(p, way, toward, long, turn, n=9):
    """A line that sets off one way and bends round toward another, turning (radians) in all."""
    way = Vector(way).normalized()
    axis, pts = way.cross(Vector(toward)).normalized(), [Vector(p)]
    for i in range(n):
        pts.append(pts[-1] + Matrix.Rotation(turn * (i + 0.5) / n, 3, axis) @ way * long / n)
    return pts


def neck_locks(style, body, go, legs):
    """The manes to pick from. Round the neck: g is 0 up the back of it, pi under the chin, + on the dino's left."""
    parts = []
    neck = Vector((0, -0.62, 0.785)).normalized()
    side = neck.cross(X).normalized()
    side = side if side.y > 0 else -side
    c0 = Vector((0, -0.235, 0.845)) + go * 0.6

    def spot(step, g):
        out, c = X * math.sin(g) + side * math.cos(g), c0 + neck * step
        hit, n = surface_point(body, c + out * 0.9, c)
        return hit, out

    def add(pts, wide, thick, face_to, long, a=0.35, b=0.95, shape=soft_tip, color=(0, 0, 0)):
        o = repaint(blade("Lock%02d" % len(parts), pts, wide, thick, shape, face_to), color)
        SHOW[o.name] = lambda v, q=Vector(pts[0]): 0.95 * ease((v - q).length, long * a, long * b)
        parts.append(o)

    def lay(pts, out, lift, upto=1.0):
        """The same line, kept on top of its chest and shoulders."""
        done, by = [pts[0]], 0.0
        for i, q in enumerate(pts[1:], 1):
            if i / (len(pts) - 1) <= upto:
                hits = [surface_point(o, q + out * 0.5, q - out * 0.2)[0] for o in [body] + legs]
                by = max([by * 0.5] + [(h - q).dot(out) + lift for h in hits if h is not None])
            done.append(q + out * by)
        return done

    def bib(rows, open_=0.75):
        """Rows of places over its chest, from low to high: (how far up its neck, how many, how far round each way, how long).
        Gives each its row, number, place, way out, way down over its body, how far round to the side (0 to 1), length."""
        for row, (step, count, half, long) in enumerate(rows):
            for i in range(count):
                a = half * (2 * i / (count - 1) - 1)
                p, out = spot(step, math.pi + a)
                if p:
                    yield row, i, p, out, (out * open_ - neck).normalized(), abs(a) / math.pi, long

    if style == "wave":   # (each sets off down its chest, then rolls out and up, foam at its end)
        for row, i, p, out, way, round_, long in bib(((-0.225, 5, 1.05, 0.36), (-0.105, 6, 1.45, 0.38), (0.010, 5, 1.80, 0.36)), 0.42):
            if row == 2 and round_ < 0.2:   # (its chin is there)
                continue
            line = lay(curl(p - out * 0.05, way, out + neck * 0.3, long, 2.3), out, 0.03, 0.5)
            add(line, 0.150, 0.080, out, 9, 1, 2, lambda t: (0.80 + 0.20 * ease(t, 0, 0.4)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.62) / 0.38) ** 2.3)))
            L = line_through(line, count=40)
            o = parts[-1]
            for a in list(o.data.color_attributes):
                o.data.color_attributes.remove(a)
            paint(o, lambda v, n, L=L: (0.0, 0.0, ease(min(range(len(L)), key=lambda q: (L[q] - v).length) / (len(L) - 1), 0.44, 0.66), 1.0))
            SHOW[o.name] = lambda v, L=L: 0.75 * ease(min(range(len(L)), key=lambda q: (L[q] - v).length) / (len(L) - 1), 0.80, 1.0)

    def tiers(rows, color, dome=0.0, fade=None):
        """Soft scalloped sheets draped one over another, low to high: (how far up its neck, how far round each way, how long,
        how far it stands out, scallops). color(tier, p, how far down it (0 to 1), how near a scallop's middle (m)): accent."""
        for tier, (step, half, long, open_, lobes) in enumerate(rows):
            A, B, D = [], [], []
            for a in np.linspace(-half, half, 25):
                p, out = spot(step, math.pi + float(a))
                A.append(p - out * 0.03)
                B.append(p + (out * open_ - neck).normalized() * long)
                D.append((out + neck * 0.5).normalized() * dome)
            o = repaint(fan("Tier%d" % tier, A, B, lobes, 0.036, deep=0.26, moon=9, N=132, M=16, dome=line_through(D, count=133) if dome else None), ACCENT)
            La, Lb = line_through(A, count=133), line_through(B, count=133)
            mids = [La[int(132 * (k + 0.5) / lobes)].lerp(Lb[int(132 * (k + 0.5) / lobes)], 0.70) for k in range(lobes)]
            if fade:
                for a in list(o.data.color_attributes):
                    o.data.color_attributes.remove(a)
                bpy.context.view_layer.update()   # (so paint knows where it is)
                blend = lambda w: 0.4 + 0.2 * (0.5 - math.sin(math.asin(1 - 2 * w) / 3))   # (undoes the dino shader's crisp edge, smoothstep(0.4, 0.6))
                paint(o, lambda v, n, La=La, f=long: (0.0, 0.0, blend(fade(min((v - q).length for q in La) / f)), 1.0))
            SHOW[o.name] = lambda v, La=La, f=long, m=mids, t=tier: color(t, min((v - q).length for q in La) / f, min((v - q).length for q in m))
            parts.append(o)

    if style == "cape":
        tiers(((-0.170, 1.60, 0.30, 0.50, 7), (-0.030, 1.95, 0.27, 0.80, 7)), lambda t, down, near: 0.95 * ease(down, 0.42, 0.92))
    if style == "brolly":   # (its main color at the neck, a middle one, then the pale of its wings)
        tiers(((-0.150, 1.60, 0.34, 1.05, 7), (-0.020, 2.10, 0.36, 1.90, 8)), lambda t, down, near: 0.0, dome=0.050,
              fade=lambda down: 0.5 * ease(down, 0.16, 0.50) + 0.5 * ease(down, 0.62, 0.97))
    if style == "drops":   # (each feather with a round drop of color, like a peacock's)
        tiers(((-0.240, 1.25, 0.26, 0.46, 5), (-0.140, 1.60, 0.27, 0.62, 6), (-0.030, 1.95, 0.26, 0.82, 7)), lambda t, down, near: 0.95 * ease(near, 0.060, 0.040))
    if style == "bands":
        tiers(((-0.285, 1.10, 0.19, 0.42, 6), (-0.215, 1.35, 0.19, 0.50, 7), (-0.140, 1.60, 0.19, 0.60, 8), (-0.065, 1.80, 0.18, 0.72, 8), (0.000, 1.95, 0.15, 0.86, 9)), lambda t, down, near: 0.90 if t % 2 == 0 else 0.0)
    if style == "puff":
        for row, (step, count, size) in enumerate(((-0.200, 10, 0.150), (-0.075, 11, 0.150), (0.045, 10, 0.138))):
            for i in range(count):
                g = math.tau * (i + 0.5 * (row % 2)) / count
                p, out = spot(step, g)
                if not p or (row == 2 and abs(math.remainder(g, math.tau)) > 2.2):   # (not under its chin)
                    continue
                k = size * (1.0 + 0.13 * math.sin(i * 2.7 + row * 2))
                o = lump("Puff%d_%d" % (row, i), p + out * k * 0.30, (k, k, k * 0.95))
                SHOW[o.name] = lambda v, a=p + out * k * 0.30, m=(out * 0.5 - neck).normalized(), q=k: 0.60 * ease((v - a).dot(m), q * 0.15, q * 1.05)
                parts.append(repaint(o, ACCENT))
    if style == "wind":
        for row, i, p, out, way, round_, long in bib(((-0.265, 7, 1.35, 0.38), (-0.165, 7, 1.60, 0.44), (-0.065, 9, 1.90, 0.46), (0.020, 6, 2.00, 0.44)), 0.5):
            if row == 3 and round_ < 0.2:
                continue
            go_ = Y * 1.0 - Z * 0.30 + X * 0.9 * max(-1.0, min(1.0, out.x * 4))
            go_ = ((go_ - out * go_.dot(out)).normalized() + out * 0.15).normalized()
            add(lay([p - out * 0.05 + go_ * long * t + Z * 0.05 * t * t for t in np.linspace(0, 1, 7)], out, 0.016 + 0.010 * row), 0.108, 0.052, out, long, 0.42, 0.95, soft_tip, ACCENT)
    return parts


def quill(name, pts, wide, thick, face_to, at=None):
    """A feather along a curve, widest in the middle, to a soft point."""
    if RIFF:
        return blade(name, pts, wide * 0.92, thick * 1.25, soft_tip, face_to, at=at)
    return blade(name, pts, wide, thick, lambda t: max(0.03, (0.50 + 0.50 * ease(t, 0.0, 0.38)) * max(0.0, 1 - max(0.0, (t - 0.38) / 0.62) ** 1.7) ** 0.8), face_to, at=at)


def ridge(name, stations, thick, at, waves=0):
    """A soft fin standing on a line of (foot, way up, how high)."""
    F, U = line_through([s[0] for s in stations], count=60), [s[1] for s in stations]
    n, rings = len(F) - 1, []
    for i, p in enumerate(F):
        q = i / n * (len(stations) - 1)
        j, f = min(int(q), len(stations) - 2), q - min(int(q), len(stations) - 2)
        f = f * f * (3 - 2 * f)
        up = U[j].lerp(U[j + 1], f).normalized()
        h = max(0.004, stations[j][2] * (1 - f) + stations[j + 1][2] * f) * (1 - (0.17 * (1 - abs(math.sin(math.pi * waves * i / n)) ** 0.7) if waves else 0))
        c = p + up * (h * 0.5 - 0.02)
        rings.append([c + up * math.cos(a) * (h * 0.5 + 0.02) + X * math.sin(a) * thick * (0.62 - 0.38 * math.cos(a)) * min(1.0, h / 0.06) for a in (math.tau * k / 24 for k in range(24))])
    return loft(name, rings, Vector(at))


def fan(name, inner, outer, lobes, thick, at=None, deep=0.24, moon=7, N=64, M=12, dome=None):
    """Feathers side by side as one soft leaf with a scalloped edge. inner: the line it grows from;
    outer: where its tips reach, end by end."""
    A, B = line_through(inner, count=N + 1), line_through(outer, count=N + 1)
    rings = []
    for i in range(N + 1):
        u = i / N
        n = (A[min(N, i + 1)] - A[max(0, i - 1)]).cross(B[i] - A[i]).normalized()
        far = (1 - deep + deep * abs(math.sin(math.pi * lobes * u)) ** 0.62) * max(0.02, 1 - abs(2 * u - 1) ** moon) ** 0.5
        side = lambda v, k: A[i].lerp(B[i], v * far) + (dome[i] * 4 * v * far * (1 - v * far) if dome else Vector()) + n * k * thick * math.sqrt(max(0.0, 1 - v ** 3)) * max(0.05, 1 - abs(2 * u - 1) ** 5) ** 0.5
        vs = [math.sin(j / M * math.pi / 2) for j in range(M + 1)]
        rings.append([side(v, 1) for v in vs[:-1]] + [side(1.0, 0)] + [side(v, -1) for v in reversed(vs[:-1])])
    return loft(name, rings, Vector(at) if at is not None else A[N // 2])


def lump(name, at, radii, axes=(X, Y, Z)):
    """A smooth, round bump."""
    bm = bmesh.new()
    turn = Matrix(axes).transposed()
    for v in bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)["verts"]:
        v.co = turn @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    o = bm_object(name, bm, Vector(at))
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    return o


def build(kind):
    global HEAD, FLY_HEAD
    d = KINDS[kind]
    SHOW.clear(), NAIL.clear()
    clear_scene()
    up, go = d.get("lift", 0.0), Vector((0, *d.get("move", (0, 0)))) + Vector((0, 0, d.get("lift", 0.0)))
    S = copy.deepcopy(BASE)
    S.update({k: copy.deepcopy(v) for k, v in d.items() if k in BASE and k != "frame"})
    S["frame"].update(copy.deepcopy(d.get("frame", {})))
    if RIFF and kind == "today":
        S.update(copy.deepcopy(RIFF_TAIL), crest=())
    raised = lambda c, by=Vector((0, 0, up)): tuple(Vector(c) + by)
    F = S["frame"]
    for k in ("torso", "chest", "chest_low", "rump_low", "shoulders"):
        F[k] = (raised(F[k][0]), F[k][1])
    F["more"] = tuple((raised(c), r) for c, r in F["more"])
    F["neck"] = tuple((raised(c, go * 0.7), r) for c, r in F.get("neck", BABY["neck"]))
    F["speckles"] = tuple((y, z + up, r) for y, z, r in F["speckles"])
    F["hip_z"] += up
    for k in ("skull", "dome", "nape", "jaw", "snout", "nose", "head"):
        S[k] = raised(S[k], go) if k == "head" else (raised(S[k][0], go), S[k][1])
    S["tail_base"], S["tail_tip"] = raised(S["tail_base"]), raised(S["tail_tip"])
    S["shoulder"] = (S["shoulder"][0], S["shoulder"][1] + up)
    S["crest"] = tuple(((x, y + go.y), w, L, W) for (x, y), w, L, W in S["crest"])
    FLY.clear(), FLY.update(S)
    FLY_HEAD = [FLY[k] for k in ("skull", "dome", "nape", "jaw", "snout", "nose")]
    ANGEL.clear(), ANGEL.update(copy.deepcopy(WINGS)), ANGEL.update(d.get("wing", {}))
    HEAD = Vector(S["head"])
    root = empty("Dino", (0, 0, 0))
    body = dino_body("flyno")
    parts, kids, legs = [body], [], {}   # (kids: part, what it moves with)
    for k, (x, y) in frame_of("flyno")["legs"].items():
        legs[k] = dino_leg("Leg" + k, (x, y, F["hip_z"]), "flyno")
    parts += legs.values()
    tail = dino_tail(S)
    parts.append(tail)
    a, tip, bend = Vector(S["tail_base"]), Vector(S["tail_tip"]) - Vector(S["tail_base"]), Vector(S["tail_bend"])
    mid = lambda t: a + tip * t + bend * math.sin(math.pi * t)
    along = lambda t: (mid(min(1.0, t + 0.02)) - mid(max(0.0, t - 0.02))).normalized()
    over = lambda t: X.cross(along(t)).normalized() * (1 if X.cross(along(t)).z > 0 else -1)
    fat = lambda t: float(np.interp(t, (0, 0.33, 0.62, 0.86, 1), S["tail_r"]))
    bpy.context.view_layer.update()
    top = lambda y: surface_point(body, (0, y, 2.4), (0, y, 0.2))
    ends = lambda p0, far, near=0.06: (lambda p: ease((p - Vector(p0)).length, near, far))
    near_line = lambda L, a_, b_: (lambda p: ease(min((p - q).length for q in L), a_, b_))

    lit = []
    for y, z, r in d.get("dots", []):
        for s in (-1, 1):
            hit, _ = surface_point(body, (s * 0.9, y, z + up), (0, y, z + up))
            if hit:
                lit.append((hit, (0.10, r, r)))
    if lit:
        SHOW["Body"] = lambda p: max(ease(math.sqrt(sum(((p[i] - c[i]) / r[i]) ** 2 for i in range(3))), 1.22, 0.78) for c, r in lit)

    if d.get("web"):   # big webbed feet
        for k, (x, y) in F["legs"].items():
            o = lump("Web" + k, (x, y - 0.095, 0.024), (0.150, 0.135, 0.022))
            SHOW[o.name] = lambda p: 0.55
            kids.append((o, legs[k]))
    if d.get("paddle"):   # a flat, scalloped paddle, its ball at the end
        for s, n in ((-1, "L"), (1, "R")):
            line = [mid(t) + Vector((s * 0.015, 0, 0)) for t in (0.42, 0.66, 0.97)]
            o = fan("Paddle" + n, line, [mid(0.48) + Vector((s * 0.235, 0, 0.0)), mid(0.76) + Vector((s * 0.340, 0, 0.0)), mid(1.03) + Vector((s * 0.200, 0, 0.0))], 3, 0.032, deep=0.20)
            SHOW[o.name] = near_line(line_through(line), 0.03, 0.24)
            kids.append((o, tail))

    if d.get("slick"):   # its crest, wet and combed back: hugging its head, flicking up at the ends
        for i, (x, y, long, w) in enumerate(((0.0, -0.52, 0.66, 0.105), (-0.135, -0.44, 0.56, 0.088), (0.135, -0.44, 0.56, 0.088))):
            pts = []
            for t in (0, 0.25, 0.5, 0.72):
                q = Vector((x * (1 + 0.25 * t), y + go.y + long * t, 0))
                hit, n = surface_point(body, (q.x, q.y, 2.4), (q.x, q.y, 0.3))
                pts.append((hit + n * (0.012 if t else -0.03)))
            pts[-1].z = max(pts[-1].z, pts[-2].z - 0.085)
            pts.append(pts[-1] + Vector((x * 0.25, long * 0.27, -0.005)))
            pts.append(pts[-1] + Vector((x * 0.15, long * 0.16, 0.055)))
            o = blade("Slick%d" % i, pts, w, 0.044, lambda t: (0.62 + 0.38 * ease(t, 0.0, 0.40)) * max(0.0, 1 - max(0.0, (t - 0.45) / 0.55) ** 2.0) ** 0.8, (x * 3.0, 0, 1))
            SHOW[o.name] = ends(pts[0], long * 0.92, long * 0.22)
            parts.append(o)

    if d.get("plumes"):   # a tall crest it can fan out, like a cockatoo's: each feather curling back to a colored tip
        for i in range(6):
            f = i / 5
            y = -0.56 + 0.40 * f
            p, n = surface_point(body, (0, y + go.y, 2.4), (0, y + go.y, 0.5))
            p = p - n * 0.05
            g = math.radians(84 - 104 * f)   # (up in front, straight back behind)
            long = (0.27, 0.38, 0.47, 0.52, 0.50, 0.42)[i]
            way, curl = Vector((0, math.cos(g), math.sin(g))), Vector((0, math.sin(g), -math.cos(g)))
            o = blade("Plume%d" % i, [p + way * long * t + curl * long * 0.30 * t * t for t in (0, 0.33, 0.67, 1.0)], 0.068, 0.036, lambda t: (0.55 + 0.45 * ease(t, 0.35, 0.74)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.66) / 0.34) ** 2.2)), X)
            SHOW[o.name] = ends(p, long * 0.96, long * 0.46)
            parts.append(o)
    if d.get("ribbons"):   # two long ribbons from its tail, each to a round tip
        for s, n in ((-1, "L"), (1, "R")):
            p = mid(0.52) + Vector((s * fat(0.52) * 0.55, 0, 0))
            pts = [p, p + Vector((s * 0.130, 0.18, 0.015)), p + Vector((s * 0.235, 0.42, 0.075)), p + Vector((s * 0.300, 0.66, 0.215)), p + Vector((s * 0.300, 0.80, 0.420))]
            o = blade("Ribbon" + n, pts, 0.115, 0.034, lambda t: (0.58 + 0.42 * ease(t, 0.55, 0.84)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.84) / 0.16) ** 2.2)), (s * 0.55, -0.15, 0.85))
            SHOW[o.name] = lambda p, q=pts: ease(p.y + p.z * 0.6 - q[2].y - q[2].z * 0.6, 0.02, 0.34)
            kids.append((o, tail))
    if d.get("ribbons") or d.get("tipped"):
        for w in ("L", "R"):   # its wings' tips are colored
            SHOW["Wing%s_big" % w] = lambda p: ease((p - HEAD * 0.0 - Vector((0.0, -0.05, 0.75))).length, 0.60, 0.92)

    if d.get("mohawk"):   # fuzz standing in a crest from its brow to its hips, swept back
        ys = np.linspace(-0.60, 0.42, 15)
        for i, y in enumerate(ys):
            f = i / (len(ys) - 1)
            y = float(y) + go.y * (1 - f)
            p, n = top(y)
            n = (n + Z).normalized()
            k = float(np.interp(f, (0, 0.16, 0.36, 0.52, 1), (0.60, 1.0, 1.05, 0.85, 0.55)))
            way, q = (n * 0.62 + Y * (0.80 + 0.25 * f)).normalized(), p - n * 0.05
            o = quill("Fuzz%d" % i, [q + way * 0.42 * k * t + (Y * 0.10 - n * 0.02) * k * t * t for t in (0, 0.33, 0.67, 1.0)], 0.080 * k, 0.036, X)
            SHOW[o.name] = ends(p, 0.36 * k, 0.10)
            parts.append(o)
        for i, t in enumerate((0.08, 0.22, 0.36, 0.50, 0.64)):
            p, k = mid(t) + over(t) * fat(t) * 0.6, 0.62 - 0.05 * i
            way = (along(t) + over(t) * 0.45).normalized()
            o = quill("TailFuzz%d" % i, [p + way * 0.36 * k * u for u in (0, 0.33, 0.67, 1.0)], 0.078 * k, 0.032, X)
            SHOW[o.name] = ends(p, 0.22 * k, 0.05)
            kids.append((o, tail))
    if d.get("rings"):
        rel = lambda p: max(0.0, min(1.0, (p - a).dot(tip) / tip.length_squared))
        SHOW["Tail"] = lambda p: max([ease(abs(rel(p) - r), 0.052, 0.030) for r in d["rings"]] + [ease(rel(p), 0.90, 0.96)])
    if d.get("heels"):   # little wings at its heels
        for k, (x, y) in F["legs"].items():
            s = -1 if x < 0 else 1
            for i, (dz, long) in enumerate(((0.225, 0.150), (0.175, 0.175), (0.130, 0.140))):
                p = Vector((x + s * 0.050, y + 0.035, dz))
                way = Vector((s * 0.30, 0.86, 0.78 - 0.40 * i)).normalized()
                o = quill("Heel%s%d" % (k, i), [p + way * long * 1.25 * u for u in (0, 0.33, 0.67, 1.0)], 0.046, 0.026, (s * 0.95, -0.3, 0.0))
                SHOW[o.name] = ends(p, long * 0.9, 0.03)
                kids.append((o, legs[k]))

    if d.get("mane"):   # a great shaggy mane round its neck, from behind its cheeks down over its shoulders and chest
        neck = Vector((0, -0.62, 0.785)).normalized()   # (which way the neck runs, up to its head)
        side = neck.cross(X).normalized()
        side = side if side.y > 0 else -side   # (straight back and up)
        c0 = Vector((0, -0.235, 0.845)) + go * 0.6
        for row, (step, count, long, wide, open_) in enumerate(((-0.190, 13, 0.340, 0.124, 0.75), (-0.080, 13, 0.350, 0.128, 1.05), (0.030, 12, 0.340, 0.124, 1.50), (0.130, 11, 0.300, 0.118, 2.60))):
            for i in range(count):
                g = math.tau * (i + 0.5 * (row % 2)) / count
                out = X * math.sin(g) + side * math.cos(g)
                c = c0 + neck * step
                hit, n = surface_point(body, c + out * 0.9, c)
                if not hit:
                    continue
                front = 0.5 - 0.5 * math.cos(g)
                if row == 3 and abs(math.remainder(g, math.tau)) > 1.75:   # (not under its chin)
                    continue
                k = (1.0 - 0.26 * front) * (1.0 + 0.10 * math.sin(i * 2.4 + row))   # (shorter under its chin; no two the same)
                way = (out * open_ * (1.0 + 1.1 * (1 - front) ** 2) - neck).normalized()   # (standing up behind its head, lying down its chest)
                p = hit - out * 0.06
                o = quill("Mane%d_%d" % (row, i), [p + way * long * k * t - neck * 0.10 * long * t * t for t in (0, 0.33, 0.67, 1.0)], wide * k, 0.060, (neck * 0.9 + out * (0.2 + front)) if front < 0.6 else out)
                SHOW[o.name] = ends(p, long * k * 1.02, long * k * 0.50)
                parts.append(o)
        for i, (x, y, w, long) in enumerate(((0.0, -0.53, (0, 0.10, 1.0), 0.24), (0.0, -0.42, (0, 0.45, 0.90), 0.33), (0.0, -0.29, (0, 0.80, 0.60), 0.34), (-0.12, -0.42, (-0.50, 0.40, 0.80), 0.26), (0.12, -0.42, (0.50, 0.40, 0.80), 0.26))):   # its crest, thick as a crown
            p, n = surface_point(body, (x, y + go.y, 2.4), (x, y + go.y, 0.5))
            w = Vector(w).normalized()
            o = quill("Crown%d" % i, [p - n * 0.05 + w * long * t + Y * 0.06 * t * t for t in (0, 0.33, 0.67, 1.0)], 0.098, 0.052, X if abs(x) < 0.01 else Vector((x, 0, 0)).cross(Y).normalized() + Vector((1, 0, 0)))
            SHOW[o.name] = ends(p, long * 0.95, long * 0.40)
            parts.append(o)
    if d.get("locks"):
        parts += neck_locks(d["locks"], body, go, list(legs.values()))
    if d.get("boots"):   # and feather boots
        for k, (x, y) in F["legs"].items():
            for i in range(9):
                g = math.tau * i / 9
                out = Vector((math.sin(g), math.cos(g), 0))
                p = Vector((x, y - 0.005, 0.255)) + out * F["leg_r"] * 0.80
                o = quill("Boot%s%d" % (k, i), [p + (out * 0.40 - Z).normalized() * 0.175 * t for t in (0, 0.33, 0.67, 1.0)], 0.062, 0.036, out)
                SHOW[o.name] = ends(p, 0.15, 0.05)
                kids.append((o, legs[k]))

    fly_crest(body)
    if RIFF:
        parts += riff_crest(body, "swoop" if d.get("swoops") else RIFF)
        if d.get("dragon"):
            more, on = dragon_parts(d, body, legs, tail, go, mid, along, over, fat)
            parts += more
            kids += on
        if not d.get("mane") and not d.get("bare"):
            parts.append(chest_fluff(body, up, {"swim": 0.80, "run": 0.86}.get(kind.split("_")[0], 1.0)))
    for e in dino_eyes(body, S):
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for side_ in ("L", "R"):
        if STYLE:
            parts.append(soft_wing(side_, body, S, kind))
            continue
        for w in dino_wings(side_, body, S):
            if w.name.endswith("_big"):
                parts.append(w)
            else:
                bpy.data.objects.remove(w, do_unlink=True)
    bpy.context.view_layer.update()
    for o, on in kids:
        parent_keep(o, on)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    name = kind + ("_" + (RIFF or STYLE) if STYLE else "")
    export(root, name + ".glb")
    path = os.path.join(OUT, name + ".glb")
    accents.add(path, "flyno")
    g = accents.Glb(path)
    at = accents.places(g.j["nodes"])
    for i, n in enumerate(g.j["nodes"]):
        if (n["name"] in SHOW or n["name"] in NAIL) and "mesh" in n:
            for prim in g.j["meshes"][n["mesh"]]["primitives"]:
                W = g.read(prim["attributes"]["POSITION"]).astype(float) + at[i]
                P = [Vector((x, -z, y)) for x, y, z in W]
                show, nail = (np.array([f[n["name"]](p) if n["name"] in f else 0.0 for p in P], float) for f in (SHOW, NAIL))
                if n["name"] == "Body" and "TEXCOORD_0" in prim["attributes"]:   # (the crest keeps its own)
                    was = g.read(prim["attributes"]["TEXCOORD_0"]).astype(float)
                    show, nail = np.maximum(show, was[:, 0]), np.maximum(nail, was[:, 1])
                g.put(prim, np.stack([show, nail], 1))
    g.write(path)
    print("MADE", name)


for kind in [a for a in sys.argv[sys.argv.index("--") + 1:] if not a.startswith("--")] or KINDS if "--" in sys.argv else KINDS:
    build(kind)
