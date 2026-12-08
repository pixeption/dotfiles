# Sourced helper, not run: the work store of the project a checkout belongs to, and its plans.
#
#   bees_store <checkout>        the project's store folder
#   bees_plan <checkout> <stem>  the plan folder <store>/plans/<stem>: an owner-named plan, or a
#                                ticket's `Plan: <stem>` line
#   bees_plans <checkout>        the stem of each open plan, one per line
#
# The machine file is $BEES_WORK_MACHINE, else ~/.config/bees-work/board.json. A checkout belongs to
# the project whose `repo` has the same canonical Git common directory, so every linked worktree
# finds its project's store. The store is the project's `store`, else `store_root/<name>` (default
# root ~/.local/share/bees-work, the tool's own), `~/` expanded. An unregistered checkout or a
# missing store fails with one `bees-store:` line on stderr.
bees_store() {
  python3 -I - "$1" "${BEES_WORK_MACHINE:-$HOME/.config/bees-work/board.json}" <<'PY'
import json, os, subprocess, sys
checkout, machine = sys.argv[1:]
def fail(msg): sys.exit(f"bees-store: {msg}")
def common_dir(repo):
    run = subprocess.run(["git", "-C", repo, "rev-parse", "--path-format=absolute", "--git-common-dir"], capture_output=True, text=True)
    return os.path.realpath(run.stdout.strip()) if repo and run.returncode == 0 else None
try:
    m = json.load(open(machine))
except (OSError, ValueError) as e:
    fail(f"cannot read the machine file {machine}: {e}")
mine = common_dir(checkout) or fail(f"{checkout} is no Git checkout")
p = next((p for p in m.get("projects", []) if common_dir(os.path.expanduser(p.get("repo", ""))) == mine), None)
if not p:
    fail(f"{checkout} belongs to no project registered in {machine}")
store = os.path.expanduser(p.get("store") or os.path.join(m.get("store_root") or "~/.local/share/bees-work", p["name"]))
if not os.path.isdir(store):
    fail(f"project {p['name']}'s store {store} is unavailable")
print(store)
PY
}
bees_plan() {
  local store; store=$(bees_store "$1") || return
  [ -f "$store/plans/$2/plan.md" ] || { echo "bees-store: no plan $2 in $store/plans" >&2; return 1; }
  echo "$store/plans/$2"
}
bees_plans() {
  local store f; store=$(bees_store "$1") || return
  for f in "$store"/plans/*/plan.md; do
    [ -f "$f" ] || continue
    [ ! -f "${f%/*}/status.md" ] || ! grep -qx 'Stage: closed' "${f%/*}/status.md" || continue
    basename "$(dirname "$f")"
  done
}
