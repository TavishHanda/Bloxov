# The phone apps (Android and iPhone)

Read before touching the Android / iOS export presets, `tools/build_phone.sh`, `scripts/phone_app.gd` or `.github/workflows/phones.yml`.
Store rules: `docs/STORE_RULES.md`. Touch controls: `docs/context/CONTROLS.md`.

- **Owner's decisions:** Apple and Google Play at the same time (2026-12-26). The phone game is separate: its own accounts
  and gem balance, no crossplay with web / Steam. The web game stops working on phones once the store versions are out.
- **App id:** `com.bloxov.game` on both stores; it can never change after the first upload. Test builds are
  `com.bloxov.game.test`, so they sit next to the store version.
- **Building:** `tools/build_phone.sh apk` / `ios` (its header has what it needs). Both export on Linux; compiling the iPhone
  app needs Xcode, which GitHub's Mac machines have (free for this public repo). Build number = version (0.41.81 -> 4181):
  the stores refuse a number they've seen.
- **Checking:** "Phone builds" on GitHub opens the Android app on an emulator and the iPhone app on a simulator and keeps
  their pictures. Neither says anything about speed, heat or memory: that takes real phones.
- **Keys** never go in the repo. The key test builds are signed with is in the owner's project files (`mobile/`). The
  Google upload key and Apple's certificates get made with the store accounts, and live in GitHub's secrets.
- `application/app_store_team_id` in the iOS preset is a stand-in until there's an Apple account (`APPLE_TEAM_ID` replaces it).
- Changing `export_presets.cfg` restarts the game server on merge (`tools/server_deploy_check.sh`).
- **Not done yet:** the Play upload format (`.aab`, needs Godot's Gradle build), signing for the stores, in-app purchases,
  the separate phone accounts, keeping buttons clear of camera notches, tuning on real phones.
