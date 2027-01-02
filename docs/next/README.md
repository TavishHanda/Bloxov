# The next big update

Finished work waits on the `next` branch and goes out together as one version when the owner says so
(owner, 2027-01-02). The rules are in `CLAUDE.md`, "Big updates".

## Adding your change
Your PR goes against `next` and adds one file here, `docs/next/<short-name>.md`:

```
# Short name players would understand

For Tavish: one or two plain sentences on what is different in the game.

Changelog:
- The bullets for CHANGELOG.md (what changed, why, who asked, net version if it went up).
```

One file per change, so two PRs never edit the same lines. A later fix to something still waiting here edits that
change's file. **What is in the next update = the files in this folder on `next`.**

## Urgent fixes
They go to `main` on their own (`CLAUDE.md`). Then bring `main` into `next`:
`git checkout next && git pull && git merge origin/main`, and push. If `config/net_version` on `next` had already gone
up, it must stay higher than `main`'s.

## Releasing (only when the owner says)
1. `git fetch`, check out `next`, merge `origin/main` into it.
2. Take the version the update is named for (the first big one is 0.44.0): set `config/version`, write one
   `CHANGELOG.md` entry from the files here, then delete them (keep this README).
3. Check `config/net_version` is above `main`'s if anything needs it; run the whole smoke test.
4. Commit (`v0.44.0: ...`), push `next`, open a PR from `next` to `main`, and merge it with a **merge commit** (not
   squash), once its full check is green (Windows too) and no Web build is running on `main`. Merging with nothing else in between
   means the same code isn't tested again.
5. Merge `main` back into `next` and push, so the next update starts from what is live. Never delete `next`.
