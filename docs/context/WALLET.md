# The wallet, the shop and the battle pass (0.40)

Read before touching `scripts/wallet_rules.gd`, `scripts/shop_screen.gd`, the wallet part of `scripts/net_accounts.gd`
or `server/migrations/0003_wallet.sql`. The owner's plan: project file `money/plan.md`. Store rules: `STORE_RULES.md` §5.

## Three kinds of money (owner, 2026-12-08)
- **Earned money**: gear and traders, as before. Never buys tokens, gems or skins.
- **Tokens**: the free cosmetic currency, from the battle pass. Buy the regular shop skins.
- **Gems**: bought with real money. Buy the paid pass, gem-only skins tokens never buy, and PvP stash upgrades (the
  same upgrades earned money buys; gems only skip the grind). None of the three turns into another or into cash.
- No paid random boxes for now (owner). Every skin in the game at 0.40 stays free; only new skins go in `SHOP`.

## How it works
- The wallet is **account-wide** and lives in the Stash API's `wallets` table, not in the PvP profile, so an
  expedition's wipe never touches it. Each change writes a `wallet_ledger` line (append-only, kept without the account
  id when an account is deleted: money records). A change's `ref` is unique, so a retried call counts once.
- The game server owns every change (`NetAccounts._wallet_action`, one at a time per account). The game only asks,
  with `Network.account(action, fields)`: `wallet`, `pass_buy`, `pass_claim` (every reached tier, both tracks),
  `shop_buy {id}`, `stash_gems`, `test_gems`. Answers come through `account_result` with the new wallet; the client
  keeps it in `Network.wallet`.
- Pass XP comes only from PvP raids the server counted (`WalletRules.raid_xp`, added in `NetAccounts._finish`).
  Solo (PvE) raids give none: the server can't check them. The season id in `WalletRules.SEASON`; a new id starts
  every pass over.
- **Test gems:** the server's `BLOXOV_TEST_WALLET` setting (Heroku config var, usernames comma-separated) lets those
  accounts press TEST on the SHOP for free gems and tokens. Unset = nobody.

## Not built yet
- Real gem sales: Steam Microtransactions (needs Bloxov's own Steam app, after the fee), Xsolla on the web (owner chose
  it 2026-12-08: it's the merchant of record and handles sales tax), Apple / Google billing on phones. Each goes in as
  a server-checked purchase that credits gems through `walletApply` with the provider's transaction id as the `ref`,
  plus refund reversals.

## Skins (0.40.14)
- Rarity and prices in `WalletRules.RARITY`, the shop in `WalletRules.SHOP` (id `skin:<character>/<skin>`). The first
  three skins of each character are free; shop skins go on the END of `Characters.SKINS` (the look tag sends the index)
  and of `PLAYABLE_SKINS` in `art_source/scripts/make_character.py`; then re-run it, `make_hand_skins.py` and
  `tools/playable_sheet.gd`.
- Ownership: the server's `Net._set_look` swaps a shop skin the account doesn't own for the free first one (rechecked
  when the wallet loads or changes). The client keeps owned ids in `Characters.owned` (+ `user://owned_skins.json`);
  `Characters.skin_of` falls back for unowned ones. AI PMCs pick from `Characters.free_skins`.
- Each season: add skins to SHOP and a new `SEASON` id. Skins never leave the shop (owner).
