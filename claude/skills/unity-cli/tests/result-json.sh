#!/usr/bin/env bash
# Offline test for _common.sh's result_json: a command the editor lacks or a refused parameter ends
# the calling script loudly instead of reading as `unreachable`, which callers poll until their deadline.
set -uo pipefail
COMMON="$(cd "$(dirname "$0")/.." && pwd)/scripts/_common.sh"
NOT_FOUND='{"success":false,"errors":[{"code":"REMOTE_COMMAND_NOT_FOUND","message":"It was renamed: run '"'"'unity command editor status'"'"'"}]}'
probe() { # probe <stdout> <exit>: calls result_json inside a command substitution, as the helpers do
  OUT=$1 RC=$2 bash -c "source '$COMMON'; unity() { printf '%s' \"\$OUT\"; return \$RC; }
    out=\$(result_json /proj editor_status); echo \"after:\$out\"" 2>&1
}

fail=0
check() { # check <name> <want-substring> <got>
  if [[ "$3" == *"$2"* ]]; then echo "ok   $1"; else echo "FAIL $1: want [$2] in [$3]"; fail=1; fi
}

for rc in 13 2; do
  got=$(probe "$NOT_FOUND" $rc)
  check "exit $rc names the editor's message" "unity command editor_status: It was renamed" "$got"
  [[ "$got" != *after:* ]] && echo "ok   exit $rc ends the script" || { echo "FAIL exit $rc went on: [$got]"; fail=1; }
done
check "a result is printed"          'after:{"a": 1}' "$(probe '{"a":1}' 0)"
check "a busy editor is unreachable" "after:unreachable" "$(probe '{"success":false}' 17)"
check "null result is unreachable"   "after:unreachable" "$(probe 'null' 0)"
check "string result is decoded"     'after:{"b": 2}' "$(probe '"{\"b\":2}"' 0)"
exit $fail
