"""Lists the faces a player can see from their undrawn side: half-finished looking models (0.41.80).

Run tools/see_through.gd first (it writes the folder), then:  python3 tools/see_through.py /tmp/seen [lines]
Needs `pip install embreex`. Each line: looks that met the face, its node, its middle, its size, and where it was seen
from. Spots on top of walls and in shut attics count too, so look at a place in the game before fixing it. The models
fill their own gaps when they're built (art_source/scripts/fill_gaps.py).
"""
import sys

import numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh

LOOKS = 1500          # per spot and height
HEIGHTS = (0.45, 1.6)
FAR = 12.0            # metres: further off nobody notices
OUTDOORS = 8000       # spots under the open sky that are used (all the ones under a roof are)
SHUT_IN = 0.12        # a spot that sees more undrawn sides than this is inside something


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else "/tmp/seen"
    lines = int(sys.argv[2]) if len(sys.argv) > 2 else 60
    rows = [r.split("|", 2) for r in open(folder + "/surfaces.txt").read().split("\n")]
    counts = [int(r[0]) for r in rows]
    surface = np.repeat(np.arange(len(rows)), counts)
    both = np.repeat([r[1] == "2" for r in rows], counts)
    tris = np.fromfile(folder + "/triangles.f32", np.float32).reshape(-1, 3, 3)
    normals = -np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])      # (Godot's fronts wind clockwise)
    size = np.linalg.norm(normals, axis=1)
    keep = size > 1e-9
    tris, normals, surface, both, size = tris[keep], normals[keep] / size[keep][:, None], surface[keep], both[keep], size[keep]
    scene = rtcore_scene.EmbreeScene()
    # (a hair out along its look, so of two faces back to back a ray meets the right one)
    mesh = TriangleMesh(scene, (tris + normals[:, None] * 0.0006).astype(np.float32))  # noqa: F841 (the scene needs it kept)

    spots = np.fromfile(folder + "/spots.f32", np.float32).reshape(-1, 3)
    up = np.tile(np.array([0, 1, 0], np.float32), (len(spots), 1))
    roofed = scene.run(spots + np.array([0, 1.7, 0], np.float32), up) >= 0
    rng = np.random.default_rng(1)
    sky = np.nonzero(~roofed)[0]
    spots = spots[np.concatenate([np.nonzero(roofed)[0], rng.choice(sky, min(OUTDOORS, len(sky)), replace=False)])]
    met, seen_from = np.zeros(len(tris), int), np.zeros((len(tris), 3))
    for height in HEIGHTS:
        for part in np.array_split(spots, max(1, len(spots) // 1000)):
            eyes = np.repeat(part + np.array([0, height, 0], np.float32), LOOKS, axis=0)
            looks = rng.normal(size=eyes.shape).astype(np.float32)
            looks /= np.linalg.norm(looks, axis=1)[:, None]
            got = scene.run(eyes, looks, query="INTERSECT", output=1)
            tri = got["primID"]
            back = (tri >= 0) & ((normals[tri] * looks).sum(axis=1) > 0.03) & ~both[tri] & (got["tfar"] < FAR)
            # (its back is drawn a few millimetres past it, art_source/scripts/fill_gaps.py SKIN: nothing missing)
            at = np.nonzero(back)[0]
            on = scene.run(eyes[at] + looks[at] * (got["tfar"][at] + 0.0005)[:, None], looks[at], query="INTERSECT", output=1)
            drawn = (on["primID"] >= 0) & ((normals[on["primID"]] * looks[at]).sum(axis=1) < 0)
            slant = np.abs((normals[tri[at]] * looks[at]).sum(axis=1))
            back[at[drawn & (on["tfar"] * slant < 0.012)]] = False
            share = np.bincount(np.nonzero(back)[0] // LOOKS, minlength=len(part)) / LOOKS
            back &= np.repeat(share < SHUT_IN, LOOKS)
            np.add.at(met, tri[back], 1)
            seen_from[tri[back]] = eyes[back]
    print(f"{len(tris)} triangles, {len(spots)} spots, {met.sum()} looks met an undrawn side")
    for i in np.argsort(-met)[:lines]:
        if met[i]:
            print(met[i], rows[surface[i]][2], "at", tris[i].mean(axis=0).round(2), "size %.2f" % (size[i] / 2) ** 0.5,
                  "seen from", seen_from[i].round(2))


if __name__ == "__main__":
    main()
