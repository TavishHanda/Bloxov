class_name VisitSteps
extends RefCounted
## How far visitors to bloxov.com get (0.41.50, owner: is anyone playing, or do they just leave?): in the hideout, into a
## raid (offline or online), a raid finished, signed in. Each is counted once per page load by the visit counter already
## on the page (web/seo/steps.js, Cloudflare Web Analytics; how to read it: docs/PLAYER_HISTORY.md).
## Web only, and never in the phone or computer versions: they have no analytics (docs/STORE_RULES.md). Send step names
## only, never anything about the player. A new kind of step needs the privacy text looked at (TitleScreen.PRIVACY).
## Like net.gd this leans on no other game scripts.

const HIDEOUT := "1-hideout"
const RAID_OFFLINE := "2-raid-offline"
const RAID_ONLINE := "2-raid-online"
const RAID_FINISHED := "3-raid-finished"
const SIGNED_IN := "signed-in"
const ALL: Array[String] = [HIDEOUT, RAID_OFFLINE, RAID_ONLINE, RAID_FINISHED, SIGNED_IN]

## What this run has reached, each once (for the smoke test, and so the page is asked only once).
static var reached: Array[String] = []


static func reach(step: String) -> void:
	if reached.has(step) or not ALL.has(step):
		return
	reached.append(step)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.bloxovStep && window.bloxovStep('%s')" % step, true)
