"""The car parks (park_parking, art step 2): SHUTTLE over the bus shelter, BOATHOUSE over the boathouse door. The
cars, vans, buses, worn bay lines, hedges and planters are park_props'."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402

STYLES = {}


def details(m):
    for r in m.rows_of("shelter_back"):
        c, s = r["pos"], r["size"]
        P.sign_board(m, (c[0], c[1] + s[1] / 2 - 0.35, c[2] + s[2] / 2 + 0.02), 0.0, "SHUTTLE", 0.36)
    done = False
    for o in m.openings:
        if not done and o.get("door") and o["y0"] < 0.1 and o["axis"] == "z" and o["at"] > 150:
            P.sign_over_door(m, o, "BOATHOUSE", height=0.3, lift=0.05)
            done = True
