# Discord server setup

`setup.js` builds the community server (channels, roles, welcome and rules, AutoMod, the "Want pings?" question). It runs
once from **GitHub > Actions > Discord setup**, using a throwaway bot. It never deletes or renames anything, and running
it again doesn't make things twice. Nothing in the game uses it.

Needs the repository secret `DISCORD_BOT_TOKEN`. Never write the token in the repo or a chat.

## Running it
1. In Discord: Server Settings > Enable Community. Pick "Create one for me" when asked for channels.
2. https://discord.com/developers/applications > New Application > Bot > Reset Token > copy it.
3. Put it in the repo: Settings > Secrets and variables > Actions > New repository secret, `DISCORD_BOT_TOKEN`.
4. Run the workflow. The first run fails with a link: open it, approve the bot, and run the workflow again.

## Afterwards
1. Server Settings > Integrations: remove the bot.
2. Developer Portal > the application > General Information > Delete App (the token stops working).
3. Delete the `DISCORD_BOT_TOKEN` secret.
