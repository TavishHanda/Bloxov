"""The land outside the fence (art step 2): the highway runs on through it, with the same lane lines and girders
as the park's stretch (park_props.highway_marks); everything else stays the cheap step 1 drawing."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402

STYLES = {}


def details(m):
    P.highway_marks(m)
