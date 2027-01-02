#!/usr/bin/env bash
# What a "Web build" run has to do (.github/workflows/web.yml, its first job). Minutes cost money once the repo is private,
# so nothing is tested twice and small changes get the short check. Usage: tools/ci_plan.sh <event> <branch> <live commit>
#   event: push, pull_request or workflow_dispatch    branch: the branch pushed (ignored for the other two)
#   live commit: what the website runs (from its version.txt), or nothing
# Prints, for $GITHUB_OUTPUT (reasons go to stderr):
#   checks=none|quick|full   quick: gameplay test on Linux   full: quick + server pack, website export, Windows
#   api=true|false           the account server's tests too (always with full)
#   site=true|false          build the website and deploy it (main only)
# The full check must have passed on exactly this code (docs aside) before anything ships; then it isn't repeated.
# CI_PASSED (for trying it out): "<tree> quick|full" lines instead of asking GitHub.
set -uo pipefail
event="${1:?event}"; branch="${2:-}"; live="${3:-}"
say() { echo "ci_plan: $*" >&2; }

# Changes here never reach players: tests, notes, the alarm, the host's scripts (installed by hand), the other workflows.
small='^(tests/|docs/|alarm/|deploy/|\.github/workflows/(phones|alarm|server_nightly)\.yml$|\.gitignore$|.*\.md$)'
# The files changed since a commit; fails when that commit isn't known here.
changed() { [ -n "$1" ] && git rev-parse -q --verify "$1^{commit}" > /dev/null && git diff --no-renames --name-only "$1" HEAD; }
only_small() { [ -z "$1" ] || ! grep -qvE "$small" <<< "$1"; }

need=full; site=false; files=""
case "$event" in
  workflow_dispatch) [ "$branch" = main ] && site=true;;   # (by hand: always the full check, and a deploy on main)
  pull_request)   # (against main only)
    if files=$(changed "$(git merge-base origin/main HEAD)") && only_small "$files"; then need=quick; fi;;
  push)
    if [ "$branch" = main ]; then
      # Compared with what is live, not with the last push: that push's run may have failed or been cancelled.
      if files=$(changed "$live") && only_small "$files"; then need=quick; else site=true; fi
    else
      need=quick
      files=$(changed "$(git merge-base origin/main HEAD)") || files="server/"
    fi;;
esac
api=false; { [ "$need" = full ] || grep -q '^server/' <<< "$files"; } && api=true

# This code, and the commits before it that differ from it only in docs.
trees=""
for c in $(git rev-list --first-parent -n 30 HEAD); do
  git diff --quiet --no-renames "$c" HEAD -- . ':(exclude)docs' ':(exclude,glob)**/*.md' || break
  trees="$trees $(git rev-parse "$c^{tree}")"
done
# What earlier runs passed on that code.
passed() {
  if [ -n "${CI_PASSED+x}" ]; then
    while read -r tree level; do [[ " $trees " == *" $tree "* ]] && echo "$level"; done <<< "$CI_PASSED"
    return 0
  fi
  local runs id
  runs=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/web.yml/runs?status=success&per_page=100" \
    --jq '.workflow_runs[] | "\(.head_commit.tree_id) \(.id)"') || return 0
  while read -r tree id; do
    [[ " $trees " == *" $tree "* ]] || continue
    gh api "repos/$GITHUB_REPOSITORY/actions/runs/$id/jobs" --jq '[.jobs[] | select(.conclusion == "success") | .name]
      | if index("Full check (Windows)") and index("Full check (Linux)") then "full"
        elif index("Quick check") or index("Full check (Linux)") then "quick" else empty end'
  done <<< "$runs"
}
checks=$need
done_already=$(passed)
if grep -qx full <<< "$done_already" || { [ "$need" = quick ] && grep -qx quick <<< "$done_already"; }; then checks=none; fi
say "needs the $need check; already passed on this code: $(sort -u <<< "$done_already" | xargs)"
echo "checks=$checks"; echo "api=$api"; echo "site=$site"
