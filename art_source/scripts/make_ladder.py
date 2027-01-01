"""The metal ladders' texture (scripts/ladder.gd): 64 x 64 px at the kit's 16 px/m, so 4 m of rail before it repeats.

    python3 art_source/scripts/make_ladder.py      (writes assets/textures/ladder_metal.png, then import)

Four strips, 16 px wide each: a face of a rail or rung is about 1 px wide and takes one column of its strip, so every
face wears a little differently (ladder.gd `STRIP_*` picks the strip):
    0 steel    galvanised, dull, with rust where it's chipped (rails and rungs on roofs, walls, the ship and the quay)
    1 yellow   the hand rails that curve over the top: worn safety yellow, chipped to steel and rust
    2 pool     the pools' clean, light steel
    3 tread    the steel's rungs: worn bright in the middle by boots, rust at the ends (across: u; one row a rung)
"""
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "ladder_metal.png")
SIZE, STRIP = 64, 16
IRON, STEEL, LIGHT, BONE = (75, 80, 87), (111, 118, 125), (154, 161, 166), (184, 190, 192)
WHITE = (204, 208, 208)
RUST, RUST_LIGHT = (138, 63, 31), (122, 84, 62)
YELLOW, YELLOW_DARK = (196, 151, 42), (160, 122, 34)


def mix(a, b, t):
    return tuple(round(p + (q - p) * t) for p, q in zip(a, b))


def column(rng, base, shade, marks):
    """64 px down one face: runs of `base` and `shade`, then `marks` = (colour, how many, longest run)."""
    out, y = [], 0
    while len(out) < SIZE:
        out += [base if rng.random() < 0.65 else shade] * rng.randint(2, 6)
    out = out[:SIZE]
    for colour, count, longest in marks:
        for _ in range(rng.randint(max(count - 1, 0), count + 1)):
            y = rng.randrange(SIZE)
            for k in range(rng.randint(1, longest)):
                out[(y + k) % SIZE] = colour
    return out


def main():
    rng = random.Random(42)
    img = Image.new("RGB", (SIZE, SIZE))
    steel, steel_dark = mix(LIGHT, BONE, 0.2), mix(STEEL, LIGHT, 0.6)
    looks = [
        (steel, steel_dark, [(BONE, 4, 2), (RUST_LIGHT, 3, 3), (RUST, 1, 2)]),
        (YELLOW, mix(YELLOW, YELLOW_DARK, 0.5), [(steel_dark, 3, 2), (RUST, 1, 2)]),
        (WHITE, mix(LIGHT, WHITE, 0.6), [(LIGHT, 4, 2)]),
    ]
    for s, (base, shade, marks) in enumerate(looks):
        for x in range(STRIP):
            for y, colour in enumerate(column(rng, base, shade, marks)):
                img.putpixel((s * STRIP + x, y), colour)
    for y in range(SIZE):
        for x in range(STRIP):
            off = abs(x - 7.5) / 7.5            # 0 in the middle of the rung, 1 at the rails
            colour = mix(BONE, steel_dark, min(off * 1.3, 1.0))
            if off > 0.6 and rng.random() < 0.25:
                colour = RUST_LIGHT
            img.putpixel((3 * STRIP + x, y), colour)
    img.save(OUT)
    print(os.path.normpath(OUT))


if __name__ == "__main__":
    main()
