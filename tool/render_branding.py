#!/usr/bin/env python3
"""Genera los PNG de marca a partir de `assets/branding/nutricion_src.png`:

    splash_logo.png     -> pantalla de carga (con alfa)
    icon.png            -> icono de lanzador (sin alfa)
    icon_foreground.png -> adaptativo de Android (con alfa)

El origen es la silueta que sale del proyecto de diseno (`Nutrition Logo.dc.html`):
un PNG de 512x512 donde solo importa el canal alfa. El color no viene de ahi, se
pinta aqui: un degradado oro a 160 grados, los mismos topes que el `.dc.html`.

Los PNG son los que consumen `flutter_native_splash` y `flutter_launcher_icons`,
que no entienden SVG. Se rehacen solo cuando cambia la marca; despues hay que
volver a lanzar:
    dart run flutter_native_splash:create
    dart run flutter_launcher_icons
"""

import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BRANDING = ROOT / "assets" / "branding"
SRC = BRANDING / "nutricion_src.png"

CANVAS = 1024

# Fondo de la app (`AppColors.carbon900`). El mismo plano que usa CelesChess:
# el radial del `.dc.html` es escenografia de la vista previa, no de la marca.
CARBON900 = (0x0B, 0x0B, 0x0D)

# Topes del degradado oro, calcados de `Nutrition Logo.dc.html`.
GRADIENT = [
    (0.00, (0xFD, 0xF0, 0xC8)),
    (0.18, (0xF6, 0xDD, 0x93)),
    (0.40, (0xEE, 0xC2, 0x44)),
    (0.65, (0xC9, 0x92, 0x2A)),
    (1.00, (0x8F, 0x5F, 0x16)),
]
GRADIENT_ANGLE = 160.0


def _lerp(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def _sample(t):
    """Color del degradado en `t` (0..1), interpolando entre topes."""
    t = min(max(t, 0.0), 1.0)
    for (p0, c0), (p1, c1) in zip(GRADIENT, GRADIENT[1:]):
        if t <= p1:
            span = p1 - p0
            return _lerp(c0, c1, 0.0 if span == 0 else (t - p0) / span)
    return GRADIENT[-1][1]


def _gradient(size):
    """Degradado lineal a `GRADIENT_ANGLE`, en grados CSS (0 = hacia arriba)."""
    # CSS mide desde arriba y en sentido horario; se pasa a un vector cuyo
    # origen es la esquina por la que entra el degradado.
    rad = math.radians(GRADIENT_ANGLE)
    dx, dy = math.sin(rad), -math.cos(rad)

    # Proyeccion normalizada: el degradado debe recorrer el lienzo entero, asi
    # que se escala por la extension de la diagonal sobre el vector.
    extent = abs(dx) + abs(dy)
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        v = (y / (size - 1)) - 0.5
        for x in range(size):
            u = (x / (size - 1)) - 0.5
            t = (u * dx + v * dy) / extent + 0.5
            px[x, y] = _sample(t)
    return img


def _mark(scale):
    """La silueta pintada con el degradado, centrada en un lienzo de 1024.

    `scale` es la fraccion del lienzo que ocupa la marca. El resto es margen:
    Android recorta el adaptativo en circulo y se come los bordes.
    """
    src = Image.open(SRC).convert("RGBA")

    # Solo interesa la mancha real, no el lienzo del origen: se recorta al
    # contenido para que el margen se calcule sobre la marca y no sobre el aire
    # que la rodea.
    box = src.getchannel("A").getbbox()
    if box:
        src = src.crop(box)

    target = round(CANVAS * scale)
    w, h = src.size
    ratio = target / max(w, h)
    size = (max(1, round(w * ratio)), max(1, round(h * ratio)))
    alpha = src.resize(size, Image.LANCZOS).getchannel("A")

    mark = _gradient(max(size)).crop((0, 0, *size))
    mark.putalpha(alpha)

    out = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    out.paste(mark, ((CANVAS - size[0]) // 2, (CANVAS - size[1]) // 2), mark)
    return out


def main():
    BRANDING.mkdir(parents=True, exist_ok=True)

    # Carga: la marca holgada, que el fondo lo pone `flutter_native_splash`.
    _mark(0.62).save(BRANDING / "splash_logo.png")

    # Lanzador: aplanado sobre carbon y sin alfa, porque iOS rechaza los
    # iconos con transparencia y en Android el hueco se veria como tal.
    icon = Image.new("RGBA", (CANVAS, CANVAS), (*CARBON900, 255))
    mark = _mark(0.68)
    icon.paste(mark, (0, 0), mark)
    icon.convert("RGB").save(BRANDING / "icon.png")

    # Adaptativo: transparente, y mas pequeno todavia. Android lo compone
    # sobre `adaptive_icon_background` y recorta en circulo; solo dos tercios
    # del lienzo quedan siempre a la vista.
    _mark(0.46).save(BRANDING / "icon_foreground.png")

    for name in ("splash_logo.png", "icon.png", "icon_foreground.png"):
        print(f"Escrito assets/branding/{name}")


if __name__ == "__main__":
    main()
