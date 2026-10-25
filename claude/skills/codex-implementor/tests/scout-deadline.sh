#!/usr/bin/env bash
# Offline test for ~/.config/opencode/plugin/scout-deadline.js, the OpenCode scout's time limit: each case loads
# the plugin with its own deadline and asserts whether a tool call is allowed. A deadline of 0 stands in for an
# expired clock, so no case sleeps.
set -uo pipefail
PLUGIN="$HOME/.config/opencode/plugin/scout-deadline.js"
fail=0

expect() { # expect <label> <deadline> <agent> allow|deny
  local got
  got=$(OPENCODE_SCOUT_DEADLINE=$2 node --no-warnings --input-type=module -e "
    const { ScoutDeadline } = await import('$PLUGIN')
    const hooks = await ScoutDeadline()
    await hooks['chat.params']({ sessionID: 's', agent: '$3' })
    try { await hooks['tool.execute.before']({ tool: 'grep', sessionID: 's', callID: 'c' }); console.log('allow') }
    catch (e) { console.log(/Scout limit of $2 s/.test(e.message) ? 'deny' : 'garbage: ' + e.message) }" 2>&1)
  if [[ $got == "$4" ]]; then echo "ok   $1"; else echo "FAIL $1: got $got want $4"; fail=1; fi
}

expect "scout within the limit" 500 scout allow
expect "scout past the limit" 0 scout deny
expect "other agent past the limit" 0 build allow

exit $fail
