# Sourced by the unity-* helpers beside it. Needs: bash, python3, unity on PATH.
export PATH="$HOME/.unity/bin:$PATH"
source "$(dirname "${BASH_SOURCE[0]}")/launch-lock.sh"

die() { echo "$*" >&2; exit "${DIE_CODE:-1}"; }

# Walk up for ProjectSettings/ProjectVersion.txt: run from any subdirectory, never trust the cwd.
resolve_project() {
  local dir
  dir=$(cd "${1:-.}" 2>/dev/null && pwd) || die "no such directory: ${1:-.}"
  while [[ "$dir" != "/" ]]; do
    [[ -f "$dir/ProjectSettings/ProjectVersion.txt" ]] && { printf '%s' "$dir"; return 0; }
    dir=$(dirname "$dir")
  done
  die "not inside a Unity project: ${1:-.} (no ProjectSettings/ProjectVersion.txt at or above it)"
}

# 0 when `unity status` lists a live editor for the project.
editor_open() {
  unity status --format json 2>/dev/null | python3 -c '
import sys, json
try: d = json.load(sys.stdin)
except Exception: sys.exit(1)
sys.exit(0 if any(i.get("project") == sys.argv[1] for i in (d.get("data") or {}).get("instances") or []) else 1)
' "$1"
}

# The project's editor command line. Anchored at a word end: a bare prefix match takes a running
# .../GameCore for a gone .../Game. Case-blind: `unity open` spells it -projectpath, a direct launch
# often -projectPath.
editor_process() { pgrep -ilf "Unity -projectpath ${PROJECT:?}( |$)"; }
not_running() { ! editor_process >/dev/null; }
editor_windowed() { editor_process | grep -qv -- " -batchmode"; }

# Unity rotates Editor.log on every launch; the header names its project on a line of its own,
# which is how we know it is ours. Unity 6.6 writes that header to the global log, then moves the
# rest of the session to <project>/Logs/Editor.log. The global log wins only while it is newer and
# ours (a launch before the move), so a stale project log from a previous session is never read.
GLOBAL_EDITOR_LOG="${UNITY_EDITOR_LOG:-$HOME/Library/Logs/Unity/Editor.log}"
names_project() { grep -qxF "${PROJECT:?}" "$1" 2>/dev/null; }
editor_log() {
  local p="${PROJECT:?}/Logs/Editor.log"
  if [[ -f "$p" ]] && ! { [[ "$GLOBAL_EDITOR_LOG" -nt "$p" ]] && names_project "$GLOBAL_EDITOR_LOG"; }
  then echo "$p"; else echo "$GLOBAL_EDITOR_LOG"; fi
}
# LAUNCH_MARKER (set by unity-editor before `unity open`) is a file touched at launch: until the new
# editor writes its first line, editor_log still names the previous session's log, which is ours too.
log_is_fresh() { [[ -z "${LAUNCH_MARKER:-}" || "$(editor_log)" -nt "$LAUNCH_MARKER" ]]; }
log_is_ours() { names_project "$(editor_log)" && log_is_fresh; }

# Prints the distinct `error CS...` lines of the project's current Editor.log (nothing if none).
compile_errors() { log_is_ours && grep -E "error CS[0-9]+" "$(editor_log)" | grep -v "^##utp" | sort -u | head -20; }

# 0 when the project's windowed editor opened into Safe Mode - a compile error at launch. Such an
# editor never starts the pipeline server, writes no descriptor, and answers nothing, forever. A
# headless editor has no Safe Mode: it exits 1 on the same errors.
in_safe_mode() { log_is_ours && grep -q "^Safe Mode: Only loading a subset of assemblies" "$(editor_log)"; }

# Prints the line when the project's editor could not bind its Pipeline server's port: another
# editor holds a pinned port, or won the probe-then-bind race for an auto-assigned one. That editor
# runs on with no server, so `unity status` omits it and nothing ever answers.
server_failed() { log_is_ours && grep -m1 "^Failed to start Pipeline Server" "$(editor_log)"; }

# Prints a tool's decoded data.result as one JSON line, or the single token `unreachable` — which is
# what a mid-domain-reload or Play-mode editor looks like, and is "still working", not an error.
# data.result is sometimes a JSON-encoded string rather than an object; this decodes both.
# A command the editor does not have is a bug in the caller, not a busy editor: it ends the whole
# script (the call runs in a $(...) subshell, where exit would only end the subshell).
result_json() {                      # result_json <project> <tool> [args...]
  local project=$1; shift
  local out
  out=$(unity command "$1" --project-path "$project" --format json "${@:2}" 2>/dev/null | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
    missing = [e for e in d.get("errors") or [] if e.get("code") == "REMOTE_COMMAND_NOT_FOUND"]
    if missing: print("no_such_command:" + missing[0].get("message", "")); sys.exit()
    r = (d.get("data") or {}).get("result")
    if isinstance(r, str): r = json.loads(r)
    print("unreachable" if r is None else json.dumps(r))
except Exception:
    print("unreachable")
' 2>/dev/null)
  case $out in no_such_command:*) echo "unity command $1: ${out#no_such_command:}" >&2; kill -TERM $$;; esac
  printf '%s' "${out:-unreachable}"
}

field() { python3 -c 'import sys,json;print(json.loads(sys.stdin.read()).get(sys.argv[1],""))' "$1" 2>/dev/null; }

wait_for() {                         # wait_for <deadline_seconds> <fn-returning-0-when-done>
  local deadline=$1 check=$2 start=$SECONDS
  while (( SECONDS - start < deadline )); do
    "$check" && return 0
    sleep 3
  done
  echo "timed out after ${deadline}s" >&2
  return 2
}
