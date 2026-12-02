# Sourced, not run: the finish checks opencode-round and codex-round share, so the two channels
# cannot drift on what a verdict is, what a usage limit is, or what a failed out-file looks like.

# An error event matching this means the account is out of codex, not that the round failed.
usage_limit_re='429|usage limit|rate limit|quota'
is_usage_limit() { grep -qiE "$usage_limit_re" <<<"$1"; }

# The last non-blank line of <file>, stripped of markdown (`## Verdict: X`, `**X**`); REQUEST_CHANGES
# means CHANGES_REQUIRED.
final_verdict() {
  grep -v '^[[:space:]]*$' "$1" | tail -n 1 |
    sed -E 's/[#*`]//g; s/^[[:space:]]*(Verdict:)?[[:space:]]*//I; s/[[:space:]]*$//; s/^REQUEST_CHANGES$/CHANGES_REQUIRED/' |
    grep -xE 'APPROVE|CHANGES_REQUIRED'
}
# True when <file> ends in a verdict; a decorated one is appended bare as the new last line.
ends_in_verdict() {
  local v; v=$(final_verdict "$1") || return 1
  [ "$(grep -v '^[[:space:]]*$' "$1" | tail -n 1)" = "$v" ] || printf '\n%s\n' "$v" >> "$1"
}

# A POST to the server whose reply is `true`.
post_ok() {
  local reply
  reply="$(curl -sf -m 10 -X POST "$@" 2>/dev/null)" || return 1
  [ "$reply" = true ]
}
# abort_session <url> <session> <dir>... — /session/<id>/abort is scoped per directory, so each
# spelling of the round's directory is tried until one answers true.
abort_session() {
  local url=$1 sid=$2 d; shift 2
  for d in "$@"; do post_ok -G "${url}/session/${sid}/abort" --data-urlencode "directory=$d" && return 0; done
  return 1
}

# write_blocked <out-file> <Blocked: reason> [unit]... — the reason, the partial answer without BEES
# lines, and `BEES: results=<unit>:blocked:-` per unit, so a failed round never reads as done.
write_blocked() {
  local out=$1 reason=$2 results="" partial; shift 2
  [ $# = 0 ] || results="$(printf '%s:blocked:-;' "$@")"
  partial="$(grep -v '^BEES:' "$out" 2>/dev/null)"
  printf '%s\n\n%s%s\n' "$reason" "$partial" "${results:+${partial:+$'\n\n'}BEES: results=${results%;}}" > "$out"
}

# A round's process tree, ended deepest first and its root last (codex-round stop, a failed find).
descendants() { # descendants <pid>: every descendant process, deepest first
  ps -A -o pid= -o ppid= | awk -v root="$1" '
    { parent[NR] = $2; pid[NR] = $1 }
    END { n = 1; tree[1] = root
          for (i = 1; i <= n; i++) for (j = 1; j <= NR; j++) if (parent[j] == tree[i]) tree[++n] = pid[j]
          for (i = n; i > 1; i--) print tree[i] }'
}
alive() { local stat; stat="$(ps -o stat= -p "$1" 2>/dev/null)" && [[ $stat != Z* ]]; }
terminate() { # TERM, then KILL after 5 s
  kill -TERM "$1" 2>/dev/null
  for _ in $(seq 50); do alive "$1" || return 0; sleep 0.1; done
  kill -KILL "$1" 2>/dev/null; sleep 0.2
}
kill_tree() { local p kids; kids="$(descendants "$1")"; for p in "$1" $kids; do terminate "$p"; done; }
