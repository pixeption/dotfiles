#!/usr/bin/env bash
# spawn-handoff.sh — one-shot handoff to a fresh Claude session.
#
# Spawns a new interactive Claude session in a terminal tab (rex inside Rex, else kitty) and delivers the handoff
# in a SINGLE step: the handoff text becomes the new session's first prompt, so it
# starts working immediately. No process-wait, no ListAgents, no SendMessage round
# trip. Only the message text crosses — this is not context/file transfer.
#
# Usage:
#   spawn-handoff.sh --model ID [--effort E] [--task PHRASE|--name NAME] [--cwd DIR] [--os-window] [--dry-run] [MSG_FILE]
#     MSG_FILE   handoff text; omit to read it from stdin
#     --task     short phrase describing the work; a leading date (11-5-) is dropped and the rest
#                slugified, then its trailing number bumped past live sessions sharing its stem:
#                fix-ui, fix-ui-2, fix-ui-3; continued-3 -> continued-4
#     --name     exact session name to use verbatim (still sanitized to letters/digits/hyphens);
#                overrides --task and adds no suffix
#     --cwd      working dir for the new session (default: $PWD)
#     --model    required: the spawning session's exact model id. The model is not in the
#                environment, and the CLI default would silently land the handoff on another model
#     --effort   reasoning effort: low|medium|high|xhigh|max; defaults to $CLAUDE_EFFORT, the
#                spawning session's own effort
#     --os-window  open a separate OS window instead of a tab (kitty only)
#     --dry-run  print what would run, spawn nothing (still needs the terminal, to pick the name)
#   Name precedence: --name (verbatim) > the calling tab's own handoff name (numbered) > --task
#   (slug, a trailing "continued" dropped, numbered) > handoff (numbered).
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

# Inside Rex, $REX_BLOCK names the calling pane; anywhere else the tab opens in kitty.
if [ -n "${REX_BLOCK:-}" ] && command -v rex >/dev/null; then term=rex; else term=kitty; fi

# Rex tabs carry no user vars, so a handoff tab is known by its slug label; Rex's own default
# labels ("Window 1a2b3c4d") never match.
slug_labels() { grep -E '^[a-z0-9]+(-[a-z0-9]+)*( \([0-9]+\))?$' || true; }

# Names of the live handoff sessions: kitty's handoff_name user var each launch sets, or Rex's tab
# labels (claude rewrites its own argv, so --name cannot be read back from the process).
live_session_names() {
  case $term in
    rex)   rex window ls --json | jq -r '.windows[].label' | slug_labels ;;
    kitty) kitty @ ls | jq -r '.[].tabs[].windows[].user_vars.handoff_name // empty' ;;
  esac
}

# The calling window's own handoff name, so a handoff of a handoff continues its numbering.
own_session_name() {
  case $term in
    rex)
      local wid; wid="$(rex block inspect "$REX_BLOCK" --json | jq -r '.block.window_id')"
      rex window ls --json | jq -r --arg id "$wid" '.windows[] | select(.window_id == $id) | .label' | slug_labels ;;
    kitty)
      kitty @ ls | jq -r --arg id "${KITTY_WINDOW_ID:-}" '.[].tabs[].windows[] | select((.id | tostring) == $id) | .user_vars.handoff_name // empty' ;;
  esac
}

# A "continued" suffix only restates that this is a handoff; the number already says it.
strip_continued() { sed -E 's/(.)-(continued|continuation|cont)(-[0-9]+)?$/\1/' <<<"$1"; }

# A plan-style date prefix (11-5-, 2026-11-05-) says nothing about the work, so a tab name drops it.
strip_date() { sed -E 's/^([0-9]{4}-)?[0-9]{1,2}-[0-9]{1,2}-//' <<<"$1"; }

# BASE when no live session shares its stem (BASE without a trailing " (N)"), else "stem (N)" with N
# one past the highest copy in use, BASE's own included: bug-123 -> bug-123 (2), fix-ui (3) -> fix-ui (4).
# A trailing -N stays in the stem, since it is often an id (bug-123), not a count.
next_free_name() {
  local base="$1" stem="$1" own=1 top re='^(.+) \(([0-9]+)\)$'
  [[ $base =~ $re ]] && { stem="${BASH_REMATCH[1]}"; own="${BASH_REMATCH[2]}"; }
  top="$(live_session_names | awk -v s="$stem" '
    $0 == s { if (m < 1) m = 1 }
    index($0, s " (") == 1 && substr($0, length(s) + 3) ~ /^[0-9]+\)$/ { n = substr($0, length(s) + 3) + 0; if (n > m) m = n }
    END { print m + 0 }')"
  if [ "$top" -eq 0 ]; then echo "$base"; else echo "$stem ($(( (top > own ? top : own) + 1 )))"; fi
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
[ "$term" = kitty ] || [ "$wtype" = tab ] || { echo "--os-window needs kitty; Rex opens tabs only" >&2; exit 2; }

# The terminal launches the child with its own environment, not ours, so a non-default config dir
# (e.g. CLAUDE_CONFIG_DIR=~/.claude_work) would silently revert to ~/.claude. Forward it.
config_env=()
[ -n "${CLAUDE_CONFIG_DIR:-}" ] && config_env=("CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR")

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
command -v jq >/dev/null || { echo "jq not found; it reads live session names from $term: brew install jq" >&2; exit 3; }

# kitty answers remote control from a main loop paced by the display. An unattended Mac idles into
# DarkWake (Claude's caffeinate -i keeps processes running, not the display), kitty's display link
# stalls and every `kitty @` call times out. Declaring user activity brings it back to full wake for
# the spawn. The probe still retries with backoff while the display comes up; only the idempotent
# probe retries: a launch whose reply is lost may still have opened the tab.
if [ "$term" = rex ]; then
  rex whoami >/dev/null 2>"$errfile" || { echo "rex whoami failed: $(cat "$errfile")" >&2; exit 3; }
else
  caffeinate -u -t 60 </dev/null >/dev/null 2>&1 &
  tries=0
  until kitty @ ls >/dev/null 2>"$errfile"; do
    tries=$((tries + 1))
    [ "$tries" -lt 4 ] || { echo "kitty @ ls failed $tries times: $(cat "$errfile")" >&2
      echo "if this persists, check allow_remote_control + listen_on in kitty.conf" >&2; exit 3; }
    sleep $((2 ** tries))
  done
fi

# Name: an explicit --name wins verbatim (sanitized); else the --task slug, else "handoff", numbered
# past the live sessions sharing its stem (fix-ui, fix-ui (2), fix-ui (3), ...) so each stays distinct.
if [ -n "$name" ]; then
  name="$(slugify "$name")"; [ -n "$name" ] || name="handoff"
else
  base="$(own_session_name)"
  [ -n "$base" ] || base="$(strip_continued "$(strip_date "$(slugify "$task")")")"
  name="$(next_free_name "${base:-handoff}")"
fi

# The message is expanded here by THIS shell into a single argv element, so the terminal never
# tokenizes it — newlines/quotes/$/backticks in the handoff are all safe. The new session accepts
# inbound messages unattended so a follow-up needs no approval.
claude_cmd=("$claude_bin" --name "$name" --model "$model" --effort "$effort"
  --settings '{"crossSessionInbound":"accept"}' "$(cat "$msgfile")")

launch() {
  case $term in
    rex)
      rex window new "$name" -c "$cwd" --json -- env ${config_env[@]+"${config_env[@]}"} "${claude_cmd[@]}" \
        | jq -r '.window_id' ;;
    kitty)
      kitty @ launch --type="$wtype" ${config_env[@]+--env "${config_env[@]}"} --cwd="$cwd" --title="$name" \
        --var "handoff_name=$name" -- "${claude_cmd[@]}" ;;
  esac
}

if [ "$dry" -eq 1 ]; then
  echo "term:    $term"
  echo "claude:  $claude_bin"
  echo "name:    $name"
  echo "model:   $model"
  echo "effort:  $effort"
  echo "config:  ${CLAUDE_CONFIG_DIR:-<default ~/.claude>}"
  echo "cwd:     $cwd"
  echo "wtype:   $wtype"
  echo "message: $(wc -c < "$msgfile") bytes, $(wc -l < "$msgfile") lines"
  exit 0
fi

wid="$(launch)"

echo "NAME=$name"
echo "WINDOW=$wid"
