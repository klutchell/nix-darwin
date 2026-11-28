#!/usr/bin/env bash
# Tests for claude-review-gates. Each case pipes hook events into the script
# and checks the exit code of the last event.
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/claude-review-gates.sh"
XDG_STATE_HOME="$(mktemp -d)"
export XDG_STATE_HOME
trap 'rm -rf "$XDG_STATE_HOME"' EXIT

cases=0
sid=

# ev EVENT TOOL KEY VALUE: print one hook event for session $sid. An event
# with a tool puts KEY in tool_input. An event without a tool puts KEY at the
# top level.
ev() {
  jq -n --arg sid "$sid" --arg e "$1" --arg t "$2" --arg k "$3" --arg v "$4" '
    {session_id: $sid, hook_event_name: $e}
    + if $t == "" then {($k): $v}
      else {tool_name: $t, tool_input: {($k): $v}} end'
}

# send EVENT TOOL KEY VALUE: run the script on one event. Print the exit code.
send() {
  local rc=0
  ev "$@" | bash "$script" 2>/dev/null || rc=$?
  echo "$rc"
}

post_skill() { send PostToolUse Skill skill "$1" >/dev/null; }
post_bash() { send PostToolUse Bash command "$1" >/dev/null; }
prompt() { send UserPromptSubmit '' prompt "$1" >/dev/null; }

# expect N CASE COMMAND: a PreToolUse Bash event for COMMAND exits with N.
expect() {
  local rc
  rc="$(send PreToolUse Bash command "$3")"
  [ "$rc" = "$1" ] || { echo "FAIL: case $2: exit $rc, want $1" >&2; exit 1; }
  cases=$((cases + 1))
}

sid=s1
expect 2 1 'git commit -s -m x'

sid=s2
post_skill simplify
expect 0 2 'git commit -s -m x'
post_bash 'git commit -s -m x'
expect 2 3 'git commit -s -m y'

sid=s4
expect 2 4 'cd repo && git -C . commit -m x'

sid=s5
expect 0 5 'git log --grep=commit'

sid=s6
expect 0 6 'git commit-tree HEAD^{tree}'

sid=s7
expect 2 7 'gh pr create --draft --fill'

sid=s8
post_skill code-review
expect 0 8 'gh pr ready 12'

sid=s9
post_skill ponytail-help
expect 2 9 'gh pr create'

sid=a
post_skill simplify
sid=b
expect 2 10 'git commit -m x'

sid=s11
prompt /simplify
expect 0 11 'git commit -m x'

sid=s12
prompt 'please /simplify later'
expect 2 12 'git commit -m x'

echo "PASS: $cases cases"
