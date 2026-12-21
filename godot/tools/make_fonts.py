"""Packs the game's fonts into godot/fonts/, trimmed to what the game shows.

Browsers won't let Godot use the computer's own fonts, so the web version
needs its fonts packed in: Gaegu (the hand-drawn writing), Noto Color Emoji,
and Noto Sans Symbols 2, Noto Sans Math and Noto Sans Symbols (arrows,
stars, moons, the camera buttons' ⟲ ⟳ ⌂ and other symbols). The full fonts
are big (the emoji one is 25 MB), so this keeps only the letters every name
might use plus each emoji and symbol found in the game's scripts and scenes.

The emoji and symbol fonts get Gaegu's line height (`match_line_height`):
Godot makes every line of text as tall as the tallest font behind it, and
the symbol fonts' tall lines made every label and button in the game much
taller than its writing.

Run it again after adding new emoji or symbols to the game:
    python godot/tools/make_fonts.py
The full fonts live in ../fonts_src (not in git; all SIL Open Font License:
Gaegu, Noto Color Emoji and Noto Sans Symbols 2 from Google Fonts, Noto Sans
Math and Noto Sans Symbols copied from Blender's datafiles/fonts).
Needs: pip install fonttools brotli
"""
import pathlib

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

HERE = pathlib.Path(__file__).resolve().parent.parent          # godot/
SRC = HERE.parent / "fonts_src"
DST = HERE / "fonts"

# Letters any dino name or message might use, kept whether or not they appear yet.
LETTERS = "".join(chr(c) for r in [(0x20, 0x7E), (0xA0, 0x17F), (0x2010, 0x205E)] for c in range(r[0], r[1] + 1))
# Joiners that build some emoji out of others.
JOINERS = "\u200d\ufe0f"

FONTS = [   # (full font, packed name, what goes in it)
    ("Gaegu-Regular.ttf", "gaegu.ttf", "letters"),
    ("NotoColorEmoji-Regular.ttf", "emoji.ttf", "emoji"),
    ("NotoSansSymbols2-Regular.ttf", "symbols.ttf", "symbols"),
    ("NotoSansMath-Regular.woff2", "math.ttf", "symbols"),              # ± π ← ↑ → ⟲ ⟳
    ("NotoSansSymbols-VariableFont_wght.woff2", "symbols_more.ttf", "symbols"),   # ⌂ ☽ ☾ ♪
]


def used_characters() -> set:
    chars = set()
    for pattern in ("scripts/*.gd", "scenes/*.tscn", "models/*.json"):
        for p in HERE.glob(pattern):
            chars |= set(p.read_text(encoding="utf-8", errors="ignore"))
    return {c for c in chars if ord(c) > 0x7E}


def match_line_height(font: TTFont, letters: TTFont) -> None:
    """Gives a fallback font the letters font's line height (scaled to its own
    units). Its pictures still draw full size; they just don't stretch lines."""
    k = font["head"].unitsPerEm / letters["head"].unitsPerEm
    for attr in ("ascent", "descent", "lineGap"):
        setattr(font["hhea"], attr, round(getattr(letters["hhea"], attr) * k))
    for attr in ("sTypoAscender", "sTypoDescender", "sTypoLineGap", "usWinAscent", "usWinDescent"):
        setattr(font["OS/2"], attr, round(getattr(letters["OS/2"], attr) * k))


def main() -> None:
    DST.mkdir(exist_ok=True)
    used = used_characters()
    covered = set()
    letters = TTFont(SRC / FONTS[0][0])
    letters_font = set(letters.getBestCmap())
    for src_name, dst_name, role in FONTS:
        cmap = set(TTFont(SRC / src_name).getBestCmap())
        if role == "letters":
            text = {c for c in LETTERS if ord(c) in cmap} | {c for c in used if ord(c) in cmap}
        else:
            # Emoji and symbols the letters font doesn't already have.
            text = {c for c in used if ord(c) in cmap and ord(c) not in letters_font and c not in covered}
            text |= {c for c in JOINERS if ord(c) in cmap}
        covered |= text
        opts = subset.Options()
        opts.layout_features = ["*"]      # keeps emoji made of several characters
        opts.name_IDs = ["*"]             # keeps the copyright and license notes
        opts.notdef_outline = True
        font = TTFont(SRC / src_name)
        if "SVG " in font:
            del font["SVG "]               # a second copy of the emoji pictures Godot doesn't use
        if "fvar" in font:
            font = instancer.instantiateVariableFont(font, {"wght": 400})   # just the regular weight
        sub = subset.Subsetter(opts)
        sub.populate(text="".join(sorted(text)))
        sub.subset(font)
        if role != "letters":
            match_line_height(font, letters)
        font.flavor = None                 # a plain .ttf (some sources are packed .woff2)
        font.save(DST / dst_name)
        print(f"{dst_name}: {len(text)} characters, {(DST / dst_name).stat().st_size // 1024} KB")
    missing = sorted(c for c in used - covered if c not in JOINERS)
    if missing:
        print("Not in any font (shows as a box on the web):", " ".join(f"{c} (U+{ord(c):04X})" for c in missing))


if __name__ == "__main__":
    main()
