#!/usr/bin/env bash
# Offline test for spawn-handoff.sh's tab names: a fake kitty reports the live handoff names and
# --dry-run prints the name the script would launch.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/spawn-handoff.sh"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/bin"
printf '#!/bin/sh\ncat "%s/live.json"\n' "$TMP" > "$TMP/bin/kitty"
printf '#!/bin/sh\n' > "$TMP/bin/claude"
chmod +x "$TMP/bin/kitty" "$TMP/bin/claude"
fail=0

expect() { # expect <task> <want> [live names...]; the window with id $OWN_ID (default none) is the caller
  local task="$1" want="$2" got; shift 2
  printf '%s\n' "$@" | jq -R 'select(. != "") | {user_vars: {handoff_name: .}}' | jq -s 'to_entries | map(.value + {id: (.key + 1)}) | [{tabs: [{windows: .}]}]' > "$TMP/live.json"
  got=$(echo msg | KITTY_WINDOW_ID="${OWN_ID:-}" PATH="$TMP/bin:$PATH" "$SCRIPT" --model m --task "$task" --dry-run | sed -n 's/^name: *//p')
  if [[ $got == "$want" ]]; then echo "ok   $task [$*] -> $want"
  else echo "FAIL $task [$*]: got '$got' want '$want'"; fail=1; fi
}

expect "fix ui" fix-ui
expect "fix ui" fix-ui-2 fix-ui
expect "fix ui" fix-ui-3 fix-ui fix-ui-2
expect continued-3 continued-4 continued continued-2 continued-3
expect continued-3 continued-4 continued
expect 11-5-round-batch-2 round-batch-2
expect 11-15-round-batch-2 round-batch-3 round-batch-2
expect 2026-11-05-lane-disk lane-disk
expect "fix ui continued" fix-ui-2 fix-ui
expect fix-ui-continued-2 fix-ui-3 fix-ui fix-ui-2
OWN_ID=2 expect "fix ui continued" fix-ui-3 fix-ui fix-ui-2
OWN_ID=1 expect "something else" round-batch-3 round-batch-2

exit $fail
