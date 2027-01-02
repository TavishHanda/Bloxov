# Server alarm

Asks `https://play.bloxov.com/health` every minute and sends a message when the game server stops answering (3 checks in a
row, so about 3 minutes) and when it's back. It must run somewhere **other than** the game server. Nothing in the game
uses it: it can be off, moved or deleted and the game is the same.

Where messages go is the secret `ALARM_WEBHOOK`: a Discord webhook address, or an ntfy topic (`https://ntfy.sh/` plus a
long name nobody can guess). Never write the address in the repo.

## On Heroku (paid by the student credit)
GitHub > Actions > **Server alarm** > Run workflow:
- **on**: tests it, creates the Heroku app `bloxov-alarm` if needed, sends a test message and starts it. Run it again after
  changing anything in `alarm/` (nothing deploys it by itself).
- **off**: stops it.

Needs the repository secrets `HEROKU_API_KEY` (already there for the game server) and `ALARM_WEBHOOK`, and the Eco dynos
plan switched on in Heroku > Account settings > Billing (US$5 a month; one alarm fits in its 1000 hours).

**Cost (checked 2027-01-02):** the credit is US$13 a month and unused credit doesn't carry over. Eco $5 plus the accounts
database $5 is $10 **once the game server on Heroku is off** (after the move, `docs/OVH_MOVE.md`). While Heroku's game
server (Basic, $7) is also running it's $17, and the $4 over is charged to the card. So: turn the alarm on after the move,
and turn it off if you go back to Heroku.

## Moving it or stopping it for good
- **Stop:** run the workflow with **off**, then switch off the Eco plan in Heroku's billing page (it's charged even with
  nothing running). Delete the app `bloxov-alarm` if you like.
- **Move:** any computer or host that stays on, with Node 22, and isn't the game server. Copy `alarm.js` and run it with
  the address in `ALERT_URL`:
  `ALERT_URL=... node alarm.js` (test first with `--test`). Then run the workflow with **off**.
- Or skip our program: any free uptime checker pointed at `/health` does the same job (it answers 503 when no game server
  is up).

## Good to know
- It only says "down" when **no** game server answers; one of the four failing says nothing.
- The switch-over and a move to a bigger server can set it off. That's expected.
- It keeps nothing between restarts (Heroku restarts it about once a day). If the server comes back in the very minute of a
  restart, the "back up" message is lost.
