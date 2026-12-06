# Sourced after TMP is set: a throwaway HOME, launcher cache and global git config, with the real
# bees-work launcher installed from a clone of TOOL_REPO's main (default ~/code/bees-work) at
# $TMP/tool, so a test drives the real tool and nothing outside TMP changes.
command -v go >/dev/null || { echo "FAIL missing dependency go; run: brew install go"; exit 1; }
SRC="${TOOL_REPO:-$HOME/code/bees-work}"
# Go's build cache stays the real one, since a cold cache under the throwaway HOME rebuilds the standard library each run.
export GOCACHE="$(go env GOCACHE)" GOMODCACHE="$(go env GOMODCACHE)"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" TOOL_REPO="$TMP/tool" GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git clone -q --branch main "$SRC" "$TOOL_REPO" || { echo "FAIL cannot clone $SRC"; exit 1; }
mkdir -p "$HOME"; "$TOOL_REPO/tools/install.sh"
