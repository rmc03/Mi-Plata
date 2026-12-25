#!/usr/bin/env python3
"""Genera assets/fonts/Iconos.ttf y lib/util/app_icons.dart.

Toma de Hugeicons (estilo stroke rounded, gratuito, MIT) solo los iconos de
tool/iconos.json y los convierte en una fuente: se usan como cualquier IconData,
sin paquete extra ni flutter_svg, y pesan unos pocos KB.

Uso:  pip install fonttools skia-pathops
      python3 tool/iconos.py <ruta a hugeicons>/lib/styles/stroke_rounded.dart

Para añadir un icono, agrega "nombre": "strokeRounded..." a tool/iconos.json.
Los dibujados para la app van en tool/iconos_propios.json, con el mismo formato
de [etiqueta, atributos] y la misma caja de 24 x 24.
"""
import ast
import json
import re
import sys
from pathlib import Path

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib import SVGPath

ROOT = Path(__file__).resolve().parent.parent
EM = 960
SCALE = EM / 24  # los iconos vienen en una caja de 24 x 24
FIRST = 0xE000


def elements(source, name):
    """La lista [[etiqueta, atributos], ...] del icono, leída del código Dart."""
    match = re.search(
        rf"List<List<dynamic>> {name} = (\[.*?\n  \]);", source, re.DOTALL
    )
    if not match:
        sys.exit(f"No existe el icono {name}")
    return ast.literal_eval(match.group(1))


def shape(tag, attrs):
    geometry = " ".join(
        f'{k}="{v}"'
        for k, v in attrs.items()
        if k in {"d", "cx", "cy", "r", "rx", "ry", "x", "y", "width", "height",
                 "x1", "y1", "x2", "y2", "points"}
    )
    path = pathops.Path()
    svg = f'<svg xmlns="http://www.w3.org/2000/svg"><{tag} {geometry}/></svg>'
    SVGPath.fromstring(svg.encode()).draw(
        TransformPen(path.getPen(), (SCALE, 0, 0, -SCALE, 0, EM))
    )
    return path


def outline(source, drawing):
    """El dibujo del icono como una sola silueta rellena.

    [drawing] es el nombre en Hugeicons, o la lista de un icono propio.
    """
    if not isinstance(drawing, list):
        drawing = elements(source, drawing)
    parts = []
    for tag, attrs in drawing:
        if attrs.get("fill") not in (None, "none"):
            parts.append(shape(tag, attrs))
        if attrs.get("stroke") not in (None, "none"):
            stroke = shape(tag, attrs)
            stroke.stroke(
                float(attrs.get("strokeWidth", 1.5)) * SCALE,
                pathops.LineCap.ROUND_CAP,
                pathops.LineJoin.ROUND_JOIN,
                4,
            )
            stroke.convertConicsToQuads()
            parts.append(stroke)
    result = pathops.Path()
    for part in parts:
        part.simplify(fix_winding=True)
        result = pathops.op(result, part, pathops.PathOp.UNION)
    return result


def main():
    source = Path(sys.argv[1]).read_text(encoding="utf-8")
    icons = {}
    for name in ("iconos.json", "iconos_propios.json"):
        icons |= json.loads((ROOT / "tool" / name).read_text(encoding="utf-8"))

    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    cmap = {}
    dart = []
    for code, (name, hugeicon) in enumerate(sorted(icons.items()), FIRST):
        pen = TTGlyphPen(None)
        outline(source, hugeicon).draw(Cu2QuPen(pen, max_err=1.0))
        glyphs[name] = pen.glyph()
        cmap[code] = name
        dart.append(
            f"  static const {name} = IconData(0x{code:X}, fontFamily: 'Iconos');\n"
        )

    font = FontBuilder(EM, isTTF=True)
    font.setupGlyphOrder(list(glyphs))
    font.setupCharacterMap(cmap)
    font.setupGlyf(glyphs)
    glyf = font.font["glyf"]
    font.setupHorizontalMetrics(
        {n: (EM, getattr(glyf[n], "xMin", 0)) for n in glyphs}
    )
    font.setupHorizontalHeader(ascent=EM, descent=0)
    font.setupNameTable({
        "familyName": "Iconos",
        "styleName": "Regular",
        "copyright": "Hugeicons, Halal Labs. MIT License.",
    })
    font.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0)
    font.setupPost()
    font.save(ROOT / "assets/fonts/Iconos.ttf")

    (ROOT / "lib/util/app_icons.dart").write_text(
        "import 'package:material_ui/material_ui.dart';\n\n"
        "/// Iconos de Hugeicons, licencia en assets/fonts/LICENSE-Hugeicons.txt.\n"
        "/// Generado por tool/iconos.py: no lo edites a mano.\n"
        "/// Son constantes para que Flutter recorte la fuente a los que se usan.\n"
        "abstract final class AppIcons {\n" + "".join(dart) + "}\n",
        encoding="utf-8",
    )
    print(len(cmap), "iconos")


if __name__ == "__main__":
    main()
