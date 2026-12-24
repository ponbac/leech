# /// script
# dependencies = ["fonttools==4.60.1"]
# ///
"""Builds the faces next to this file from Google Fonts. Run: uv run linux/fonts/make.py"""
import hashlib, io, urllib.request
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

SOURCE = "https://raw.githubusercontent.com/google/fonts/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/"
INTER = ("inter/Inter%5Bopsz,wght%5D.ttf", "29160a80ff49ddcab2c97711247e08b1fab27a484a329ce8b813d820dc559031")
SOURCE_SERIF = ("sourceserif4/SourceSerif4%5Bopsz,wght%5D.ttf", "97b2d4da6e3cb494b5a1e66ae176914d852ccabef49e0c02c0df25f3e39aca0b")
# File names can hold any letter, so the sans face keeps Latin, Greek and Cyrillic. The serif face
# only draws "Leech" and sizes.
SANS_TEXT = "20-24F 2B0-36F 370-3FF 400-52F 1E00-1EFF 2000-206F 20A0-20BF 2100-214F 2190-21FF 2200-22FF 2318 2325 21E7 2713 2715 25A0-25FF"
SERIF_TEXT = "20-7E A0-FF 2009 202F 2212"


def fetch(source):
    path, digest = source
    data = urllib.request.urlopen(SOURCE + path).read()
    assert hashlib.sha256(data).hexdigest() == digest, path
    return data


def make(data, out, family, style, weight, size, text, features, zoom=1.0, space=0.0):
    font = instancer.instantiateVariableFont(TTFont(io.BytesIO(data)), {"opsz": size, "wght": weight})
    cut = subset.Subsetter(subset.Options(layout_features=features, name_IDs=[0, 13, 14]))
    ranges = [[int(end, 16) for end in part.split("-")] for part in text.split()]
    cut.populate(unicodes=[c for r in ranges for c in range(r[0], r[-1] + 1)])
    cut.subset(font)

    names, full = font["name"], f"{family} {style}"
    named = {i: names.getDebugName(i) for i in (0, 13, 14)}
    named |= {1: family if style == "Regular" else full, 2: "Regular", 3: full, 4: full, 5: "Version 1.0"}
    named |= {6: f"{family.replace(' ', '')}-{style}", 16: family, 17: style}
    names.names = []
    for i, value in named.items():
        names.setName(value, i, 3, 1, 0x409)
    if "STAT" in font:
        del font["STAT"]

    # The heights of a line in San Francisco and New York, so every label sits where it does on a Mac.
    em, os2, hhea = round(font["head"].unitsPerEm / zoom), font["OS/2"], font["hhea"]
    font["head"].unitsPerEm = em
    font["head"].macStyle = 0
    hhea.ascent = os2.sTypoAscender = os2.usWinAscent = round(0.952 * em)
    os2.usWinDescent = round(0.241 * em)
    hhea.descent = os2.sTypoDescender = -os2.usWinDescent
    hhea.lineGap = os2.sTypoLineGap = 0
    for char in (0x20, 0xA0):
        glyph = font.getBestCmap()[char]
        advance, left = font["hmtx"][glyph]
        font["hmtx"][glyph] = (advance + round(space * em), left)
    # The serif face is drawn heavier than Regular to match the Mac, and is still its only weight.
    os2.usWeightClass = weight if style != "Regular" else 400
    os2.fsSelection = os2.fsSelection & ~0x21 | 0x40
    font["head"].modified = font["head"].created
    font.recalcTimestamp = False
    font.save(Path(__file__).parent / out)


inter, serif = fetch(INTER), fetch(SOURCE_SERIF)
for style, weight in (("Regular", 400), ("Medium", 500), ("SemiBold", 600)):
    make(inter, f"sans-{weight}.ttf", "Leech Sans", style, weight, 16, SANS_TEXT, ["kern", "liga", "calt", "ccmp", "locl", "mark", "mkmk"], space=0.04)  # San Francisco has wider spaces.
make(serif, "serif.ttf", "Leech Serif", "Regular", 490, 50, SERIF_TEXT, ["kern", "liga", "ccmp"], zoom=1.06)
