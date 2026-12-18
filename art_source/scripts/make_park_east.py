"""East of the Hub (park_east, art step 2): the picnic shelter's hipped red roof over its slab, PICNIC AREA on it,
PRIZE SHOP over the prize shop's door. Its rockwork, planter, posts and tables are park_props'."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402

STYLES = {}


def hipped(m, row, rise=1.3, mat="pk_roof_red"):
    """A low hipped roof sitting on a flat roof slab (above reach): two trapezoids and two triangles."""
    c, s = row["pos"], row["size"]
    f = P.Frame(m, (c[0], c[1] + s[1] / 2, c[2]), row["yaw"])
    hx, hz = s[0] / 2, s[2] / 2
    rx, rz = max(0.0, hx - hz), max(0.0, hz - hx)
    a, b = (-rx, rise, -rz), (rx, rise, rz)
    p00, p10, p11, p01 = (-hx, 0.0, -hz), (hx, 0.0, -hz), (hx, 0.0, hz), (-hx, 0.0, hz)
    ins = (0.0, -1.0, 0.0)
    for quad in ([p00, p10, b, a] if rx else [p00, p10, a], [p11, p01, a, b] if rx else [p11, p01, a],
                 [p10, p11, b, a] if rz else [p10, p11, b], [p01, p00, a, b] if rz else [p01, p00, a]):
        pts = []
        for q in quad:
            if not pts or q != pts[-1]:
                pts.append(q)
        if len(pts) >= 3 and pts[0] != pts[-1]:
            f.poly(pts, mat, inside=ins)


def details(m):
    for r in m.rows_of("shelter_roof"):
        hipped(m, r)
        c, s = r["pos"], r["size"]
        P.sign_board(m, (c[0], c[1], c[2] + s[2] / 2 + 0.02), 0.0, "PICNIC AREA", 0.24)
    for o in m.openings:
        if o.get("door") and o.get("gid") == 111 and o["axis"] == "x":
            P.sign_over_door(m, o, "PRIZE SHOP", height=0.32)
