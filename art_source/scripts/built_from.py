"""Which gray box each map model was drawn from. make_park.py and make_riptide.py call save(name) after writing a model;
the smoke test ("mapmodels") works the same sum out from art_source/buildings/<name>.json and fails when the map's
generator has moved pieces the model hasn't been redrawn for (0.41.37 shipped a park whose hedges and sheds were solid in
one place and drawn in another). tools/built_from.gd is the same sum in GDScript: change both together."""
import hashlib
import json
import os

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
PATH = os.path.join(ROOT, "art_source", "built_from.json")


def fingerprint(name):
    """The pieces' kinds, places and sizes in millimetres (not colours, groups or order: those move nothing)."""
    with open(os.path.join(ROOT, "art_source", "buildings", name + ".json")) as f:
        data = json.load(f)
    rows = [",".join([b["kind"] or ""] + [str(round(v * 1000)) for v in (*b["pos"], *b["size"], b["yaw"], b["pitch"])])
            for b in data["boxes"]]
    rows.append(",".join(["origin"] + [str(round(v * 1000)) for v in data.get("origin", (0, 0, 0))]))
    return hashlib.sha256("\n".join(sorted(rows)).encode()).hexdigest()[:16]


def save(name):
    known = {}
    if os.path.exists(PATH):
        with open(PATH) as f:
            known = json.load(f)
    known[name] = fingerprint(name)
    tmp = f"{PATH}.{os.getpid()}"            # (swapped in whole, so a reader never sees half a file)
    with open(tmp, "w") as f:
        json.dump(known, f, indent=0, sort_keys=True)
        f.write("\n")
    os.replace(tmp, PATH)
