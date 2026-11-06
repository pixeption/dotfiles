#!/usr/bin/env bash
# spawn-handoff.sh — one-shot handoff to a fresh Claude session.
#
# Spawns a new interactive Claude session in a kitty tab and delivers the handoff
# in a SINGLE step: the handoff text becomes the new session's first prompt, so it
# starts working immediately. No process-wait, no ListAgents, no SendMessage round
# trip. Only the message text crosses — this is not context/file transfer.
#
# Usage:
#   spawn-handoff.sh --model ID [--effort E] [--task PHRASE|--name NAME] [--cwd DIR] [--os-window] [--dry-run] [MSG_FILE]
#     MSG_FILE   handoff text; omit to read it from stdin
#     --task     short phrase describing the work; slugified into a mentionable name, numbered past
#                live sessions using it, e.g. --task "fix ui" -> fix-ui, then fix-ui-2, fix-ui-3
#     --name     exact session name to use verbatim (still sanitized to letters/digits/hyphens);
#                overrides --task and adds no suffix
#     --cwd      working dir for the new session (default: $PWD)
#     --model    required: the spawning session's exact model id. The model is not in the
#                environment, and the CLI default would silently land the handoff on another model
#     --effort   reasoning effort: low|medium|high|xhigh|max; defaults to $CLAUDE_EFFORT, the
#                spawning session's own effort
#     --os-window  open a separate OS window instead of a tab
#     --dry-run  print what would run, spawn nothing (still needs kitty, to pick the name)
#   Name precedence: --name (verbatim) > --task (slug, numbered) > handoff (numbered).
#
# Prints NAME=<name> and WINDOW=<id> on success so the caller can address the tab.
set -euo pipefail

# Lowercase, collapse every run of non-[a-z0-9] to a single hyphen, trim, cap length -
# the mentionable, quote-free form a session name must take.
slugify() {
  printf '%s' "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' \
    | cut -c1-40 | sed -E 's/-+$//'
}

# Names of the live handoff sessions, read from the kitty user var each launch sets (claude rewrites
# its own argv, so --name cannot be read back from the process).
live_session_names() {
  kitty @ ls | jq -r '.[].tabs[].windows[].user_vars.handoff_name // empty'
}

# BASE if no live session uses it, else BASE-N with N one past the highest live BASE or BASE-<n>.
next_free_name() {
  local top
  top="$(live_session_names | awk -v b="$1" '
    $0 == b { m = m < 1 ? 1 : m }
    index($0, b "-") == 1 && substr($0, length(b) + 2) ~ /^[0-9]+$/ { n = substr($0, length(b) + 2) + 0; if (n > m) m = n }
    END { print m + 0 }')"
  if [ "$top" -eq 0 ]; then echo "$1"; else echo "$1-$((top + 1))"; fi
}

cwd="$PWD"; name=""; task=""; wtype="tab"; dry=0
# CLAUDE_EFFORT is exported by Claude Code itself, so effort is inherited; medium is the CLI's own
# default when it is absent.
model=""; effort="${CLAUDE_EFFORT:-medium}"
while [ $# -gt 0 ]; do
  case "$1" in
    --cwd)       cwd="$2"; shift 2;;
    --name)      name="$2"; shift 2;;
    --task)      task="$2"; shift 2;;
    --model)     model="$2"; shift 2;;
    --effort)    effort="$2"; shift 2;;
    --os-window) wtype="os-window"; shift;;
    --dry-run)   dry=1; shift;;
    --)          shift; break;;
    -*)          echo "unknown option: $1" >&2; exit 2;;
    *)           break;;
  esac
done

[ -n "$model" ] || { echo "--model is required: pass the spawning session's exact model id" >&2; exit 2; }

# kitty launches the child with kitty's own environment, not ours, so a non-default config dir
# (e.g. CLAUDE_CONFIG_DIR=~/.claude_work) would silently revert to ~/.claude. Forward it.
env_args=()
[ -n "${CLAUDE_CONFIG_DIR:-}" ] && env_args=(--env "CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR")

case "$effort" in
  low|medium|high|xhigh|max) ;;
  *) echo "invalid --effort '$effort' (want low|medium|high|xhigh|max)" >&2; exit 2;;
esac

# Handoff text: from the file arg, else stdin.
msgfile="$(mktemp -t handoff-msg.XXXXXX)"; errfile="$(mktemp -t handoff-err.XXXXXX)"
trap 'rm -f "$msgfile" "$errfile"' EXIT
if [ "$#" -ge 1 ] && [ -n "${1:-}" ]; then cat -- "$1" > "$msgfile"; else cat > "$msgfile"; fi
[ -s "$msgfile" ] || { echo "handoff message is empty" >&2; exit 2; }


# claude is often not on a non-login PATH; fall back to a login shell's resolution.
claude_bin="$(command -v claude 2>/dev/null || zsh -lic 'command -v claude' 2>/dev/null || true)"
[ -n "$claude_bin" ] || { echo "claude binary not found on PATH or in a login shell" >&2; exit 3; }
command -v jq >/dev/null || { echo "jq not found; it reads live session names from kitty: brew install jq" >&2; exit 3; }

# kitty remote control must answer. A failed probe is often transient (a slow reply), so retry it with
# backoff and report kitty's own error. Only the idempotent probe retries: a launch whose reply is lost
# may still have opened the tab, and a retry would spawn a second session.
tries=0
until kitty @ ls >/dev/null 2>"$errfile"; do
  tries=$((tries + 1))
  [ "$tries" -lt 4 ] || { echo "kitty @ ls failed $tries times: $(cat "$errfile")" >&2
    echo "if this persists, check allow_remote_control + listen_on in kitty.conf" >&2; exit 3; }
  sleep $((2 ** tries))
done

# Name: an explicit --name wins verbatim (sanitized); else the --task slug, else "handoff", numbered
# past the live sessions already using it (fix-ui, fix-ui-2, fix-ui-3, ...) so each stays mentionable.
if [ -n "$name" ]; then
  name="$(slugify "$name")"; [ -n "$name" ] || name="handoff"
else
  base="$(slugify "$task")"; name="$(next_free_name "${base:-handoff}")"
fi

if [ "$dry" -eq 1 ]; then
  echo "claude:  $claude_bin"
  echo "name:    $name"
  echo "model:   $model"
  echo "effort:  $effort"
  echo "config:  ${CLAUDE_CONFIG_DIR:-<default ~/.claude>}"
  echo "cwd:     $cwd"
  echo "wtype:   $wtype"
  echo "message: $(wc -c < "$msgfile") bytes, $(wc -l < "$msgfile") lines"
  echo "would run: kitty @ launch --type=$wtype ${CLAUDE_CONFIG_DIR:+--env CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR} --cwd=$cwd --title=$name --var handoff_name=$name -- $claude_bin --name $name --model $model --effort $effort --settings {\"crossSessionInbound\":\"accept\"} <message>"
  exit 0
fi

# The message is expanded here by THIS shell into a single argv element, so kitty
# never tokenizes it — newlines/quotes/$/backticks in the handoff are all safe. The
# new session accepts inbound messages unattended so a follow-up needs no approval.
wid="$(kitty @ launch --type="$wtype" ${env_args[@]+"${env_args[@]}"} --cwd="$cwd" --title="$name" \
  --var "handoff_name=$name" -- \
  "$claude_bin" --name "$name" --model "$model" --effort "$effort" \
  --settings '{"crossSessionInbound":"accept"}' "$(cat "$msgfile")")"

echo "NAME=$name"
echo "WINDOW=$wid"
