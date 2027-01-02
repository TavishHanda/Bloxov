# Real cover, and Raijin stays home

For Tavish: enemies behind cover are properly hidden now, and if any bit of them shows they move or shoot instead of standing there. Raijin goes back
to his lab once he loses sight of you, and can't be lured up to the deck.

Changelog:
- **No more enemies standing behind cover with their head showing** (the owner, 2027-01-02: "my playtester could just see a sliver of Orbit's head ... he was
  just standing behind the ramp and doing nothing because he thought he was behind cover"). Cover has to hide the whole body now, not just the middle of it; with
  part of it still showing, an enemy takes a step farther in, or fights. If you can see any bit of an enemy's head or shoulders in a fight, it can see you
  too. Every enemy, not only bosses. At Riptide's blown ramp, Orbit stood like that for up to 2.9 seconds at a time in 0.43; now half a second at most.
- **A boss shot where he was hiding** thinks again instead of staying there.
- **Online, a shot from an enemy half behind a corner counts;** your game threw it away as "through the wall" though you could see each other.
- **Raijin goes back to the lab when he loses you** (the owner: "can we make him reset towards teh lab after he loses LOS? i dont want players baiting him up to
  the deck"). He comes out after you only while he sees you and never above the deck over the lab; past that he falls back, firing. He makes no trips out
  of the lab and doesn't walk up to noises on the decks above. He isn't a free kill on the way home: he turns and shoots as soon as you're in view.
- As hard as before in test duels (Raijin won 47 of 72 before, 40 after; Orbit 24 and 23 of 36). No net version change.
