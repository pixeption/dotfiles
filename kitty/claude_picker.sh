#!/bin/bash
# Lists every kitty window running claude and focuses the one picked. Bound to cmd+k in kitty.conf.
set -euo pipefail
export PATH="/opt/homebrew/bin:$PATH"

rows="$(kitty @ ls | jq -r '
  def claude_procs: [.foreground_processes[] | select(.cmdline | join(" ") | test("(^|/)claude( |$)"))];
  .[].tabs[].windows[]
  | claude_procs as $p | select($p | length > 0)
  | "\(.id)\t\(.title)\t\($p[0].cwd | split("/") | last)"')"
[ -n "$rows" ] || { echo "no claude sessions"; sleep 1; exit 0; }

pick="$(column -t -s $'\t' <<<"$rows" | fzf --reverse --no-sort --with-nth=2.. --prompt='claude> ')" || exit 0
kitty @ focus-window --match "id:${pick%% *}"
