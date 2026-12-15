"""The highway along the north edge (park_highway, art step 2): chamfered concrete piers, lane lines on the deck,
girders under it; its lorries, containers and crates are park_props'."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402

STYLES = {}


def details(m):
    P.highway_marks(m)
