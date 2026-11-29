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
  ed25519 sign never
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

# other NAME BRANCH: a second clone of NAME's remote, on BRANCH. The second
# clone pushes commits that the first clone has not fetched.
other() {
  git clone -q -b "$2" "$work/$1.git" "$work/$1-other" 2>/dev/null
}

statuses() { git -C "$work/$1" log --format=%G? "$2" | sort -u; }
remote_sha() { git -C "$work/$1" ls-remote origin refs/heads/feature | cut -f1; }

# edit NAME FILE MESSAGE: write FILE in clone NAME and commit it.
edit() {
  echo "$3" >"$work/$1/$2"
  git -C "$work/$1" add "$2"
  git -C "$work/$1" commit -q -m "$3"
}

# autosquash NAME FORK: fold the fixup commits after FORK in clone NAME.
autosquash() {
  GIT_SEQUENCE_EDITOR=true git -C "$work/$1" rebase -q -i --autosquash "$2"
}

# Case 1: branch with no upstream. The script signs and pushes all commits.
new_repo one
git -C "$work/one" commit -q --allow-empty -m a
git -C "$work/one" commit -q --allow-empty -m b
(cd "$work/one" && bash "$script")
[ "$(statuses one origin/main..origin/feature)" = G ] \
  || fail "case 1: not every commit is signed"

# Case 2: branch with upstream, and origin/main moved. The script rebases onto
# the new origin/main, signs both branch commits and force-pushes.
new_repo two
git -C "$work/two" commit -q --allow-empty -m pushed
git -C "$work/two" push -q 2>/dev/null
git -C "$work/two" commit -q --allow-empty -m new
other two main
git -C "$work/two-other" commit -q --allow-empty -m main-moved
git -C "$work/two-other" push -q origin main
(cd "$work/two" && bash "$script")
git -C "$work/two" merge-base --is-ancestor origin/main origin/feature \
  || fail "case 2: feature is not on the new origin/main"
[ "$(git -C "$work/two" rev-list --count origin/main..origin/feature)" = 2 ] \
  || fail "case 2: expected 2 branch commits"
[ "$(statuses two origin/main..origin/feature)" = G ] \
  || fail "case 2: not every branch commit is signed"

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
[ -z "$(remote_sha three)" ] || fail "case 3: the script pushed"
[ ! -d "$(git -C "$work/three" rev-parse --git-path rebase-merge)" ] \
  || fail "case 3: a rebase is still in progress"

# Case 4: --keep-base with a new commit on top of the upstream, and
# origin/main moved. The branch keeps its fork point. The script signs both
# branch commits and force-pushes.
new_repo four
fork="$(git -C "$work/four" rev-parse HEAD)"
git -C "$work/four" commit -q --allow-empty -m pushed
git -C "$work/four" push -q 2>/dev/null
git -C "$work/four" commit -q --allow-empty -m new
other four main
git -C "$work/four-other" commit -q --allow-empty -m main-moved
git -C "$work/four-other" push -q origin main
(cd "$work/four" && bash "$script" --keep-base)
[ "$(git -C "$work/four" rev-parse origin/feature~2)" = "$fork" ] \
  || fail "case 4: the fork point changed"
[ "$(statuses four "$fork..origin/feature")" = G ] \
  || fail "case 4: not every branch commit is signed"

# Case 5 (must fail): the remote branch has a commit that the local branch
# lacks. The script exits non-zero, and the remote branch is unchanged.
new_repo five
git -C "$work/five" commit -q --allow-empty -m mine
git -C "$work/five" push -q 2>/dev/null
other five feature
git -C "$work/five-other" commit -q --allow-empty -m theirs
git -C "$work/five-other" push -q
remote_before="$(remote_sha five)"
git -C "$work/five" commit -q --allow-empty -m mine-2
if (cd "$work/five" && bash "$script" 2>/dev/null); then
  fail "case 5: the script succeeded"
fi
[ "$(remote_sha five)" = "$remote_before" ] \
  || fail "case 5: the remote branch changed"

# Case 6: --keep-base after a local squash of pushed fixup commits, plus one
# new commit. The script keeps the squash, signs it and force-pushes.
new_repo six
fork="$(git -C "$work/six" rev-parse HEAD)"
edit six f one
edit six f "fixup! one"
edit six g "fixup! one"
git -C "$work/six" push -q 2>/dev/null
pushed_tree="$(git -C "$work/six" rev-parse 'HEAD^{tree}')"
autosquash six "$fork"
edit six h new
(cd "$work/six" && bash "$script" --keep-base)
[ "$(git -C "$work/six" rev-list --count "$fork..origin/feature")" = 2 ] \
  || fail "case 6: expected the squash plus the new commit"
[ "$(git -C "$work/six" rev-parse 'origin/feature~1^{tree}')" = "$pushed_tree" ] \
  || fail "case 6: the squash lost content"
[ "$(statuses six "$fork..origin/feature")" = G ] \
  || fail "case 6: not every branch commit is signed"

# Case 7 (must fail): --keep-base after a local rewrite, and another clone
# pushed a commit to the branch. The script exits non-zero, and the remote
# branch is unchanged.
new_repo seven
edit seven f mine
git -C "$work/seven" push -q 2>/dev/null
other seven feature
edit seven-other t theirs
git -C "$work/seven-other" push -q
remote_before="$(remote_sha seven)"
git -C "$work/seven" commit -q --amend -m mine-reworded
if (cd "$work/seven" && bash "$script" --keep-base 2>/dev/null); then
  fail "case 7: the script succeeded"
fi
[ "$(remote_sha seven)" = "$remote_before" ] \
  || fail "case 7: the remote branch changed"

# Case 8: --keep-base after a local squash of unpushed fixups that edit the
# lines of the pushed commit. A merge of the upstream into HEAD conflicts. The
# script keeps the squash, signs it and force-pushes.
new_repo eight
fork="$(git -C "$work/eight" rev-parse HEAD)"
edit eight f one
git -C "$work/eight" push -q 2>/dev/null
edit eight f "fixup! one"
autosquash eight "$fork"
local_tree="$(git -C "$work/eight" rev-parse 'HEAD^{tree}')"
(cd "$work/eight" && bash "$script" --keep-base)
[ "$(git -C "$work/eight" rev-list --count "$fork..origin/feature")" = 1 ] \
  || fail "case 8: expected only the squash"
[ "$(git -C "$work/eight" rev-parse 'origin/feature^{tree}')" = "$local_tree" ] \
  || fail "case 8: the squash lost content"
[ "$(statuses eight "$fork..origin/feature")" = G ] \
  || fail "case 8: the squash is not signed"

# Case 9 (must fail): case 8, and another clone pushed a commit on top of the
# upstream. The script exits non-zero, and the remote branch is unchanged.
new_repo nine
fork="$(git -C "$work/nine" rev-parse HEAD)"
edit nine f one
git -C "$work/nine" push -q 2>/dev/null
other nine feature
edit nine-other t theirs
git -C "$work/nine-other" push -q
git -C "$work/nine" fetch -q
remote_before="$(remote_sha nine)"
edit nine f "fixup! one"
autosquash nine "$fork"
if (cd "$work/nine" && bash "$script" --keep-base 2>/dev/null); then
  fail "case 9: the script succeeded"
fi
[ "$(remote_sha nine)" = "$remote_before" ] \
  || fail "case 9: the remote branch changed"

# Case 10: plain mode after a local squash of an unpushed fixup that edits the
# line of the pushed commit, and a manual rebase onto a moved origin/main. The
# script keeps the squash on the new origin/main, signs it and force-pushes.
new_repo ten
edit ten f one
git -C "$work/ten" push -q 2>/dev/null
edit ten f "fixup! one"
other ten main
edit ten-other m main-moved
git -C "$work/ten-other" push -q origin main
git -C "$work/ten" fetch -q
autosquash ten origin/main
(cd "$work/ten" && bash "$script")
[ "$(git -C "$work/ten" rev-list --count origin/main..origin/feature)" = 1 ] \
  || fail "case 10: expected only the squash on the new origin/main"
[ "$(statuses ten origin/main..origin/feature)" = G ] \
  || fail "case 10: the squash is not signed"

echo "PASS: 10 cases"
