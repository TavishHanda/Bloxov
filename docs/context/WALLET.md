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
- Every buy goes through `PurchaseCard` (`hideout.purchase`, 0.41.45): ask, BUYING..., PURCHASE COMPLETE or NOT BOUGHT. Use it
  for anything new that costs gems, tokens or a lot of money. `tools/purchase_view.gd` shows its steps.
- Pass XP comes only from PvP raids the server counted (`WalletRules.raid_xp`, added in `NetAccounts._finish`).
  Solo (PvE) raids give none: the server can't check them. The season id in `WalletRules.SEASON`; a new id starts
  every pass over.
- **Test gems:** the server's `BLOXOV_TEST_WALLET` setting (Heroku config var, usernames comma-separated) lets those
  accounts press TEST on the SHOP for free gems and tokens. Unset = nobody.

## Not built yet
- Xsolla on the web (owner chose it 2026-12-08: it's the merchant of record and handles sales tax). It goes in as a
  server-checked purchase like the ones below (a store class in `server/src/purchases.js`, with `check` and `refunded`).

## Real purchases, every store
`GemStore` (`scripts/gem_store.gd`) is what the stores share in the game: a proof is sent until the server has dealt with it.
`PhoneStore` and `SteamStore` extend it, and `GemStore.instance` is the one this game has. The server's side is one class per
store in `server/src/purchases.js`; `Purchases.credit` gives the gems once per purchase, whichever store it was.

## Phone purchases (built 2026-12, switched off)
- **iPhone only.** The owner (2026-12-26) sells nothing on Google Play (`docs/STORE_RULES.md`, "The owner's store decisions"). The
  Google part below is built but stays out: `PhoneStore.ANDROID_SALES`, `PLAY_BILLING=1` in the build, `GOOGLE_PLAY_SERVICE_ACCOUNT` on the server.
- **How it goes:** `PhoneStore` (`scripts/phone_store.gd`, on the root in store builds) opens the store's own sheet, then sends the
  store's proof with `Network.account("gems_buy", {store, proof})`. The Stash API checks it (`server/src/purchases.js`: Apple's
  signature against Apple's root certificate; Google's token by asking Google) and adds the gems once per purchase (table
  `purchases`). Only then is the purchase finished at the store, so a crash or a lost connection never loses paid gems.
- A purchase carries the account id it was made for (`buyer`, sent with the wallet) and is refused for any other account.
- **Prices** shown in the phone app are the store's, in the player's own money. Product ids: `gems_500`, `gems_1100`, `gems_2400`,
  `gems_6500` in both stores (consumable / one-time product), the same packs as `WalletRules.GEM_PACKS`.
- **Refunds** (looked for every 6 hours), every store (owner, 2026-12-26): the gems still there are taken and the rest is owed
  (`wallets.gems_owed`). What they owe **locks** the newest things bought with gems (skins, gun skins, pets), only as many as it takes
  to cover it: `lockedItems` in `purchases.js` works that out from the ledger, so nothing is stored. The wallet carries `owed` and
  `locked`; `WalletRules.usable` is what they may wear. The next gems, bought or given, pay it off first and unlock (the oldest things
  first when only part is paid). The paid pass's rewards wait meanwhile (`claim_problem`), the free ones don't, and stash space is
  never touched. Somebody who is playing hears of a refund with their next wallet change (a raid's pass XP) or sign-in.
- Test purchases (Apple's sandbox and TestFlight, Google's licence testers) give real gems and are marked `test`: Apple's
  reviewers buy that way on the live server.
- **To switch on (iPhone):** the products in the App Store, the settings at the top of `purchases.js` on the phone server, `PhoneStore.ON`.

## Steam purchases (built 2026-12, switched off)
- **How it goes** (Steam's docs: partner.steamgames.com/doc/features/microtransactions/implementation): `SteamStore`
  (`scripts/steam_store.gd`) sends `Network.account("gems_start", {store, product, ticket})`. The Stash API checks the ticket (whose
  Steam this game runs on), keeps an order in `steam_orders` and opens it with Steam (`InitTxn`). Steam asks the player in its overlay
  and tells the game, which sends the order's number as `gems_buy`; the server has Steam take the money (`FinalizeTxn`), then adds the
  gems. The game's word for it is never believed: an order Steam hasn't been paid for gives nothing.
- An order the player agreed to is finished by the server within minutes if the game closes first (`sweepOrders`, every 5 minutes).
- **Prices** are `WalletRules.GEM_PACKS` in US dollars (`STEAM_PRICES`; the smoke test compares them). Steam turns them into the
  player's own money as it's paid. Steam recommends own prices per currency: not done, the owner decides.
- **Refunds and disputes** come from Steam's report every 6 hours and take the gems back, by the same rule as the phones.
- **The switch is the server's `STEAM_GEMS`** (Heroku config var; `.env` on our own host): empty = off, `test` = Steam's sandbox, where
  no money moves, and only the accounts in `BLOXOV_TEST_WALLET` can buy (the gems are real gems), `on` = real sales. It is sent
  with the wallet (`selling`), so it needs no new version of the game. Valve's test app (480) never sells.
- **To switch on**, once Bloxov's app id exists: 1. the id in `SteamBuild.APP_ID`, and a build of that on Steam. 2. On the server
  `STEAM_APP_ID`, `STEAM_WEB_API_KEY` (a publisher key allowed to do microtransactions) and `STEAM_GEMS=test`. 3. Buy a pack in the
  Steam build with a test account, say no once, and close the game once right after agreeing. 4. `STEAM_GEMS=on`.
- Never tried against the real Steam: everything so far is against stand-ins.

## Skins (0.40.14)
- Rarity and prices in `WalletRules.RARITY`, the shop in `WalletRules.SHOP` (id `skin:<character>/<skin>`). The first
  three skins of each character are free; shop skins go on the END of `Characters.SKINS` (the look tag sends the index)
  and of `PLAYABLE_SKINS` in `art_source/scripts/make_character.py`; then re-run it, `make_hand_skins.py` and
  `tools/playable_sheet.gd`.
- Ownership: the server's `Net._set_look` swaps a shop skin the account doesn't own for the free first one (rechecked
  when the wallet loads or changes). The client keeps owned ids in `Characters.owned` (+ `user://owned_skins.json`);
  `Characters.skin_of` falls back for unowned ones. AI PMCs pick from `Characters.free_skins`.
- Each season: add skins to SHOP and a new `SEASON` id. Skins never leave the shop (owner).

## Gun skins (0.40.65)
- Owner's rules (2026-12-22): a skin is for one kind of gun, belongs to the account for good and shows on every gun of
  that kind you hold; a looted gun shows its new holder's own skin. Prices in `WalletRules.GUN_PRICES` (about a third
  under character skins). The iron sights are never repainted.
- `scripts/gun_skins.gd` has the list and rules; shop ids are `gun:<weapon>/<skin>`. The skin worn is `gun_skins` in the
  characters' state. Others hear of it in the look text, a digit per gun after the character's tag; `Net._set_look`
  takes off what the account doesn't own. `HeldGun.instance(weapon, skin)` gives the model.
- The models (0.43.15) are the guns of `gun_kit/` themselves, painted differently: after changing the Hound, Wasp or Lancer there, re-run
  `gun_kit/skins.py`, then `tools/gen_layered.gd` and `tools/gen_gun_skin_pictures.gd`, or the skins keep the old gun.
- A new one: `art_source/scripts/gun_kit/skins.py`, the END of its gun's list in `GunSkins.SKINS`, `WalletRules.SHOP`,
  then `tools/gen_gun_skin_pictures.gd`. New guns go on the end of `GunSkins.ORDER`. All of these need a net version raise.
- Not done: inventory pictures still show the plain gun. Next guns (owner): Stinger, then Mauler.

## Pets (0.41.18)
- Owner's picks and prices (2026-12-23): the same as gun skins, by rarity (`WalletRules.GUN_PRICES`). The ginger cat is free. Shop
  ids are `pet:<look>`; the one you have out is `pet` in the characters' state, read through `HostView.pet()` (the party
  leader's while visiting; the server shows a pet they don't own as the ginger cat).
- `scripts/pet_looks.gd` builds every look out of boxes on the same joints, and `HideoutCat` moves them all. A new one: `LOOKS`
  (and `BUILD`, a builder and `HideoutCat.SOUNDS` for a new kind of animal), `WalletRules.SHOP`, `tools/gen_pet_pictures.gd`,
  `tools/gen_shader_warm.gd`, and a net version raise. `tools/pet_view.gd` shows them in the hideout.
