#!/usr/bin/env bash
# Offline test for spawn-handoff.sh's tab names under each terminal: a fake kitty or rex reports the
# live handoff names and --dry-run prints the name the script would launch.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/spawn-handoff.sh"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/bin"
printf '#!/bin/sh\ncat "%s/kitty.json"\n' "$TMP" > "$TMP/bin/kitty"
cat > "$TMP/bin/rex" <<EOF
#!/bin/sh
case "\$1 \$2" in
  "window ls") cat "$TMP/rex.json" ;;
  "block inspect") printf '{"block":{"window_id":"w%s"}}' "\${OWN_ID:-0}" ;;
esac
EOF
printf '#!/bin/sh\n' > "$TMP/bin/claude"
chmod +x "$TMP/bin/kitty" "$TMP/bin/rex" "$TMP/bin/claude"
fail=0

expect() { # expect <task> <want> [live names...]; the window with id $OWN_ID (default none) is the caller
  local task="$1" want="$2" got; shift 2
  printf '%s\n' "$@" | jq -R 'select(. != "") | {user_vars: {handoff_name: .}}' | jq -s 'to_entries | map(.value + {id: (.key + 1)}) | [{tabs: [{windows: .}]}]' > "$TMP/kitty.json"
  printf '%s\n' "Window 1a2b3c4d" "$@" | jq -R 'select(. != "") | {label: .}' | jq -s '{windows: to_entries | map(.value + {window_id: "w\(.key)"})}' > "$TMP/rex.json"
  check kitty "$task" "$want" "$*" env -u REX_BLOCK KITTY_WINDOW_ID="${OWN_ID:-}"
  check rex "$task" "$want" "$*" env REX_BLOCK=b OWN_ID="${OWN_ID:-0}"
}

check() { # check <term> <task> <want> <live> <env command prefix...>
  local term="$1" task="$2" want="$3" live="$4" got; shift 4
  got=$(echo msg | "$@" PATH="$TMP/bin:$PATH" "$SCRIPT" --model m --task "$task" --dry-run | sed -n 's/^name: *//p')
  if [[ $got == "$want" ]]; then echo "ok   $term $task [$live] -> $want"
  else echo "FAIL $term $task [$live]: got '$got' want '$want'"; fail=1; fi
}

expect "fix ui" fix-ui
expect "fix ui" "fix-ui (2)" fix-ui
expect "fix ui" "fix-ui (3)" fix-ui "fix-ui (2)"
expect bug-123 bug-123 bug-122
expect bug-123 "bug-123 (2)" bug-123 bug-124
OWN_ID=2 expect x "bug-123 (4)" bug-123 "bug-123 (3)"
expect 11-5-round-batch-2 round-batch-2
expect 11-15-round-batch-2 "round-batch-2 (2)" round-batch-2
expect 2026-11-05-lane-disk lane-disk
expect "fix ui continued" "fix-ui (2)" fix-ui
expect fix-ui-continued-2 "fix-ui (3)" fix-ui "fix-ui (2)"
OWN_ID=2 expect "fix ui continued" "fix-ui (3)" fix-ui "fix-ui (2)"
OWN_ID=1 expect "something else" "round-batch-2 (2)" round-batch-2
OWN_ID=1 expect "something else" "bug-123 (2)" bug-123

exit $fail
