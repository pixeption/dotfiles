# Sourced after TMP is set: a throwaway HOME whose bees-work launcher answers `not on the tool`, so
# a test drives the legacy route whether or not this machine has the launcher installed.
export HOME="$TMP/home"
mkdir -p "$HOME/.local/bin"
printf '#!/bin/sh\necho "work: not on the tool" >&2\nexit 3\n' > "$HOME/.local/bin/bees-work"
chmod +x "$HOME/.local/bin/bees-work"
