"""Bloxov's own sounds, in place of plain beeps and clicks: each picked by the owner by ear (2026-12-25, three rounds of
old against new). Built from scratch in tools/bloxov_sound_kit.py, _blocks.py and _materials.py, or cut from
real recordings (_recordings.py). This script owns the
files in MADE; the older make_*.py scripts leave them alone. Re-running gives the same files.

Run from the repo root:  python3 tools/make_bloxov_sounds.py
"""
import bloxov_sound_blocks as blocks
import bloxov_sound_kit as kit
import bloxov_sound_materials as materials
import bloxov_sound_recordings as recordings
import make_hifi_sounds as H

# file: (how it is made, how loud: H.loudness of the version the owner heard, set from the sound it replaced)
MADE = {
    "ui/start": (kit.start, 0.3298),
    "ui/box_drop": (kit.box_drop, 0.09009),
    "world/armor_hit": (lambda: blocks.armor_hit(True), 0.13481),
    "ui/extracted": (lambda: blocks.extracted(True), 0.30584),
    "ui/box": (lambda: blocks.box(True), 0.34147),
    "ui/box_win_1": (lambda: blocks.win(0)(True), 0.24233),
    "ui/box_win_3": (lambda: blocks.win(2)(False), 0.33618),
    "empty": (materials.empty, 0.12808),
    "items/heal_start": (materials.heal_start, 0.19747),
    "world/impact_metal": (materials.impact_metal, 0.21735),
    "ui/equip": (materials.equip, 0.22491),
    "ui/buy": (materials.buy, 0.23759),
    "sell": (materials.sell, 0.37071),
    "ui/died": (materials.died, 0.08882),
    "ui/box_step": (materials.box_step, 0.23373),
    "ui/box_win_2": (materials.win_2, 0.32298),
    "items/loot_valuable": (materials.loot_valuable, 0.32924),
    "world/gear_break": (materials.gear_break, 0.10044),
    "world/grenade_bounce": (materials.grenade_bounce, 0.13572),
    "ui/repair": (materials.repair, 0.17361),
    "world/key_break": (materials.key_break, 0.23204),
    "world/unlock": (materials.unlock, 0.12281),
    "world/alarm": (materials.alarm, 0.48715),
    "world/power_on": (materials.power_on, 0.25434),
    "world/pet_beep": (materials.pet_beep, 0.45834),
    "alert": (recordings.alert, 0.67996),
    "world/locked": (recordings.locked, 0.15727),
    "world/pet_hum": (recordings.pet_hum, 0.17604),
    "hit": (recordings.hit, 0.20578),
    "headshot": (recordings.headshot, 0.28494),
    "kill": (recordings.kill, 0.34242),
    "ui/beep": (recordings.beep, 0.29829),
    "ui/beep_last": (recordings.beep_last, 0.35966),
}
LOOPS = {"world/pet_hum"}   # (only made louder or quieter: a fade at the ends would be heard every time round)


def main():
    for name, (make, loud) in MADE.items():
        x = make()
        y = x * loud / H.loudness(x) if name in LOOPS else H.match(x, loud)
        H.save(name + ".wav", y)
        print(f"{name:22s} {len(y) / H.SR:.2f}s  loudness {H.loudness(y):.4f} (wanted {loud})")


if __name__ == "__main__":
    main()
