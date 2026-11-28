#!/usr/bin/env bash
# Sign each unpushed commit on the current branch, verify the signatures, push.
# The user runs this script outside the sandbox. Agent-written hooks and
# fsmonitor stay disabled, because agents could have touched this worktree.
set -euo pipefail

git_safe() { git -c core.hooksPath=/dev/null -c core.fsmonitor=false "$@"; }

git_safe fetch --no-tags origin

# A branch with an upstream re-signs only its unpushed commits.
# A branch with no upstream re-signs everything after the default branch.
if base="$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null)"; then
  :
elif base="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)"; then
  :
else
  echo "error: origin/HEAD is not set; run: git remote set-head origin -a" >&2
  exit 1
fi

if [ -z "$(git rev-list "$base..HEAD")" ]; then
  echo "Nothing to sign: HEAD has no commits after $base."
  exit 0
fi

# --force-rebase re-creates (and so signs) commits that already sit on $base.
if ! git_safe rebase --force-rebase --gpg-sign "$base"; then
  git_safe rebase --abort 2>/dev/null || true
  echo "error: the rebase or the signing failed; the branch is unchanged" >&2
  exit 1
fi

unsigned="$(git log --format='%G? %h %s' "$base..HEAD" | grep -v '^G ' || true)"
if [ -n "$unsigned" ]; then
  printf 'error: these commits have no good signature; nothing pushed:\n%s\n' \
    "$unsigned" >&2
  exit 1
fi

git_safe push
