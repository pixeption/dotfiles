# Sourced after TMP is set: a throwaway HOME, launcher cache and global git config, with the real
# bees-work launcher installed from a clone of BEES_WORK_REPO's main (default ~/code/bees-work) at
# $TMP/tool, so a test drives the real tool and nothing outside TMP changes.
SRC="${BEES_WORK_REPO:-$HOME/code/bees-work}"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" BEES_WORK_REPO="$TMP/tool" GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git clone -q --branch main "$SRC" "$BEES_WORK_REPO" || { echo "FAIL cannot clone $SRC"; exit 1; }
mkdir -p "$HOME"; "$BEES_WORK_REPO/tools/install.sh"
