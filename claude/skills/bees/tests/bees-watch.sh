#!/usr/bin/env bash
# Offline test for bees-watch --dir history: a failed review round of an accepted unit stays flagged
# until the log has `[<unit>] review:`, since the review starts after accept. --url points at a
# closed port, so no server is read.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/bees-watch"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
. "$(dirname "$0")/fixtures/unmigrated-home.sh"
W="$TMP/p.work"; LOG="$TMP/p.log.md"; mkdir "$W"
fail=0

failed_round() { : > "$W/$1"; echo '{}' > "$W/$1.usage"; : > "$W/$1.log"; }
check() { # check <name> <want-exit> <must-grep> <log line>...
  local name=$1 want=$2 must=$3 out code; shift 3
  printf '%s\n' "$@" > "$LOG"
  out=$("$SCRIPT" --dir "$W" --url http://127.0.0.1:9 2>&1); code=$?
  if [[ $code == "$want" ]] && grep -qE -- "$must" <<<"$out"
  then echo "ok   $name"
  else echo "FAIL $name (exit $code, want $want; must /$must/):"; sed 's/^/     /' <<<"$out"; fail=1; fi
}

failed_round review-X-r1.txt
check review-flagged-after-accept 1 '^review-X-r1\.txt: failed' '- [X] accept: 3 green'
check review-hidden-after-review-line 0 'hidden' '- [X] accept: 3 green' '- [X] review: abc123 clean (review-X-r1.txt)'


# A wedged server accepts connections and never answers: the watch still prints the round and exits.
python3 -c 'import socket, sys, time; s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen()
print(s.getsockname()[1], flush=True); time.sleep(60)' > "$TMP/port" & hang=$!
for _ in $(seq 50); do [ -s "$TMP/port" ] && break; sleep 0.1; done
echo '{"sessionID": "ses_1"}' > "$TMP/run.txt.log"
out=$(BEES_WATCH_TIMEOUT=1 perl -e 'alarm 20; exec @ARGV' "$SCRIPT" "$TMP/run.txt" --url "http://127.0.0.1:$(cat "$TMP/port")" 2>&1); code=$?
kill $hang
if [[ $code == 0 ]] && grep -q '^run.txt: running .* idle' <<<"$out"; then echo "ok   wedged-server-bounded"
else echo "FAIL wedged-server-bounded (exit $code): $out"; fail=1; fi

# A DEAD round never touches the server: a stub curl on PATH records each call.
mkdir "$TMP/bin" "$TMP/q.work"; printf '#!/bin/sh\necho "$@" >> "%s/curl.calls"\nexit 7\n' "$TMP" > "$TMP/bin/curl"; chmod +x "$TMP/bin/curl"
d="$TMP/q.work/review-Y-r1.txt"; : > "$d"; echo '{"sessionID": "ses_2"}' > "$d.log"; echo 999999 > "$d.pid"
out=$(PATH="$TMP/bin:$PATH" "$SCRIPT" --dir "$TMP/q.work" 2>&1)
if [ ! -s "$TMP/curl.calls" ] && grep -q '^review-Y-r1.txt: DEAD' <<<"$out"; then echo "ok   dead-round-no-server-call"
else echo "FAIL dead-round-no-server-call: $(wc -l < "$TMP/curl.calls" 2>/dev/null) curl call(s): $out"; fail=1; fi

exit $fail
