# Fewer ping spikes online

For Tavish: when a raid starts, the other raids on that server no longer freeze for about a second, and the ping in the corner
no longer starts a raid with a number from the loading screen. A slow game (low FPS) still makes the ping higher.

Changelog:
- **A raid starting no longer freezes the other raids on its server** (Tavish: "the ping is still spiking so much"). Every new raid
  built the map's walking map for the AI again, which stopped the whole server for about 1.2 seconds on the live machine. The server now builds it
  once per map when it starts, and all raids share it. The AI walks exactly the same ways.
- The ping is only measured once you're playing, not while the raid loads.
- The server's log now has the true length of its slowest frame (it never said more than 0.15 s), and how long a player's own frames
  take next to their ping, so a slow game can be told from a slow connection.
- Net version 90.
