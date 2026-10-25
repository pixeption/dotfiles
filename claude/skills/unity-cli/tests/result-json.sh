#!/usr/bin/env bash
# Offline test for _common.sh's result_json: a command the editor lacks ends the calling script loudly
# instead of reading as `unreachable`, which callers poll until their deadline.
set -uo pipefail
COMMON="$(cd "$(dirname "$0")/.." && pwd)/scripts/_common.sh"
NOT_FOUND='{"success":false,"errors":[{"code":"REMOTE_COMMAND_NOT_FOUND","message":"It was renamed: run '"'"'unity command editor status'"'"'"}]}'
probe() { # probe <envelope>: calls result_json inside a command substitution, as the helpers do
  ENVELOPE=$1 bash -c "source '$COMMON'; unity() { printf '%s' \"\$ENVELOPE\"; }
    out=\$(result_json /proj editor_status); echo \"after:\$out\"" 2>&1
}

fail=0
check() { # check <name> <want-substring> <got>
  if [[ "$3" == *"$2"* ]]; then echo "ok   $1"; else echo "FAIL $1: want [$2] in [$3]"; fail=1; fi
}

got=$(probe "$NOT_FOUND")
check "unknown command names the replacement" "unity command editor_status: It was renamed" "$got"
[[ "$got" != *after:* ]] && echo "ok   unknown command ends the script" || { echo "FAIL script went on: [$got]"; fail=1; }
check "a result is printed"          'after:{"a": 1}' "$(probe '{"data":{"result":{"a":1}}}')"
check "no result reads unreachable"  "after:unreachable" "$(probe '{"data":{}}')"
check "string result is decoded"     'after:{"b": 2}' "$(probe '{"data":{"result":"{\"b\":2}"}}')"
exit $fail
