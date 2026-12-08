# Sourced helper: the machine-wide Unity launch lock. A launcher holds it from its launch decision
# (a host-budget check included) until its editors run, so two launchers cannot both pass the
# host cap (16 editors in nono4u). It is flock'd fd 8, inherited by child launchers: their take is a no-op on the
# held lock, and their release frees it for every holder once their editors run. Needs python3.
UNITY_LAUNCH_LOCK=${UNITY_LAUNCH_LOCK:-$HOME/.unity/launch.lock}

# Times out after 10 min by default: a holder keeps it only through a launch.
_launch_flock() {
  python3 -c 'import fcntl, signal, sys; signal.signal(signal.SIGALRM, signal.SIG_DFL); signal.alarm(int(sys.argv[2])); fcntl.flock(8, getattr(fcntl, sys.argv[1]))' \
    "$1" "${UNITY_LAUNCH_LOCK_WAIT:-600}" 2>/dev/null
}

launch_lock_take() {
  if [[ -z "${UNITY_LAUNCH_LOCK_FD:-}" ]]; then
    mkdir -p "$(dirname "$UNITY_LAUNCH_LOCK")" && exec 8>>"$UNITY_LAUNCH_LOCK" || return 1
    export UNITY_LAUNCH_LOCK_FD=8
  fi
  _launch_flock LOCK_EX || { echo "unity launch lock $UNITY_LAUNCH_LOCK still held after ${UNITY_LAUNCH_LOCK_WAIT:-600} s" >&2; return 1; }
}

launch_lock_release() { [[ -z "${UNITY_LAUNCH_LOCK_FD:-}" ]] || _launch_flock LOCK_UN; }

# Starts a non-launcher child (a log tailer, a build) in the background without the lock fd, so it
# cannot keep the lock past its launcher; $! is its pid. Backgrounding a call in a subshell instead
# would leave the subshell holding fd 8.
launch_lock_detached() { env -u UNITY_LAUNCH_LOCK_FD "$@" 8>&- & }
