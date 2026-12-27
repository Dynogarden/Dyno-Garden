"""Holly with a little v for a mouth (the owner's idea: the other way up from
Bramble's frown), in two versions, into models/holly_v_a.glb and holly_v_b.glb here.
blender -b --factory-startup --python concepts/fly_power_rivals/make_holly_mouths.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "..", "..", "godot", "tools", "make_top_rivals.py")
SMILE = "lambda d: (d, -0.196 + 0.042 * ((abs(d) / 7.5) ** 2 + 0.05) ** 0.5), -7.5, 7.5, 20), 0.0130)"   # (B: the owner's pick, now in the game)
MOUTHS = {
    "holly_v_a": "lambda d: (d, -0.202 + 0.056 * abs(d) / 9.5), -9.5, 9.5, 20), 0.0130)",   # (a crisp v, like the one some dinos hatch with)
    "holly_v_b": "lambda d: (d, -0.196 + 0.042 * ((abs(d) / 7.5) ** 2 + 0.05) ** 0.5), -7.5, 7.5, 20), 0.0130)",   # (smaller and softer)
}
src = open(TOOL, encoding="utf-8").read()
src = src[:src.index("only = [a.split")]
assert src.count(SMILE) == 1
for name, v in MOUTHS.items():
    g = {"__name__": "mouths", "__file__": os.path.abspath(TOOL)}
    exec(compile(src.replace(SMILE, v).replace('D.save("holly")', 'D.save("%s")' % name), TOOL, "exec"), g)
    g["OUT"] = os.path.join(HERE, "models")
    g["holly"]()
