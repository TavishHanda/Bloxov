"""Map design numbers (0.42 map review), from the files tools/map_flow.gd writes: big areas with only one way in, and how long
the walk is from each spawn to the exits and to the best loot. Routes use the AI's walkable floor plus the ladders (no
swimming, no jumping down, no gaps under 1.5 m), so a player who swims or drops can be quicker.
  python3 tools/map_flow.py /tmp/flow_riptide.json"""
import heapq
import json
import math
import sys
from collections import defaultdict

SPRINT, CLIMB = 5.0, 2.5       # m/s, rough: running with a kit, climbing
SNAP = 0.05


def main(path):
    d = json.load(open(path))
    V, P = d["verts"], d["polys"]
    key = [tuple(round(c / SNAP) for c in v) for v in V]
    cen = [[sum(V[i][k] for i in p) / len(p) for k in range(3)] for p in P]
    area = []
    for p in P:
        a = 0.0
        for i in range(1, len(p) - 1):
            ax, az = V[p[i]][0] - V[p[0]][0], V[p[i]][2] - V[p[0]][2]
            bx, bz = V[p[i + 1]][0] - V[p[0]][0], V[p[i + 1]][2] - V[p[0]][2]
            a += abs(ax * bz - az * bx) / 2
        area.append(a)
    edges = defaultdict(list)
    for n, p in enumerate(P):
        for a, b in zip(p, p[1:] + p[:1]):
            edges[tuple(sorted((key[a], key[b])))].append((n, a, b))
    # neighbours: poly -> [(poly, portal midpoint)]
    near = defaultdict(list)
    for ps in edges.values():
        for i in range(len(ps)):
            for j in range(len(ps)):
                if i != j:
                    m = tuple((V[ps[i][1]][k] + V[ps[i][2]][k]) / 2 for k in range(3))
                    near[ps[i][0]].append((ps[j][0], m))

    def at(p):
        return min(range(len(P)), key=lambda n: math.dist(cen[n], p) - 0.5 * math.sqrt(area[n]) + (50 if abs(cen[n][1] - p[1]) > 2.5 else 0))
    ladders = []
    for l in d["ladders"]:
        a, b = at(l["foot"]), at(l["top"])
        if math.dist(cen[a], l["foot"]) < 8 and math.dist(cen[b], l["top"]) < 8 and a != b:
            ladders.append((a, b, l))
    lad = defaultdict(list)
    for a, b, l in ladders:
        lad[a].append((b, l["foot"], l["top"], l["height"]))
        lad[b].append((a, l["top"], l["foot"], l["height"]))

    def walk(src):
        s = at(src)
        best = {s: 0.0}
        heap = [(0.0, s, tuple(src))]
        done = {}
        while heap:
            t, n, pos = heapq.heappop(heap)
            if n in done:
                continue
            done[n] = (t, pos)
            for m, mid in near[n]:
                if m not in done:
                    t2 = t + math.dist(pos, mid) / SPRINT
                    if t2 < best.get(m, 1e9):
                        best[m] = t2
                        heapq.heappush(heap, (t2, m, mid))
            for m, a, b, h in lad[n]:
                t2 = t + math.dist(pos, a) / SPRINT + h / CLIMB
                if m not in done and t2 < best.get(m, 1e9):
                    best[m] = t2
                    heapq.heappush(heap, (t2, m, tuple(b)))
        return done

    def time_to(done, p):
        n = at(p)
        return done[n][0] + math.dist(done[n][1], p) / SPRINT if n in done else None

    print("==", d["map"], "walkable m2 %.0f" % sum(area), "spawns that see each other:", d["spawns_see"])
    for s in d["spawns"]:
        w = walk(s[1:4])
        ex = sorted(((time_to(w, e[1:4]) or 9999, math.dist(s[1:4:2], e[1:4:2]), e[0], e[4]) for e in d["extracts"]))
        print(s[0], s[1:4], " ".join("%s%s %ds/%dm" % (n, "*" if k else "", t, m) for t, m, n, k in ex))
        rich = [(time_to(w, l[1:4]) or 9999, l[0]) for l in d["loot"] if any(r in l[0] for r in RICH[d["map"]])]
        print("    rich:", " ".join("%s %ds" % (n, t) for t, n in sorted(rich)[:4]))
    # dead ends: cut polygons (one polygon you have to go through), the area behind them
    adj = [set(m for m, _ in near[n]) | set(m for m, *_ in lad[n]) for n in range(len(P))]
    comp = parts(adj)
    big = max(set(comp), key=lambda c: sum(area[i] for i in range(len(P)) if comp[i] == c))
    out = []
    root = max((i for i in range(len(P)) if comp[i] == big), key=lambda i: area[i])
    size, low, num, order = [0.0] * len(P), [0] * len(P), [-1] * len(P), 0
    num[root] = low[root] = 0
    par = {root: None}
    stack = [(root, iter(adj[root]))]
    size[root] = area[root]
    while stack:
        n, it = stack[-1]
        for m in it:
            if num[m] < 0:
                order += 1
                num[m] = low[m] = order
                par[m] = n
                size[m] = area[m]
                stack.append((m, iter(adj[m])))
                break
            if m != par[n]:
                low[n] = min(low[n], num[m])
        else:
            stack.pop()
            if stack:
                q = stack[-1][0]
                low[q] = min(low[q], low[n])
                size[q] += size[n]
                if low[n] >= num[q]:
                    out.append((size[n], q, n))
    total = sum(area[i] for i in range(len(P)) if comp[i] == big)
    seen = []
    for a, q, n in sorted(out, reverse=True):
        a = min(a, total - a)
        if a >= 60 and not any(abs(a - b) < 15 and math.dist(cen[q], cen[r]) < 25 for b, r in seen):
            seen.append((a, q))
    print("one way in (m2, where the way is):")
    for a, q in seen[:45]:
        print("   %5.0f  (%.0f, %.1f, %.0f)" % (a, *cen[q]))
    print("ladder landings:")
    for l in sorted(d["ladders"], key=lambda l: l["landing"]["ahead"]):
        g = l["landing"]
        if l["place"] != "Water" and (g["ahead"] < 2.5 or g["easy"] < 0.7 * g["tight"]):
            print("   %-10s %-14s top %s  ahead %.1f m  tight %.0f easy %.0f m2" % (l["name"], l["place"], l["top"], g["ahead"], g["tight"], g["easy"]))


RICH = {"riptide": ("LabCore", "ShipArmory", "LabWing", "Impound"), "park": ("Bunker", "Safe"),
        "old_bloxov": ("Bunker", "Vault", "Waterfall", "GunStore", "Bank")}


def parts(adj):
    comp = [-1] * len(adj)
    for s in range(len(adj)):
        if comp[s] < 0:
            comp[s] = s
            todo = [s]
            while todo:
                for m in adj[todo.pop()]:
                    if comp[m] < 0:
                        comp[m] = s
                        todo.append(m)
    return comp


main(sys.argv[1])
