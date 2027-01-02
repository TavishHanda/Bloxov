# The phone apps (Android and iPhone)

Read before touching the Android / iOS export presets, `tools/build_phone.sh`, `scripts/phone_app.gd` or `.github/workflows/phones.yml`.
Store rules: `docs/STORE_RULES.md`. Touch controls: `docs/context/CONTROLS.md`.

- **Owner's decisions:** Apple and Google Play at the same time (2026-12-26). The phone game is separate: its own accounts
  and gem balance, no crossplay with web / Steam. The web game stops working on phones once the store versions are out.
  **Nothing is sold on Android, and Bloxov stays out of the EEA + UK (Google) and the EU (Apple)**: read `docs/STORE_RULES.md`, "The
  owner's store decisions", before any release, store setting or new country, and warn the owner if something would break it.
- **App id:** `com.bloxov.game` on both stores; it can never change after the first upload. Test builds are
  `com.bloxov.game.test`, so they sit next to the store version.
- **Building:** `tools/build_phone.sh apk` / `ios` (its header has what it needs). Both export on Linux; compiling the iPhone
  app needs Xcode, which GitHub's Mac machines have (the dear part once the repo is private). Build number = version (0.41.81 -> 41081):
  the stores refuse a number they've seen.
- **Checking:** "Phone builds" on GitHub (by hand only, choose android, iphone or both) opens the Android app on an emulator and the iPhone app on a simulator and keeps
  their pictures. Neither says anything about speed, heat or memory: that takes real phones.
- **Keys** never go in the repo. The key test builds are signed with is in the owner's project files (`mobile/`). The
  Google upload key and Apple's certificates get made with the store accounts, and live in GitHub's secrets.
- `application/app_store_team_id` in the iOS preset is a stand-in until there's an Apple account (`APPLE_TEAM_ID` replaces it).
- Changing `export_presets.cfg` restarts the game server on merge (`tools/server_deploy_check.sh`).
- **For the stores:** `tools/build_phone.sh aab` makes Google's upload file (Godot's Gradle build). Google's purchase
  plugin (`tools/get_play_billing.sh`, from its pinned source) goes in only with `PLAY_BILLING=1`, which is not to be used now. `ios` puts the App Store part in when `addons/BloxovStore/`
  is there: `tools/ios_store/build.sh` makes it on a Mac, `build.sh test` tries its Godot side on Linux. It's our own because
  the ready-made plugins either had no downloads left (GodotApplePlugins, 2026-12) or can't say which account a purchase is
  for. How buying works: `docs/context/WALLET.md`, "Phone purchases".
- **Phone accounts are separate**, and players are told so: `PhoneApp.separate_note()` (one wording in the app, one in a phone's
  browser, nothing on computers) is on CREATE ACCOUNT, GET GEMS, the purchase card and the test card. The store description says it
  too, and names no other store or platform (Apple's rule).
- **Age checks** (`scripts/age_check.gd`; the rules: `docs/STORE_RULES.md`, "Age checks"): Google's library comes in with the Gradle build
  only (`tools/android_age/`, called through `JavaClassWrapper`, no Java of ours), Apple's through `BloxovStoreKit`. GitHub's emulator
  runs it with Google's own stand-in (`AGE_TEST=1`, a player of 10 to 12) and fails if the answer doesn't arrive.
- **Not done yet:** signing and uploading to the stores (needs the accounts), the separate phone accounts (`docs/OVH_MOVE.md`),
  tuning on real phones.
- **Finding Google's 12 testers** (`scripts/app_test.gd`): a button for web players on Android phones, hidden until `GROUP_URL` and
  `JOIN_URL` are filled in. To switch it on: make a Google Group that anyone can join but where only its owner sees the members,
  add it to the closed test in Play Console (the first closed track, countries set as in `docs/STORE_RULES.md`), fill in both links, and add the testers' emails to the privacy page
  (`web/privacy/`, `docs/STORE_RULES.md`). Take it out again after the release.
- **Camera notches** (`scripts/safe_area.gd`): anything new at the left or right edge calls `SafeArea.fit(control)` once its
  anchors and offsets are set (never inside the hideout menu, which is already moved in); code that draws at an edge itself
  uses `SafeArea.side`. To see it on a PC: `SafeArea.set_side(109.0)` in a 1560x720 window is about an iPhone.
