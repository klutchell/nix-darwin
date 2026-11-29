#!/usr/bin/env bash
# Claude Code review gates: /simplify before each commit, /code-review before
# each PR. One script serves PreToolUse, PostToolUse and UserPromptSubmit; the
# hook JSON on stdin names the event. Exit 2 blocks the tool call and shows
# stderr to Claude.
set -euo pipefail

input="$(cat)"
field() { jq -r "$1 // empty" <<<"$input"; }

state="${XDG_STATE_HOME:-$HOME/.local/state}/claude-gates/$(field .session_id)"
mkdir -p "$state"

# strip_prog: remove heredoc bodies, then change each quoted string to "_".
# Backslash escapes outside quotes stay. Commands in quotes ($(...),
# bash -c, eval) are removed too, so they skip the gates.
strip_prog=$(cat <<'JQ'
gsub("(?<h><<-?[ \t]*\\\\?(?<q>['\"]?)(?<d>\\w+)\\k<q>[^\n]*)\n(?:[\\s\\S]*?\n)?\t*\\k<d>$"; "\(.h)\n")
| gsub("(?<e>\\\\[\\s\\S])|'[^']*'|\"(?:\\\\[\\s\\S]|[^\"\\\\])*\""; .e // "_")
JQ
)
# A git or gh call matches at the start of the command or after a separator,
# and ends at a space, a separator or the end of the line. A commit can have
# an env prefix and VAR=value assignments.
start='(^|[;&|(]\s*)'
end='([[:space:];&|)]|$)'
is_commit() { grep -Eq "${start}(env\s+)?(\w+=\S*\s+)*git(\s+-[Cc]\s+\S+)*\s+commit${end}" <<<"$1"; }
is_pr_open() { grep -Eq "${start}gh\s+pr\s+(create|ready)${end}" <<<"$1"; }

# ran_since SKILL: SKILL ran after the last commit of this session.
ran_since() {
  [ -e "$state/$1" ] && { [ ! -e "$state/commit" ] || [ "$state/$1" -nt "$state/commit" ]; }
}

block() { echo "$1" >&2; exit 2; }

cmd="$(field ".tool_input.command // empty | $strip_prog")"
case "$(field .hook_event_name):$(field .tool_name)" in
  UserPromptSubmit:)
    case "$(field .prompt)" in
      /simplify*) touch "$state/simplify" ;;
      /code-review*) touch "$state/code-review" ;;
    esac
    ;;
  PostToolUse:Skill)
    skill="$(field .tool_input.skill)"
    case "$skill" in
      simplify | code-review) touch "$state/$skill" ;;
    esac
    ;;
  PostToolUse:Bash)
    if is_commit "$cmd"; then touch "$state/commit"; fi
    ;;
  PreToolUse:Bash)
    if is_commit "$cmd" && ! ran_since simplify; then
      block "Blocked: invoke the simplify skill (Skill tool, skill: simplify) on these changes, then retry the commit."
    fi
    if is_pr_open "$cmd" && ! ran_since code-review; then
      block "Blocked: invoke the code-review skill (Skill tool, skill: code-review) on this branch, then retry."
    fi
    ;;
esac
