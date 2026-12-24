# /// script
# dependencies = ["fonttools", "brotli"]
# ///
"""Turns font outlines and Blood's logo into SVG paths: Blood's svg package draws paths, not text.

Usage: uv run glyphs.py FONT_DIR BLOOD_SVG > glyphs.tsv
Fonts, all under the SIL Open Font License: Libre Caslon Condensed, and the OpenMono
that Blood's site uses. BLOOD_SVG is docs/assets/blood.svg from anomalyco/blood (MIT).
"""
import re, sys
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont

CHARS = [chr(c) for c in range(32, 127)] + list("×→−…·▶’")
for key, name in (("serif", "LibreCaslonCondensedwght700.ttf"), ("mono", "om500.woff2"), ("bold", "om700.woff2")):
    font = TTFont(f"{sys.argv[1]}/{name}")
    glyphs, cmap, unit = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
    for c in CHARS:
        if ord(c) not in cmap: continue
        glyph = glyphs[cmap[ord(c)]]
        pen = SVGPathPen(glyphs, ntos=lambda v: str(round(v)))
        glyph.draw(pen)
        print(key, ord(c), glyph.width * 1000 / unit, 1000 / unit, pen.getCommands(), sep="\t")
for i, path in enumerate(re.findall(r'<path[^>]* d="([^"]+)"', open(sys.argv[2]).read())):
    print("logo", i, 0, 1, path, sep="\t")
