#!/usr/bin/env bash
# Tests for git-sign-push. A throwaway GPG key and a local bare remote stand in
# for the YubiKey and GitHub.
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/git-sign-push.sh"
work="$(mktemp -d)"
export GNUPGHOME="$work/gnupg"
trap 'gpgconf --kill gpg-agent 2>/dev/null || true; rm -rf "$work"' EXIT

mkdir -m 700 "$GNUPGHOME"
gpg --batch --passphrase '' --quick-gen-key 'Test <test@example.invalid>' \
  ed25519 sign never 2>/dev/null
fpr="$(gpg --list-keys --with-colons | awk -F: '/^fpr/ {print $10; exit}')"
echo "$fpr:6:" | gpg --import-ownertrust 2>/dev/null

export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name Test
git config --global user.email test@example.invalid
git config --global user.signingkey "$fpr"
git config --global init.defaultBranch main
git config --global commit.gpgsign false
git config --global push.default current
git config --global push.autoSetupRemote true

fail() { echo "FAIL: $*" >&2; exit 1; }

# new_repo NAME: clone of a bare remote. origin/main has one commit.
# The clone is on a new local branch "feature".
new_repo() {
  git init -q --bare "$work/$1.git"
  git clone -q "$work/$1.git" "$work/$1" 2>/dev/null
  git -C "$work/$1" commit -q --allow-empty -m base
  git -C "$work/$1" push -q origin main
  git -C "$work/$1" remote set-head origin -a >/dev/null
  git -C "$work/$1" switch -q -c feature
}

# Case 1: branch with no upstream. The script signs and pushes all commits.
new_repo one
git -C "$work/one" commit -q --allow-empty -m a
git -C "$work/one" commit -q --allow-empty -m b
(cd "$work/one" && bash "$script")
sigs="$(git -C "$work/one" log --format=%G? origin/main..origin/feature | sort -u)"
[ "$sigs" = G ] || fail "case 1: signature statuses are '$sigs', expected G"

# Case 2: branch with upstream. The pushed commit keeps its SHA.
# The script signs only the new commit.
new_repo two
git -C "$work/two" commit -q --allow-empty -m pushed
git -C "$work/two" push -q 2>/dev/null
pushed="$(git -C "$work/two" rev-parse HEAD)"
git -C "$work/two" commit -q --allow-empty -m new
(cd "$work/two" && bash "$script")
git -C "$work/two" merge-base --is-ancestor "$pushed" origin/feature \
  || fail "case 2: the script rewrote a published commit"
[ "$(git -C "$work/two" log --format=%G? -1 origin/feature)" = G ] \
  || fail "case 2: the new commit is not signed"

# Case 3 (must fail): signing fails. The script exits non-zero.
# The branch is unchanged, nothing is pushed, and no rebase is in progress.
new_repo three
git -C "$work/three" commit -q --allow-empty -m c
before="$(git -C "$work/three" rev-parse HEAD)"
if (cd "$work/three" && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.signingkey \
  GIT_CONFIG_VALUE_0=0000000000000000 bash "$script" 2>/dev/null); then
  fail "case 3: the script succeeded with a bad key"
fi
[ "$(git -C "$work/three" rev-parse HEAD)" = "$before" ] \
  || fail "case 3: the branch changed"
[ -z "$(git -C "$work/three" ls-remote origin feature)" ] \
  || fail "case 3: the script pushed"
[ ! -d "$(git -C "$work/three" rev-parse --git-path rebase-merge)" ] \
  || fail "case 3: a rebase is still in progress"

echo "PASS: 3 cases"
