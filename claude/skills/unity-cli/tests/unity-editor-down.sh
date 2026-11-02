#!/usr/bin/env bash
# Offline test for unity-editor down; a stub stands in for `unity`, and a sleeping bash named
# "Unity -projectpath <proj>" stands in for the editor process.
#   closed  - the editor exits 2s after close, inside the last sleep of a 3s deadline: down still reports closed <pid>, exit 0.
#   none    - a second down never calls `unity close` and reports no editor running, exit 0.
#   survive - the editor outlives close: down reports <pid> still running, exit 1.
set -uo pipefail
TMP=$(mktemp -d)
trap 'pkill -f "Unity -projectpath $TMP/" 2>/dev/null; rm -rf "$TMP"' EXIT
cp -R "$(cd "$(dirname "$0")/.." && pwd)/scripts" "$TMP/scripts"
PROJ="$TMP/my proj"; mkdir -p "$PROJ/ProjectSettings" "$TMP/home/.unity/bin"
touch "$PROJ/ProjectSettings/ProjectVersion.txt"
PROJ=$(cd "$PROJ" && pwd)

cat >"$TMP/home/.unity/bin/unity" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$TMP/calls"
[[ "\$1" == close && \$STUB == closed ]] && (sleep 2; pkill -f "Unity -projectpath $PROJ ") >/dev/null 2>&1 &
echo "closed false · method none"
EOF
chmod +x "$TMP/home/.unity/bin/unity"

spawn_editor() { nohup bash -c 'sleep 60; :' "Unity -projectpath $PROJ -batchmode" >/dev/null 2>&1 & echo $!; }

fail=0
check() { # check <stub> <want-exit> <want-output> <want-close-calls> [deadline]
  local out code calls
  : >"$TMP/calls"
  out=$(STUB=$1 HOME="$TMP/home" "$TMP/scripts/unity-editor" down "$PROJ" --deadline "${5:-6}" 2>&1); code=$?
  calls=$(grep -c '^close' "$TMP/calls")
  if [[ $code == "$2" && "$out" == "$3" && $calls == "$4" ]]; then echo "ok   $1"
  else echo "FAIL $1 (exit $code, close calls $calls): $out"; fail=1; fi
}
PID=$(spawn_editor); sleep 0.2
check closed  0 "down: closed $PID" 1 3
check none    0 "down: no editor running for $PROJ" 0
PID=$(spawn_editor); sleep 0.2
check survive 1 "down: $PID still running" 1
exit $fail
