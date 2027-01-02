# Boss fights

For Tavish: bosses don't stand there when you break line of sight any more. They hold their aim on your corner for a second, then push, come round
the side, move or patch up. Raijin pushes while he's healthy and backs off to patch up when he's low. All of them have to reload now, and two of
you shooting one no longer makes him spin.

Changelog:
- The owner (2027-01-02): "you can like merge it, but make sure like I didn't already change the behavior", then picked this update for it. No net version
  change: the AI runs on the server.

**Bosses decide what to do instead of standing there** (the owner, 2026-12-30: "I don't like how bosses just stand still for 5 seconds. Like when they break
line of sight ... they should have like a list of things they do. If they think pushing is good, they should push. If they think healing is good, they should
heal. If they think repositioning is good, they should", and "make like the bosses fun to fight"). Bon, Raijin, Ace and Orbit (`scripts/boss_ai.gd`); Volt keeps his own:
- **They still hold their aim on your corner for a second** after you duck behind it (0.43.10) and fire 0.2 s after you peek there again, stepping from side to
  side meanwhile. Only then do they pick a plan. Of 12 quick peeks, every boss answers 12, as before.
- **Then they weigh five things** and do the best one: come after you, come round the other way, fire at your corner for about a second
  while they keep moving, run to a spot that watches where you'd come out, or get behind something and patch up. It used to be up to 5 seconds of firing at the corner
  on the spot, then up to three patch-ups in a row.
- **They answer what you do:** reload or heal and they're likelier to come; go back to the same corner and they're likelier to come round it. They don't repeat
  themselves, and they call out what they're doing.
- **Who they are:** Raijin comes after you while he's healthy and doesn't patch up; under 45% he stops coming, backs out of
  your sight and patches up, and with none left he comes at you again (the owner, Dec 30: "Raijin should come at u at high hp and heal at low like normal"). Ace goes round you and comes quietly. Bon comes at you but stays by his guards. Orbit keeps you
  pinned and moves; stuck in a corner he runs for a new spot, and with his guards dead he comes himself.
- **Your openings:** their guns run empty after a full magazine now and take 2.5 seconds to reload (they never did; Raijin gets two magazines' worth first, 60 shots), and one hit while they patch up stops it and
  costs them that patch-up. One patch-up at a time, at least 12 seconds apart in a fight.
- **In test fights** (same players, before and after): standing still 19% of a fight before, 5% after, nearly all of it patching up out of sight.
  Health, damage and aim are unchanged. As hard as before: of 72 duels each, a test player won 29 against Raijin before and 28 now, Ace 47 and 44,
  Bon 58 and 52, Orbit 48 and 48.
- **Shot over and over, an enemy comes back up between two jolts;** it was held leaning over for as long as the hits came.

**Bosses don't spin between two players any more** (the owner, 2026-12-30: "ive been hearing "weird" behavioru from raijin"):
- **Two of you shooting the same enemy:** every hit used to turn it round to whoever fired it, Raijin about twice a second, so he spun on the spot between
  you and shot sideways. It turns on whoever shoots it as before, then stays on them 2 to 3 seconds while it can see them. Every enemy, not only bosses.
- **Someone moving about on the deck above it:** each footstep stopped it to look round, so it turned on the spot and never got going. It looks round at
  a new quiet sound once every 4 seconds at most now. Shots still turn it at once.
- **After patching up,** nobody gets up and fires at the corner you left long before.
