"""Concept only: the Run flyno with the colors of the Swim one's mane (its own color, one between, then the pale of
its wings). Builds each draft in a throwaway copy of the model tools, so the game's own flyno stays as it is.
python concepts/flyno_run_fade/make_concept.py BLENDER WORK_FOLDER [drafts]   -> models/run_<draft>.glb
a, b, c: that fade; d, e, f: two colors, softer where they meet. F is in the game now, so this no longer fits the
current tools: it's kept as a record of the drafts."""
import os, shutil, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "godot")
FADE = '''
    blend_ = lambda w: 0.4 + 0.2 * (0.5 - math.sin(math.asin(1 - 2 * min(max(w, 0.0), 1.0)) / 3))
    steps_ = lambda d, a=0.16, b=0.50, c=0.62, e=0.97: 0.5 * ease(d, a, b) + 0.5 * ease(d, c, e)   # own color, one between, pale
    faded = lambda p0, long, *at: (lambda v, q=Vector(p0): blend_(steps_((v - q).length / long, *at)))
'''
ROWS5 = "((-0.285, 1.10, 0.19, 0.42, 6), (-0.215, 1.35, 0.19, 0.50, 7), (-0.140, 1.60, 0.19, 0.60, 8), (-0.065, 1.80, 0.18, 0.72, 8), (0.000, 1.95, 0.15, 0.86, 9))"
ROWS3 = "((-0.255, 1.20, 0.27, 0.46, 6), (-0.130, 1.62, 0.28, 0.62, 7), (0.000, 1.95, 0.27, 0.90, 8))"
OLD = 'out.append(tiers("Bands", ' + ROWS5 + ', lambda t, d: 0.90 if t % 2 == 0 else 0.0))'
FEATHERS = [   # its crest, tail and heels too
    ('0.080 * k, 0.036, X, tips(p, 0.36 * k, 0.10), hard=name == "MohawkTop")', '0.080 * k, 0.036, X, lambda v: 0.0, hard=name == "MohawkTop", tone=faded(p, 0.42 * k, 0.20, 0.50, 0.60, 0.95))'),
    ('0.078 * k, 0.032, X, tips(p, 0.22 * k, 0.05))', '0.078 * k, 0.032, X, lambda v: 0.0, tone=faded(p, 0.34 * k, 0.20, 0.50, 0.60, 0.95))'),
    ('(s * 0.95, -0.3, 0.0), tips(p, long * 0.9, 0.03))', '(s * 0.95, -0.3, 0.0), lambda v: 0.0, tone=faded(p, long * 1.2, 0.20, 0.50, 0.60, 0.95))'),
]
B = 'out.append(tiers("Bands", ' + ROWS3 + ', lambda t, d: 0.0, fade=lambda d: steps_(d, 0.34, 0.60, 0.70, 0.98)))'
TWO = 'own_ = lambda t: 0.90 if t % 2 == 0 else 0.0\n        out.append(tiers("Bands", ' + ROWS5 + ', (lambda t, d: HOW)))'
DRAFTS = {
    "a": [(OLD, 'out.append(tiers("Bands", ' + ROWS5 + ', lambda t, d: 0.0, fade=lambda d, v=None: 0.0))'), ("fade(d(v))", "steps_(-(v - c0).dot(neck), -0.02, 0.15, 0.20, 0.38)")],
    "b": [(OLD, B)],
    "c": [(OLD, B)] + FEATHERS,
    # Today's two colors again, softer where they meet (t: which frill, d: how far down it; the last fifth or so shows).
    "d": [(OLD, TWO.replace("HOW", "own_(t) + (own_(t + 1) - own_(t)) * 0.55 * ease(d, 0.70, 1.0)"))],   # each frill's edge goes halfway to the next one's color
    "e": [(OLD, TWO.replace("HOW", "own_(t + 1) + (own_(t) - own_(t + 1)) * (1.0 if t == 4 else ease(d, 0.58, 0.92))"))],   # each starts in the color of the one above and melts into its own
    "f": [(OLD, TWO.replace("HOW)))", "HOW), fade=lambda d: 1.0))").replace("HOW", "(own_(t) * ease(d, 0.10, 0.62) if t == 4 else own_(t + 1) + (own_(t) - own_(t + 1)) * ease(d, 0.58, 0.92))")),   # …and the top one out of its neck
          ("blend(fade(d(v)))", "blend(ease(d(v), 0.10, 0.62) if t == 4 else 1.0)"), ("tone=(lambda v, d=down:", "tone=(lambda v, t=tier, d=down:")],
}


def main():
    blender, work = sys.argv[1], sys.argv[2]
    os.makedirs(os.path.join(HERE, "models"), exist_ok=True)
    jobs = []
    for k in sys.argv[3:] or DRAFTS:
        d = os.path.join(work, "fade_" + k)
        shutil.copytree(os.path.join(GODOT, "tools"), os.path.join(d, "tools"), dirs_exist_ok=True, ignore=shutil.ignore_patterns("__pycache__", "squeeze"))
        os.makedirs(os.path.join(d, "models"), exist_ok=True)
        for f in os.listdir(os.path.join(GODOT, "models")):
            if f.endswith(".json"):
                shutil.copy(os.path.join(GODOT, "models", f), os.path.join(d, "models"))
        p = os.path.join(d, "tools", "flyno_evolutions.py")
        s = open(p, encoding="utf-8").read()
        mark = "    # Round its neck: g is 0 up the back of it"
        for was, now in [(mark, FADE + mark)] + DRAFTS[k]:
            assert s.count(was) == 1, (k, was, s.count(was))
            s = s.replace(was, now)
        open(p, "w", encoding="utf-8").write(s)
        jobs.append((k, d, subprocess.Popen([blender, "-b", "--factory-startup", "--python-exit-code", "1", "--python", os.path.join(d, "tools", "make_models.py"), "--", "--only=flyno"],
                                            stdout=open(os.path.join(d, "log.txt"), "w"), stderr=subprocess.STDOUT, cwd=d)))
    for k, d, job in jobs:
        print(k, "failed: " + os.path.join(d, "log.txt") if job.wait() else "built")
        made = os.path.join(d, "models", "flyno.glb")
        if os.path.exists(made):
            shutil.copy(made, os.path.join(HERE, "models", "run_" + k + ".glb"))


main()
