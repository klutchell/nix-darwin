#!/usr/bin/env bash
# Fetch, rebase the current branch onto the fresh default branch, sign every
# commit after it, verify the signatures, push. The user runs this script
# outside the sandbox. Agent-written hooks and fsmonitor stay disabled, because
# agents could have touched this worktree.
#
# Usage: git sign-push [--keep-base]
#   --keep-base  Keep the fork point: rebase onto the merge-base with the
#                default branch, not onto its fresh tip. The script re-signs
#                every commit after the fork point, so a squash or a reword
#                of pushed commits survives.
set -euo pipefail

git_safe() { git -c core.hooksPath=/dev/null -c core.fsmonitor=false "$@"; }

keep_base=false
case "${1:-}" in
  "") ;;
  --keep-base) keep_base=true ;;
  *)
    echo "usage: git sign-push [--keep-base]" >&2
    exit 2
    ;;
esac

git_safe fetch --no-tags origin

upstream="$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null || true)"
default="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)"

if [ -z "$default" ]; then
  echo "error: origin/HEAD is not set; run: git remote set-head origin -a" >&2
  exit 1
fi
base="$default"
if [ "$keep_base" = true ]; then
  base="$(git merge-base HEAD "$default")"
fi

# branch_held_upstream succeeds when an entry in the reflog of the current
# branch contains the upstream. Then a local rewrite (squash, fixup, reword,
# reorder) caused the difference. A fetch writes only the reflog of the remote
# ref, so a commit that someone else pushed is not in the branch reflog.
# Blind spot: a local rebase that drops a held upstream commit passes.
branch_held_upstream() {
  local branch sha
  branch="$(git symbolic-ref -q HEAD)" || return 1
  while read -r sha; do
    git merge-base --is-ancestor "$upstream" "$sha" 2>/dev/null && return 0
  done < <(git reflog show --format=%H "$branch")
  return 1
}

# A rebase onto another base plus a force push would drop remote commits that
# HEAD lacks. When the upstream is the base, the rebase keeps those commits.
# With --keep-base, the guard also accepts a branch that once held the
# upstream.
if [ -n "$upstream" ] && [ "$upstream" != "$base" ] \
  && ! git merge-base --is-ancestor "$upstream" HEAD \
  && ! { [ "$keep_base" = true ] && branch_held_upstream; }; then
  echo "error: $upstream has commits that HEAD lacks; integrate them first" >&2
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

# A push that only adds commits needs no force. A rewritten branch needs the
# lease, which refuses the push if the remote moved after the fetch.
if [ -z "$upstream" ] || git merge-base --is-ancestor "$upstream" HEAD; then
  git_safe push
else
  git_safe push --force-with-lease
fi
