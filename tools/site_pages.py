"""Builds the website's text pages, the ones search engines can read (0.41.77): the beginner guide, the maps, guns,
bosses, updates and FAQ. The game page is a canvas, so without these there is almost nothing on bloxov.com to find.

The words are in web/pages/*.html: the first line is the page's facts (JSON), the rest its body. The page round it is
_template.html, and files/ (css, font, pictures from tools/make_site_pictures.py) is served as /pages/. Numbers that
change with the game (gun stats, boss health, prices, the maps' drawings) are read from the game's own files here, so
those can't go out of date: {{gun_table}}, {{gun_cards}}, {{armor_table}}, {{hp:<scene>}}, {{map:<scene>|alt}},
{{extract_time}}. Pictures: {{shot:<name>|caption}}, {{thumb:<name>|alt}}, {{boss:<name>|alt}}.
Prose about the game is hand-written: when an update changes what a page says, change the page and its "updated" date,
and add changes players will notice to updates.html.

tools/web_seo.py runs this in CI and puts the pages in sitemap.xml. To look at them on their own:
  python3 tools/site_pages.py <folder>             as on the site (serve the folder as the root)
  python3 tools/site_pages.py <folder> --relative  with links that work from any folder
"""
import datetime
import hashlib
import html
import json
import math
import os
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "web" / "pages"
SITE = "https://bloxov.com"
ORDER = ["guide", "maps", "maps/frontlines", "maps/the-park", "maps/riptide", "guns", "bosses", "updates", "faq",
         "browser-extraction-shooter"]
HEADER = ["guide", "maps", "guns", "bosses", "updates", "faq"]
HEALTH = 100   # scenes/player.tscn; checked in game_data()

GROUPS = [("Rifles", ["ak", "mutt", "reaper"]), ("SMGs", ["smg", "hornet"]), ("Shotguns", ["shotgun", "brawler"]),
          ("Sniper rifles", ["sniper"]), ("DMRs", ["talon", "arclight"]), ("Pistols", ["pistol", "viper", "jolt"])]
ONLY_FROM = {"reaper": ("Raijin", "raijin"), "arclight": ("Volt", "volt")}
AMMO = {"rifle_ammo": "Rifle Rounds", "smg_ammo": "SMG Rounds", "shells": "Shotgun Shells",
        "sniper_ammo": "Sniper Rounds", "pistol_ammo": "Pistol Rounds"}


def fail(why: str) -> None:
    sys.exit("site_pages: " + why)


def discord_url() -> str:
    """The community's invite, kept in scripts/community.gd."""
    found = re.search(r'^const DISCORD_URL := "(https://discord\.gg/\w+)"', (ROOT / "scripts" / "community.gd").read_text(encoding="utf-8"), re.M)
    if not found:
        fail("DISCORD_URL not found in community.gd")
    return found[1]


def gd_const(script: str, name: str):
    """A `const NAME := {...}` / `NAME := 1.5` from a script (its dict literals are JSON once comments are out)."""
    text = (ROOT / "scripts" / script).read_text(encoding="utf-8")
    number = re.search(r"^const %s := ([\d.]+)\s*$" % name, text, re.M)
    if number:
        return float(number[1])
    block = re.search(r"^const %s := (\{.*?\n\})" % name, text, re.S | re.M)
    if not block:
        fail("%s not found in %s" % (name, script))
    raw = re.sub(r"#[^\n]*", "", block[1]).replace("GEAR_SELL_RATE", "0.6")
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", raw))


def scene_number(scene: str, key: str) -> int:
    found = re.search(r"^%s = (\d+)" % key, (ROOT / "scenes" / (scene + ".tscn")).read_text(encoding="utf-8"), re.M)
    if not found:
        fail("%s not found in %s.tscn" % (key, scene))
    return int(found[1])


class Game:
    """What the pages take from the game's files."""

    def __init__(self) -> None:
        self.items = gd_const("item_db.gd", "ITEMS")
        self.traders = gd_const("traders.gd", "LIST")
        self.markup = gd_const("traders.gd", "BUY_MARKUP")
        if scene_number("player", "max_health") != HEALTH:
            fail("players no longer have %d health: the guns page says they do" % HEALTH)
        guns = {i for i, d in self.items.items() if d["kind"] == "weapon"}
        listed = {i for _, ids in GROUPS for i in ids}
        if guns != listed:
            fail("GROUPS doesn't match the game's guns: %s" % sorted(guns ^ listed))

    def shots(self, gun: dict, reduction: float) -> int:
        """Body shots up close to beat a full-health player (Health.take_damage rounds each hit)."""
        whole = gun["damage"] * gun.get("pellets", 1)
        return math.ceil(HEALTH / max(math.floor(whole * (1 - reduction) + 0.5), 1))

    def where(self, item: str) -> str:
        if item in ONLY_FROM:
            name, anchor = ONLY_FROM[item]
            return 'Only from <a href="/bosses/#%s">%s</a>' % (anchor, name)
        for trader in self.traders.values():
            for level, stock in enumerate(trader["levels"], 1):
                if item in [row[0] for row in stock["stock"]]:
                    price = math.ceil(self.items[item]["value"] * self.markup)
                    return "%s, level %d, $%s" % (trader.get("title", trader["name"]), level, format(price, ","))
        return "Found in raids"


def gun_damage(gun: dict) -> int:
    return gun["damage"] * gun.get("pellets", 1)


def gun_table(game: Game) -> str:
    heavy = game.items["armor_heavy"]["reduction"]
    rows = ""
    for group, ids in GROUPS:
        for i in ids:
            g = game.items[i]
            rows += ('<tr><td><a href="#%s">%s</a></td><td>%s</td><td class="n">%d</td><td class="n">%d</td><td class="n">%d</td>'
                     '<td class="n">%d</td><td class="n">%d</td></tr>\n' % (
                         g["name"].lower(), g["name"], group[:-1].replace("Sniper rifle", "Sniper"), gun_damage(g), g["rpm"], g["mag"],
                         game.shots(g, 0), game.shots(g, heavy)))
    return ('<div class="scroll"><table class="guns"><tr><th>Gun</th><th>Type</th><th>Damage</th><th>Shots a minute</th>'
            "<th>Magazine</th><th>Shots to kill</th><th>Heavy</th></tr>\n%s</table></div>" % rows)


def gun_cards(game: Game) -> str:
    out = ""
    for group, ids in GROUPS:
        cards = ""
        for i in ids:
            g = game.items[i]
            near, far, left = g["falloff"]
            damage = "%d x %d" % (g["pellets"], g["damage"]) if "pellets" in g else str(g["damage"])
            facts = [("Damage", damage), ("Headshot", "x%g" % g["head"]),
                     ("Fires", "%d a minute, %s" % (g["rpm"], "automatic" if g["auto"] else "one per click")),
                     ("Magazine", g["mag"]), ("Reload", "%g s%s" % (g["reload"], " a shell" if g.get("load_one") else "")),
                     ("Full damage to", "%d m" % near), ("Past %d m" % far, "%d%% damage" % round(left * 100)),
                     ("Ammo", AMMO[g["ammo"]]), ("Get it", game.where(i))]
            cards += '<div class="gun" id="%s">%s<h3>%s</h3><p>%s</p><dl>%s</dl></div>\n' % (
                g["name"].lower(), picture("gun-%s.webp" % i, "The %s, a %s in Bloxov" % (g["name"], group[:-1] if group in ("SMGs", "DMRs") else group[:-1].lower())),
                g["name"], html.escape(g["desc"]), "".join("<dt>%s</dt><dd>%s</dd>" % f for f in facts))
        out += "<h2>%s</h2>\n<div class=\"cards\">\n%s</div>\n" % (group, cards)
    return out


def armor_table(game: Game) -> str:
    rows = ""
    for kind, what in (("armor", "body"), ("helmet", "head")):
        for i, d in game.items.items():
            if d["kind"] == kind:
                rows += '<tr><td>%s</td><td class="n">%d%% less damage to the %s</td><td>%s</td></tr>\n' % (
                    d["name"], round(d["reduction"] * 100), what,
                    'Only from <a href="/bosses/#raijin">Raijin</a>' if d.get("special") else game.where(i))
    return "<table><tr><th>Item</th><th>What it stops</th><th>Where to get it</th></tr>\n%s</table>" % rows


def map_drawing(scene: str, alt: str) -> str:
    """The raid map as an SVG, from the same `minimap` data the game's own map (map_hud.gd) draws."""
    text = (ROOT / "scenes" / "maps" / (scene + ".tscn")).read_text(encoding="utf-8")
    start = text.index("metadata/minimap = ")
    data = text[start:text.index("\n\n", start)]
    size = int(re.search(r'"size": (\d+)', data)[1])

    def numbers(raw: str) -> list:
        return [float(n) for n in raw.split(",") if n.strip()]

    def flat(key: str) -> list:
        found = re.search(r'"%s": Packed\w+Array\(([^)]*)\)' % key, data)
        return numbers(found[1]) if found else []

    def lines(key: str) -> list:
        found = re.search(r'"%s": \[((?:Packed\w+Array\([^)]*\)(?:, )?)*)\]' % key, data)
        return [numbers(a) for a in re.findall(r"\(([^)]*)\)", found[1])] if found else []

    def boxes(values: list, colour: str, more: str = "") -> str:
        return "".join('<rect x="%g" y="%g" width="%g" height="%g" fill="%s"%s/>' % (
            values[k], values[k + 1], values[k + 2] - values[k], values[k + 3] - values[k + 1], colour, more)
            for k in range(0, len(values), 4))

    def path(points: list, width: float, colour: str, more: str = "") -> str:
        return '<polyline points="%s" fill="none" stroke="%s" stroke-width="%g"%s/>' % (
            " ".join("%g" % p for p in points), colour, width, more)

    art = '<rect width="%d" height="%d" fill="#3d5232"/>' % (size, size)
    art += boxes(flat("yards"), "#57543c")
    woods = flat("woods")
    art += "".join('<circle cx="%g" cy="%g" r="%g" fill="#2c4224"/>' % tuple(woods[k:k + 3]) for k in range(0, len(woods), 3))
    art += boxes(flat("seas"), "#3f6a8c")
    for points, width in zip(lines("water"), flat("water_widths")):
        art += path(points, width, "#4f7fa6")
    for points, width in zip(lines("roads"), flat("road_widths")):
        art += path(points, width, "#8a8a84", ' stroke-linejoin="round"')
    if flat("rail"):
        art += path(flat("rail"), 3, "#6b4a2f") + path(flat("rail"), 1, "#c9b27a", ' stroke-dasharray="1.5 2.5"')
    art += boxes(flat("buildings"), "#b9b3a3", ' stroke="#1e2125" stroke-width=".8"')
    # Names: an extract's goes first, then each place's where it covers no other name (tried a little up and down).
    taken = []

    def name(words: str, x: float, y: float, font: float, colour: str, must: bool = False) -> str:
        width = len(words) * font * 0.43
        x = min(max(x, width / 2 + 3), size - width / 2 - 3)
        for shift in (0, -7, 7, -13, 13, -19, 19):
            yy = min(max(y + shift, font), size - 3)
            box = (x - width / 2 - 1, yy - font * 0.72, x + width / 2 + 1, yy + 1)
            if must and shift == 19 or not any(box[0] < t[2] and t[0] < box[2] and box[1] < t[3] and t[1] < box[3] for t in taken):
                taken.append(box)
                return ('<text x="%g" y="%g" font-size="%g" fill="%s" text-anchor="middle" stroke="#120d0f" stroke-width="2.4" '
                        'stroke-linejoin="round" paint-order="stroke">%s</text>' % (x, yy, font, colour, html.escape(words)))
        return ""

    exits = re.findall(r'parent="Extracts" instance=.*?\ntransform = Transform3D\(([^)]*)\)\nextract_name = "([^"]+)"', text)
    if not exits:
        fail("no extracts found in %s.tscn" % scene)
    marks = names = ""
    for transform, _ in exits:
        at = numbers(transform)
        x, y = at[9] + size / 2, at[11] + size / 2
        marks += '<rect x="%g" y="%g" width="7" height="7" fill="#57e07a" stroke="#120d0f" stroke-width="1.2"/>' % (x - 3.5, y - 3.5)
        taken.append((x - 4, y - 4, x + 4, y + 4))
    for transform, words in exits:
        at = numbers(transform)
        names += name(words.title(), at[9] + size / 2, at[11] + size / 2 + (13 if at[11] < size / 2 - 20 else -6), 10, "#8df0a5", True)
    for words, x, y, big in re.findall(r'\["([^"]+)", ([\d.]+), ([\d.]+), (\d)\]', data):
        names += name(words.title().replace("'S", "'s"), float(x), float(y) + 2.5, 11 if big == "1" else 8.5, "#f0c873" if big == "1" else "#efe6c4")
    return ('<figure class="shot"><div class="scroll chart"><svg viewBox="0 0 %d %d" role="img" aria-label="%s">%s</svg></div>'
            "<figcaption>North is up. Green squares are the extracts.<span class=\"swipe\"> Swipe the map to see the rest.</span></figcaption></figure>" % (size, size, html.escape(alt), art + marks + names))


_sizes = {}


def picture(name: str, alt: str, more: str = ' loading="lazy"') -> str:
    if name not in _sizes:
        from_file = (SRC / "files" / name).read_bytes()
        _sizes[name] = webp_size(from_file, name)
    return '<img src="/pages/%s" width="%d" height="%d" alt="%s"%s>' % (name, *_sizes[name], html.escape(alt), more)


def webp_size(raw: bytes, name: str) -> tuple:
    """A WebP's size from its header (CI has no Pillow)."""
    kind = raw[12:16]
    if kind == b"VP8X":
        return int.from_bytes(raw[24:27], "little") + 1, int.from_bytes(raw[27:30], "little") + 1
    if kind == b"VP8L":
        bits = int.from_bytes(raw[21:25], "little")
        return (bits & 0x3FFF) + 1, (bits >> 14 & 0x3FFF) + 1
    if kind == b"VP8 ":
        return int.from_bytes(raw[26:28], "little") & 0x3FFF, int.from_bytes(raw[28:30], "little") & 0x3FFF
    fail("%s isn't a WebP picture" % name)


def wide(name: str, alt: str, lazy: bool, sizes: str) -> str:
    more = ' srcset="/pages/%s-800.webp 800w, /pages/%s-1600.webp 1600w" sizes="%s"' % (name, name, sizes)
    return picture(name + "-1600.webp", alt, more + (' loading="lazy"' if lazy else ' fetchpriority="high"'))


def read_page(slug: str) -> tuple:
    first, body = (SRC / (slug + ".html")).read_text(encoding="utf-8").split("\n", 1)
    page = json.loads(first)
    if page["slug"] != slug:
        fail("%s.html says its slug is %s" % (slug, page["slug"]))
    return page, body


def build(out_dir, relative: bool = False) -> list:
    """Writes every page under `out_dir`. Returns [(url, updated)] for the sitemap."""
    out = Path(out_dir)
    game = Game()
    pages = {slug: read_page(slug) for slug in ORDER}
    template = (SRC / "_template.html").read_text(encoding="utf-8")
    shutil.copytree(SRC / "files", out / "pages", dirs_exist_ok=True)
    extract_time = re.search(r"extract_time := ([\d.]+)", (ROOT / "scripts" / "extract_zone.gd").read_text(encoding="utf-8"))[1]

    def token(match) -> str:
        what, _, rest = match[1].partition(":")
        name, _, words = rest.partition("|")
        if what == "gun_table":
            return gun_table(game)
        if what == "gun_cards":
            return gun_cards(game)
        if what == "armor_table":
            return armor_table(game)
        if what == "extract_time":
            return "%g" % float(extract_time)
        if what == "hp":
            return str(scene_number(name, "max_health"))
        if what == "map":
            return map_drawing(name, words)
        if what == "boss":
            return picture("boss-%s.webp" % name, words)
        if what == "thumb":
            return wide(name, words, True, "(max-width: 700px) 100vw, 380px")
        if what == "shot":
            return '<figure class="shot">%s<figcaption>%s</figcaption></figure>' % (
                wide(name, words, True, "(max-width: 1160px) 100vw, 1160px"), html.escape(words))
        fail("unknown {{%s}}" % match[1])

    ids = {}
    done = []
    for slug, (page, body) in pages.items():
        url = "%s/%s/" % (SITE, slug)
        trail = [("Bloxov", SITE + "/")]
        if "/" in slug:
            parent = slug.split("/")[0]
            trail.append((pages[parent][0]["nav"], "%s/%s/" % (SITE, parent)))
        trail.append((page["nav"], url))
        data = {"@context": "https://schema.org", "@graph": [
            {"@type": "WebPage", "@id": url, "url": url, "name": page["title"], "description": page["description"],
             "inLanguage": "en", "dateModified": page["updated"], "primaryImageOfPage": "%s/pages/%s-share.jpg" % (SITE, page["hero"]),
             "isPartOf": {"@id": SITE + "/#website"}, "about": {"@id": SITE + "/#game"}},
            {"@type": "BreadcrumbList", "itemListElement": [
                {"@type": "ListItem", "position": n, "name": name, "item": link} for n, (name, link) in enumerate(trail, 1)]}]}

        def links(slugs: list) -> str:
            return "".join('<a href="/%s/"%s>%s</a>' % (s, ' aria-current="page"' if s == slug else "", pages[s][0]["nav"]) for s in slugs)

        crumbs = '<p class="crumbs">%s</p>' % " / ".join(
            '<a href="%s/">%s</a>' % (link[len(SITE):].rstrip("/"), name) for name, link in trail[1:-1]) if len(trail) > 2 else ""
        date = datetime.date.fromisoformat(page["updated"])
        fields = {
            "title": html.escape(page["title"]), "description": html.escape(page["description"]), "url": url,
            "share": "%s/pages/%s-share.jpg" % (SITE, page["hero"]), "h1": html.escape(page["h1"]), "lead": html.escape(page["lead"], quote=False),
            "data": json.dumps(data, ensure_ascii=False).replace("</", "<\\/"), "crumbs": crumbs,
            "discord": discord_url(), "nav": links(HEADER), "all_links": links(ORDER) + '<a href="/privacy/">Privacy</a>',
            "hero": wide(page["hero"], page["alt"], False, "100vw"), "body": re.sub(r"\{\{([^}]+)\}\}", token, body),
            "updated_text": "%d %s" % (date.day, date.strftime("%B %Y")),
        }
        text = re.sub(r"\{(\w+)\}", lambda m: fields[m[1]], template)
        ids["/%s/" % slug] = set(re.findall(r'id="([^"]+)"', text))
        # A changed file is a new address, so nobody keeps an old stylesheet or picture.
        text = re.sub(r'(?<=["\s])/pages/([\w.-]+)(?=["\s])', lambda m: "/pages/%s?h=%s" % (
            m[1], hashlib.sha256((SRC / "files" / m[1]).read_bytes()).hexdigest()[:8]), text)
        done.append((slug, page, text))

    ids["/"] = ids["/privacy/"] = {"delete"}
    for slug, page, text in done:   # every link between the pages goes somewhere
        for link in re.findall(r'href="(/[^"]*|#[^"]*)"', text):
            target, _, anchor = link.partition("#")
            target = target or "/%s/" % slug
            if target.startswith(("/pages/", "/brand/", "/favicon")):
                continue
            if target not in ids or anchor and anchor not in ids[target]:
                fail("%s links to %s, which doesn't exist" % (slug, link))
        if relative:
            up = "../" * (slug.count("/") + 1)
            text = re.sub(r'(?<=[" ])/(pages|brand)/', lambda m: "%s%s/" % (up, m[1]), text)
            text = re.sub(r'href="/([^"#]*)(#[^"]*)?"', lambda m: 'href="%s"' % (
                SITE + "/" + m[1] if m[1] in ("", "privacy/", "favicon.ico") else up + m[1] + "index.html" + (m[2] or "")), text)
            text = re.sub(r"\?h=\w+", "", text)
        file = out / slug / "index.html"
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")
    return [("%s/%s/" % (SITE, slug), page["updated"]) for slug, page, _ in done]


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    os.makedirs(sys.argv[1], exist_ok=True)
    print("site_pages: %d pages written" % len(build(sys.argv[1], "--relative" in sys.argv)))
