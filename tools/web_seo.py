"""Makes the web export findable by search engines (0.25.9).

Godot's page is just a canvas, so search engines see almost nothing on it. This script:
  1. sets a descriptive tab title, and keeps it once the game starts (Godot sets the tab title to the
     project name, "Bloxov", on start; the desktop window title stays "Bloxov"),
  2. adds a canonical link (players can land on ?v=<version> after an update, see cache_bust.py),
  3. adds the game's structured data (web/seo/game.json, schema.org VideoGame),
  4. puts a short intro (web/seo/intro.html + intro.css) on the loading screen; it sits inside Godot's
     #status overlay, so it goes away with the loading screen once the game starts,
  5. copies web/robots.txt, builds the text pages (0.41.77, tools/site_pages.py: guide, maps, guns, bosses, updates, FAQ;
     intro.html links to them) and writes sitemap.xml (the game page dated today, the others when they last changed),
  6. gives search the site icon at sizes Google accepts (0.25.22): links web/brand/icon-48/96/192.png, swaps
     Godot's 256 px tab icon for the 192 px one and puts the 16/32/48 px favicon.ico at the site root
     (made by tools/make_web_branding.py; CI copies web/brand before this runs).
  7. (0.29.12) sharpens the loading screen: Godot's splash is the poster shrunk to the boot splash's 1280 px, which
     the browser stretches back up, so its lettering went soft. The page shows the full-size poster with the
     lettering painted out (web/brand/splash.jpg) and the lettering as a vector picture over it
     (web/brand/splash_text.svg), fitted the same way so they line up; both from tools/make_web_branding.py.
  8. (0.41.25) keeps the loading screen up until the hideout is drawn, not just until the game starts (intro.html).
  9. (0.41.54) counts how far visitors get, through the Cloudflare visit counter (web/seo/steps.js). It has to run
     before Cloudflare's script, so it goes in the head as is.
 10. (0.41.84) says plainly when a browser can't run the game (web/seo/cant_run.js). Google's crawler never
     gets into the game, so it sees this card; Godot's own starts with "Error", and Google can drop a page that shows an error.
     The home page has no date in the sitemap: it would change with every release while the words don't, and Google
     stops trusting dates like that.
 11. (0.41.84) writes build/indexnow.json, the pages that changed since the live site; CI tells Bing about them after the
     deploy (IndexNow; the key is public by design: web/<key>.txt).

Usage: python3 tools/web_seo.py build/web
"""
import hashlib
import json
import re
import shutil
import sys
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import site_pages  # noqa: E402

SITE = "https://bloxov.com/"
TITLE = "Bloxov: No Man's Land \u2013 Free Browser Extraction Shooter"
# Ignores Godot's start-up "document.title = 'Bloxov'"; any other title the game sets still goes through.
KEEP_TITLE = """<script>(function(){var d=Object.getOwnPropertyDescriptor(Document.prototype,"title");if(!d||!d.set)return;
Object.defineProperty(document,"title",{configurable:true,get:function(){return d.get.call(document);},
set:function(v){if(v!=="Bloxov")d.set.call(document,v);}});})();</script>
"""
SRC = Path(__file__).resolve().parent.parent / "web"


def replace_once(html: str, old: str, new: str) -> str:
    if html.count(old) != 1:
        sys.exit("web_seo: expected exactly one %r in index.html" % old)
    return html.replace(old, new)


def sharp_splash(html: str) -> str:
    """Point the loading screen at the full-size poster and lay the lettering over it (7. above). Both pictures are
    16:9 with the same fit (Godot's fullsize--true class plus the head include's cover rule), so they line up."""
    def url(name: str) -> str:   # (?h=: a changed picture is a new address, so no browser shows a stale one)
        return "brand/%s?h=%s" % (name, hashlib.sha256((SRC / "brand" / name).read_bytes()).hexdigest()[:10])
    start = html.find('<img id="status-splash"')
    end = html.find(">", start)
    if start < 0 or end < 0 or html.count('<img id="status-splash"') != 1:
        sys.exit("web_seo: the splash <img> not found in index.html")
    tag = html[start:end + 1]
    new = re.sub(r'src="[^"]*"', 'src="%s"' % url("splash.jpg"), tag)
    if new == tag:
        sys.exit("web_seo: the splash <img> has no src")
    title = '<img id="status-title" src="%s" alt="Bloxov: No Man\'s Land">' % url("splash_text.svg")
    return html[:start] + new + "\n" + title + html[end + 1:]


def write_changed(web: Path, sitemap: str) -> None:
    """build/indexnow.json: what CI sends to IndexNow after the deploy, or nothing when no page changed. Never fails the build."""
    key = next(p.stem for p in SRC.glob("*.txt") if re.fullmatch(r"[0-9a-f]{32}", p.stem))
    shutil.copy(SRC / (key + ".txt"), web / (key + ".txt"))
    # (Cloudflare turns away Python's own name for itself.)
    ask = urllib.request.Request(SITE + "sitemap.xml", headers={"User-Agent": "Mozilla/5.0 (site build)"})
    try:
        with urllib.request.urlopen(ask, timeout=20) as answer:
            live = set(answer.read().decode("utf-8").splitlines())
    except (OSError, ValueError) as err:
        print("web_seo: couldn't read the live sitemap, so nothing goes to IndexNow (%s)" % err)
        return
    urls = [re.search("<loc>(.*?)</loc>", line).group(1) for line in sitemap.splitlines()
            if "<loc>" in line and line not in live]
    if urls:
        (web.parent / "indexnow.json").write_text(json.dumps({
            "host": "bloxov.com", "key": key, "keyLocation": SITE + key + ".txt", "urlList": urls}), encoding="utf-8")
    print("web_seo: %d changed pages for IndexNow" % len(urls))


def main(build_dir: str) -> None:
    web = Path(build_dir)
    html_path = web / "index.html"
    html = html_path.read_text(encoding="utf-8")

    start = html.find("<title>")
    end = html.find("</title>", start)
    if start < 0 or end < 0:
        sys.exit("web_seo: <title> not found in index.html")
    data = json.loads((SRC / "seo" / "game.json").read_text(encoding="utf-8"))  # fails the build if malformed
    head = (
        "<title>%s</title>\n" % TITLE
        + KEEP_TITLE
        + '<link rel="canonical" href="%s">\n' % SITE
        + '<meta name="robots" content="max-image-preview:large">\n'  # full-size pictures in results
        + '<link rel="icon" href="/favicon.ico">\n'
        + "".join('<link rel="icon" type="image/png" sizes="{0}x{0}" href="/brand/icon-{0}.png">\n'.format(n)
                  for n in (192, 96, 48))
        + '<script type="application/ld+json">%s</script>\n' % json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
        + "<script>%s</script>\n" % (SRC / "seo" / "steps.js").read_text(encoding="utf-8").strip()
        + "<style>%s</style>\n" % (SRC / "seo" / "intro.css").read_text(encoding="utf-8").strip()
    )
    html = html[:start] + head + html[end + len("</title>"):]
    intro = (SRC / "seo" / "intro.html").read_text(encoding="utf-8").strip().replace("{discord}", site_pages.discord_url())
    html = replace_once(html, '<div id="status">', '<div id="status">\n' + intro)
    html = sharp_splash(html)
    html = replace_once(html, "setStatusMode('hidden');", "window.bloxovReveal(() => setStatusMode('hidden'));")
    html = replace_once(html, "displayFailureNotice(missingMsg + missing.join('\\n'));", "bloxovCantRun(missing);")
    html = replace_once(html, "\t\tif (err instanceof Error) {\n\t\t\tsetStatusNotice(err.message);\n\t\t} else if (typeof err === 'string') {\n"
                        "\t\t\tsetStatusNotice(err);\n\t\t} else {\n\t\t\tsetStatusNotice('An unknown error occurred.');\n\t\t}\n",
                        "\t\tbloxovDidntLoad(err);\n")
    html = replace_once(html, "\t\tsetStatusMode('notice');", "\t\tbloxovNotLoading();\n\t\tsetStatusMode('notice');")
    html = replace_once(html, "\tfunction displayFailureNotice(err) {",
                        (SRC / "seo" / "cant_run.js").read_text(encoding="utf-8") + "\tfunction displayFailureNotice(err) {")
    html_path.write_text(html, encoding="utf-8")

    shutil.copy(SRC / "robots.txt", web / "robots.txt")
    shutil.copy(SRC / "brand" / "favicon.ico", web / "favicon.ico")  # cache_bust.py keeps it
    if (web / "index.icon.png").exists():
        shutil.copy(SRC / "brand" / "icon-192.png", web / "index.icon.png")
    pages = "".join("  <url><loc>%s</loc><lastmod>%s</lastmod></url>\n" % page for page in site_pages.build(web))
    sitemap = (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        "  <url><loc>%s</loc></url>\n"
        "%s"
        "  <url><loc>%sprivacy/</loc></url>\n"
        "</urlset>\n" % (SITE, pages, SITE)
    )
    (web / "sitemap.xml").write_text(sitemap, encoding="utf-8")
    write_changed(web, sitemap)
    print("web_seo: title, canonical, icons, structured data, intro, text pages, robots.txt and sitemap.xml done")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
