class_name Community
extends RefCounted
## The community's Discord (owner, 2027-01-02). The address lives only here: the main screen and the hideout's Escape
## menu open it, and tools/site_pages.py reads this line for the website (tools/web_seo.py for the loading screen).
## The invite was checked on 2027-01-02: it never expires.

const DISCORD_URL := "https://discord.gg/Fws9PYfqBT"


## Discord is 13 and up: no button for a player the phone's age check hasn't cleared (AgeCheck: under 13, or no answer
## yet where the store owes one). Computers and the web give no age, so it shows.
static func shown() -> bool:
	return AgeCheck.answer != AgeCheck.ASKING and AgeCheck.block_text() == ""


static func open_discord() -> void:
	OS.shell_open(DISCORD_URL)
