#!/usr/bin/env bash
# Offline test for bees-watch --dir history: a failed round of an accepted unit is flagged or hidden
# by its role — an impl round once the log has `[<unit>] accept:`, a review round only once it has
# `[<unit>] review:`, since the review starts after accept. --url points at a closed port, so no
# server is read.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/bees-watch"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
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

rm "$W"/review-X-r1.txt*; failed_round impl-X-r1.txt
check impl-hidden-after-accept 0 'hidden' '- 2026-10-31 10:00 [X] accept: hint numbers ship — 3 green, landed abc1234, rules DEMO-01'
check impl-flagged-without-accept 1 '^impl-X-r1\.txt: failed' '- [X] decision: none'

# A wedged server accepts connections and never answers: the watch still prints the round and exits.
python3 -c 'import socket, sys, time; s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen()
print(s.getsockname()[1], flush=True); time.sleep(60)' > "$TMP/port" & hang=$!
for _ in $(seq 50); do [ -s "$TMP/port" ] && break; sleep 0.1; done
echo '{"sessionID": "ses_1"}' > "$TMP/run.txt.log"
out=$(BEES_WATCH_TIMEOUT=1 perl -e 'alarm 20; exec @ARGV' "$SCRIPT" "$TMP/run.txt" --url "http://127.0.0.1:$(cat "$TMP/port")" 2>&1); code=$?
kill $hang
if [[ $code == 0 ]] && grep -q '^run.txt: running .* idle' <<<"$out"; then echo "ok   wedged-server-bounded"
else echo "FAIL wedged-server-bounded (exit $code): $out"; fail=1; fi

# Finished and superseded rounds never touch the server: a stub curl on PATH records each call.
mkdir "$TMP/bin" "$TMP/q.work"; printf '#!/bin/sh\necho "$@" >> "%s/curl.calls"\nexit 7\n' "$TMP" > "$TMP/bin/curl"; chmod +x "$TMP/bin/curl"
for r in impl-Y-r1.txt impl-Y-r2.txt; do echo done > "$TMP/q.work/$r"; echo '{}' > "$TMP/q.work/$r.usage"; echo '{"sessionID": "ses_2"}' > "$TMP/q.work/$r.log"; done
: > "$TMP/q.work/impl-Y-r1.txt"
PATH="$TMP/bin:$PATH" "$SCRIPT" --dir "$TMP/q.work" --all >/dev/null 2>&1
if [ ! -s "$TMP/curl.calls" ]; then echo "ok   finished-rounds-no-server-call"
else echo "FAIL finished-rounds-no-server-call: $(wc -l < "$TMP/curl.calls") curl call(s)"; fail=1; fi

exit $fail
