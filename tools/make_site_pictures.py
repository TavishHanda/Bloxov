"""Makes the pictures and fonts of the website's text pages (web/pages/files): screenshots, bosses, guns and the game's
pixel font, shrunk for the web. Run by hand after picking new screenshots; the results are committed.

Usage: python3 tools/make_site_pictures.py <folder with the Steam screenshots>     (needs Pillow, fonttools, brotli)
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "web" / "pages" / "files"
TEX = ROOT / "assets" / "textures"
## name on the site -> the screenshot it is made from
SHOTS = {
    "fight": "01-frontlines-squad-fight.png", "volt-carousel": "02-park-volt-boss.png",
    "frontlines-street": "03-frontlines-first-person.png", "park-wheel": "05-park-sky-wheel.png",
    "riptide-dock": "06-riptide-dock-fight.png", "looting": "07-looting.png", "extract": "09-park-extract.png",
    "hideout": "10-hideout-campfire.png",
}
LOADING = {"frontlines": "loading_battlegrounds.jpg", "riptide": "loading_riptide.jpg", "park": "loading_park.jpg"}
GUNS = ["pistol", "viper", "jolt", "mutt", "ak", "reaper", "smg", "hornet", "shotgun", "brawler", "sniper", "talon", "arclight"]


def shot(source: Path, name: str) -> None:
    im = Image.open(source).convert("RGB")
    for width in (1600, 800):
        im.resize((width, round(im.height * width / im.width)), Image.LANCZOS).save(OUT / f"{name}-{width}.webp", quality=78, method=6)


def main(folder: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, file in SHOTS.items():
        shot(Path(folder) / file, name)
    for name, file in LOADING.items():
        shot(TEX / file, name)
    # The picture a shared link shows has to be a JPEG or PNG: some apps can't read WebP.
    for name in [*SHOTS, *LOADING]:
        Image.open(OUT / f"{name}-1600.webp").resize((1200, 675), Image.LANCZOS).save(OUT / f"{name}-share.jpg", quality=80)
    for boss in ("bon", "raijin", "ace", "orbit", "volt"):
        Image.open(TEX / "war_table" / f"{boss}.png").convert("RGBA").save(OUT / f"boss-{boss}.webp", lossless=True)
    for gun in GUNS:
        Image.open(ROOT / "assets" / "icons" / "items" / f"{gun}.png").convert("RGBA").save(OUT / f"gun-{gun}.webp", quality=88)
    font = TTFont(ROOT / "assets" / "fonts" / "BloxovJersey15-Regular.ttf")
    font.flavor = "woff2"
    font.save(OUT / "bloxov-jersey.woff2")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
