#!/usr/bin/env python3
"""Generate the iOS AppIcon PNGs from the approved Android F5 branding geometry.

The Android adaptive icon (PR #16 / odd log L24) is a Civic Navy vertical gradient
(#122438 -> #2B4D7D, top to bottom) with a cream (#F4EFE6) capitol dome emblem:
finial, neck, semicircular dome, entablature, five columns and two base steps, drawn
on a 108dp viewport. This script re-renders that exact geometry at 1024x1024 for the
iOS universal/dark app-icon slots, plus an alpha-mask "tinted" variant (dome only on
transparent, the system applies the tint).

Run from the repo root:  python3 scripts/generate-app-icon.py
Outputs into SwiftyCitizen/Assets.xcassets/AppIcon.appiconset/.
"""

from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SS = 4  # supersample factor for antialiasing

# Brand colors (identical to SwiftyCitizen-android app/src/main/res/values/colors.xml).
NAVY_DEEP = (0x12, 0x24, 0x38)  # brand_navy_deep, gradient top (Android angle=270)
NAVY = (0x2B, 0x4D, 0x7D)  # brand_navy, gradient bottom
CREAM = (0xF4, 0xEF, 0xE6)  # brand_cream
WHITE = (0xFF, 0xFF, 0xFF)  # tinted variant: system supplies the tint color

# Emblem geometry copied 1:1 from ic_launcher_foreground.xml (108dp viewport).
# Scale/center so the emblem keeps the same visual proportion it has inside the
# Android 66dp adaptive safe zone: ~55% of the canvas width, centered.
SCALE = 13.7
CENTER = 54.0  # Android viewport center (content is vertically centered on it)


def pt(x: float, y: float) -> tuple[float, float]:
    """Map Android viewport coordinates to the supersampled canvas."""
    return ((x - CENTER) * SCALE + SIZE / 2) * SS, ((y - CENTER) * SCALE + SIZE / 2) * SS


def scaled(v: float) -> float:
    return v * SCALE * SS


def draw_dome(draw: ImageDraw.ImageDraw, color: tuple[int, int, int]) -> None:
    """Finial, neck, dome, entablature, columns and base steps (brand cream)."""
    # Finial: circle center (54, 33), r 2.2.
    fx, fy = pt(54, 33)
    r = scaled(2.2)
    draw.ellipse([fx - r, fy - r, fx + r, fy + r], fill=color)
    # Neck: rect (53.3, 35) 1.4 x 3.
    nx, ny = pt(53.3, 35)
    draw.rectangle([nx, ny, nx + scaled(1.4), ny + scaled(3)], fill=color)
    # Dome: upper half-disc of circle center (54, 54), r 17, closed by its chord.
    cx, cy = pt(54, 54)
    dr = scaled(17)
    draw.pieslice([cx - dr, cy - dr, cx + dr, cy + dr], start=180, end=360, fill=color)
    # Entablature: rect (35, 54) 38 x 3.5.
    ex, ey = pt(35, 54)
    draw.rectangle([ex, ey, ex + scaled(38), ey + scaled(3.5)], fill=color)
    # Five columns: 3.2 x 13 at y 59.5.
    for col_x in (38, 45.2, 52.4, 59.6, 66.8):
        px, py = pt(col_x, 59.5)
        draw.rectangle([px, py, px + scaled(3.2), py + scaled(13)], fill=color)
    # Base step 1: rect (36, 72.5) 36 x 2.5.
    bx, by = pt(36, 72.5)
    draw.rectangle([bx, by, bx + scaled(36), by + scaled(2.5)], fill=color)
    # Base step 2: rect (33.5, 75) 41 x 2.5.
    bx, by = pt(33.5, 75)
    draw.rectangle([bx, by, bx + scaled(41), by + scaled(2.5)], fill=color)


def vertical_gradient(size: int, top: tuple[int, int, int], bottom: tuple[int, int, int]):
    grad = Image.new("RGB", (1, size))
    px = grad.load()
    for y in range(size):
        t = y / (size - 1)
        px[0, y] = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    return grad.resize((size, 1))


def render_full() -> Image.Image:
    canvas = vertical_gradient(SIZE * SS, NAVY_DEEP, NAVY).resize((SIZE * SS, SIZE * SS))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw_dome(ImageDraw.Draw(layer), CREAM)
    return Image.alpha_composite(canvas.convert("RGBA"), layer).convert("RGB")


def main() -> None:
    out = Path(__file__).resolve().parent.parent / "SwiftyCitizen" / "Assets.xcassets" / "AppIcon.appiconset"
    out.mkdir(parents=True, exist_ok=True)

    full = render_full().resize((SIZE, SIZE), Image.LANCZOS)
    full.save(out / "AppIcon-universal.png")
    full.save(out / "AppIcon-dark.png")  # dark appearance: same dark-navy design

    # Tinted slot: alpha mask (dome only, transparent elsewhere); the system supplies
    # the tint color, so the body is white and only the alpha channel carries the shape.
    mask = Image.new("L", (SIZE * SS, SIZE * SS), 0)
    draw_dome(ImageDraw.Draw(mask), 255)
    tinted = Image.new("RGBA", (SIZE, SIZE), WHITE + (255,))
    tinted.putalpha(mask.resize((SIZE, SIZE), Image.LANCZOS))
    tinted.save(out / "AppIcon-tinted.png")

    print(f"Wrote {out / 'AppIcon-universal.png'}")
    print(f"Wrote {out / 'AppIcon-dark.png'}")
    print(f"Wrote {out / 'AppIcon-tinted.png'}")


if __name__ == "__main__":
    main()