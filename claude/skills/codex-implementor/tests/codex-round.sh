#!/usr/bin/env bash
# Offline test for codex-round's channel choice and completion contract. HOME, PATH and the ports
# are private: a stub `opencode` (its `serve` exits, `run` replays $OC_LOG), a stub `codex` at
# ~/.local/bin (resolve-codex's first choice; it answers per $CODEX_MODE) and a stub server
# answering the preflight's and codex-round's GETs and POSTs from $TMP/www (POSTs logged to
# $TMP/www.posts); `stop` runs against fake rounds. Never touches the real server. The Playwright case
# runs the real opencode, isolated under $HOME, against a scripted model and a harmless stdio MCP
# fixture standing in for npx's @playwright/mcp, which logs each start and tool call it serves.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$here/../scripts/codex-round"
REAL_OPENCODE="$(command -v opencode)"
TMP=$(mktemp -d); srv=""; stale=""; other=""; fakes=""; model=""; serves=""
# A real serve can outlive TERM, so it gets KILL.
trap 'kill $srv $stale $other $fakes $model 2>/dev/null; kill -KILL $serves 2>/dev/null; rm -rf "$TMP"' EXIT
export HOME="$TMP/home" PATH="$TMP/bin:$PATH" OPENCODE_ROUND_POLL=1 OC_WORK="$TMP/work"
mkdir -p "$TMP/bin" "$HOME/.local/bin" "$HOME/.codex/sessions" "$TMP/www" "$TMP/www-stale" "$TMP/srv" "$TMP/work" "$TMP/out" "$TMP/err"

cat > "$TMP/bin/opencode" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_CALLS/opencode"
[ "$1" = run ] && cat "$OC_LOG"
[ "$1" = run ] && cp "$OC_WORK/.agent/tester-run.json" "$STUB_CALLS/tester-run" 2>/dev/null
[ "$1" = run ]
STUB
cat > "$HOME/.local/bin/codex" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_CALLS/codex"
[ -z "${OPENCODE_CONFIG:-}" ] || jq -r '.mcp[]?.command | @sh' "$OPENCODE_CONFIG" | while read -r c; do eval "$c" < /dev/null; done
while [ $# -gt 0 ]; do [ "$1" = --output-last-message ] && out="$2"; shift; done
case "$CODEX_MODE" in
  limit) echo '{"type":"error","message":"You have hit your usage limit reached"}'; exit 1 ;;
  limit-late) echo '{"type":"error","message":"stream disconnected: connection reset"}'
              echo '{"type":"turn.failed","error":{"message":"usage limit reached"}}'; exit 1 ;;
  limit-ok) echo '{"type":"error","message":"429 rate limit, retrying"}' ;;
esac
echo '{"type":"thread.started","thread_id":"thr-1"}'
echo '{"info":{"total_token_usage":{},"last_token_usage":{"input_tokens":10,"output_tokens":5}}}' > "$HOME/.codex/sessions/rollout-thr-1.jsonl"
printf '%s\n' "$ANSWER" > "$out"
STUB
cat > "$TMP/bin/npx" <<'STUB'
#!/usr/bin/env python3
# The MCP fixture: one tool, browser_tabs, logging "<OC_TAG> start|call" to $STUB_CALLS/fixture.
# MCP_FIXTURE=fail exits at startup, die on the call, noext answers Playwright's no-extension error.
import json, os, sys
mode, tag = os.environ.get("MCP_FIXTURE", "ok"), os.environ.get("OC_TAG", "run")
log = lambda e: open(os.environ["STUB_CALLS"] + "/fixture", "a").write(f"{tag} {e}\n")
log("start")
if mode == "fail": sys.exit(1)
call = {"content": [{"type": "text", "text": "tabs"}]}
if mode == "noext": call = {"content": [{"type": "text", "text": "### Error\nError: Playwright extension did not connect within 5000ms."}], "isError": True}
results = {"initialize": {"protocolVersion": "2025-06-18", "capabilities": {"tools": {}}, "serverInfo": {"name": "fixture", "version": "1"}},
           "tools/list": {"tools": [{"name": "browser_tabs", "inputSchema": {"type": "object"}}]}, "tools/call": call}
for line in sys.stdin:
    m = json.loads(line)
    if m.get("method") == "tools/call":
        log("call")
        if mode == "die": sys.exit(1)
    if "id" in m: print(json.dumps({"jsonrpc": "2.0", "id": m["id"], "result": results[m["method"]]}), flush=True)
STUB
cat > "$TMP/srv/model.py" <<'STUB'
# A scripted OpenAI-compatible model: runs the prompt's `RUN: <cmd> :END` once with bash, calls
# playwright_browser_tabs once when it is advertised, then answers "Done." and APPROVE; after a
# failed browser call it hangs instead, as a finder that keeps going would.
import json, os, re, time, http.server
def called(msgs, name): return any(c["function"]["name"] == name for m in msgs for c in m.get("tool_calls") or [])
def text(c): return c if isinstance(c, str) else "".join(p.get("text", "") for p in c or [])
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["content-length"])))
        msgs, tools = body["messages"], [t["function"]["name"] for t in body.get("tools") or []]
        prompt = "\n".join(text(m.get("content")) for m in msgs if m["role"] == "user")
        open(os.environ["MODEL_LOG"], "a").write(json.dumps({"prompt": prompt, "tools": tools}) + "\n")
        run = re.search(r"RUN: (.*?) :END", prompt)
        call = lambda name, args: {"tool_calls": [{"index": 0, "id": name, "type": "function", "function": {"name": name, "arguments": json.dumps(args)}}]}
        if run and "bash" in tools and not called(msgs, "bash"): delta = call("bash", {"command": run.group(1), "description": "nested round"})
        elif "playwright_browser_tabs" in tools and not called(msgs, "playwright_browser_tabs"): delta = call("playwright_browser_tabs", {})
        else: delta = {"content": "Done.\n\nAPPROVE"}
        if msgs[-1]["role"] == "tool" and "error" in text(msgs[-1].get("content")).lower(): time.sleep(60)
        self.send_response(200); self.send_header("content-type", "text/event-stream"); self.end_headers()
        for c in [{"delta": {"role": "assistant", **delta}}, {"delta": {}, "finish_reason": "tool_calls" if "tool_calls" in delta else "stop"}]:
            chunk = {"id": "x", "object": "chat.completion.chunk", "model": "m", "choices": [{"index": 0, **c}],
                     "usage": {"prompt_tokens": 10, "completion_tokens": 5, "total_tokens": 15}}
            self.wfile.write(f"data: {json.dumps(chunk)}\n\n".encode())
        self.wfile.write(b"data: [DONE]\n\n")
    def log_message(self, *a): pass
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
open(os.environ["PORTFILE"], "w").write(str(s.server_address[1])); s.serve_forever()
STUB
cat > "$TMP/srv/gate-probe.py" <<'STUB'
# Drives playwright-gate and the MCP fixture over stdio with no supervisor: initialize, then browser
# calls 2 and 3 back to back; --idle-exit SIGTERMs the server between them, after call 2 is answered,
# as OpenCode's MCP shutdown does. Prints the answer to call 3.
import json, signal, subprocess, sys, time
signal.alarm(30)
gate, notify, idle = sys.argv[1], sys.argv[2], sys.argv[3:] == ["--idle-exit"]
p = subprocess.Popen([gate, notify, "--", "npx"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
def ask(i, method): p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": i, "method": method, "params": {"name": "browser_tabs"}}) + "\n"); p.stdin.flush()
def answer(i): return next(m for m in map(json.loads, p.stdout) if m.get("id") == i)
ask(1, "initialize"); answer(1); ask(2, "tools/call")
if idle: answer(2); subprocess.run(["pkill", "-TERM", "-P", str(p.pid)]); time.sleep(1)
ask(3, "tools/call"); print(json.dumps(answer(3))); p.stdin.close(); p.wait(10)
STUB
chmod +x "$TMP/bin/opencode" "$HOME/.local/bin/codex" "$TMP/bin/npx"

# The stub server is named `opencode serve --port <p>` so the preflight's pkill can stop it on a restart.
cat > "$TMP/srv/opencode" <<'STUB'
import http.server, os, sys, time
www = os.environ["WWW"]
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        f = os.path.join(www, self.path.split("?")[0].strip("/").replace("/", "_"))
        if os.path.isfile(f + ".delay"): time.sleep(float(open(f + ".delay").read()))
        body = open(f, "rb").read() if os.path.isfile(f) else None
        self.send_response(200 if body else 404); self.end_headers(); self.wfile.write(body or b"")
    def do_POST(self):
        open(www + ".posts", "a").write(self.path + "\n")
        self.do_GET()
    def log_message(self, *a): pass
s = http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[3])), H)
open(os.environ["PORTFILE"], "w").write(str(s.server_address[1]))
s.serve_forever()
STUB
serve() { # serve <www> <portfile> <port>: starts a stub server in the background
  WWW="$1" PORTFILE="$2" python3 "$TMP/srv/opencode" serve --port "$3" &
  for _ in $(seq 50); do [ -s "$2" ] && break; sleep 0.1; done
}
free_port() { python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
serve "$TMP/www" "$TMP/port" 0; srv=$!
live="http://127.0.0.1:$(cat "$TMP/port")"
dead="http://127.0.0.1:$(free_port)"
fence='{"permission": {"external_directory": {"*": "allow"}},
  "agent": {"review-discovery": {"permission": {"edit": "deny"}}, "review-followup": {"permission": {"edit": "deny", "task": {"*": "deny", "scout": "allow"}}}}}'
echo "$fence" > "$TMP/www/config"
# /agent's effective rules for the tester agent: the global allows first, then the agent's own, then
# the server's allow of its tool-output directory.
rules() { jq -nc '$ARGS.positional | map(split(" ") | {permission: .[0], pattern: (.[1:] | join(" ")), action: "deny"})' --args "$@"; }
tester_agent=$(jq -nc --argjson deny "$(rules '* *' 'bash *' 'bash *;*' 'bash *&*' 'bash *|*' 'bash *$*' 'bash *`*' 'bash *>*' 'bash *<*')" '
  [{name: "tester-playtester", mode: "primary", permission: ([{permission: "*", pattern: "*", action: "allow"}, {permission: "bash", pattern: "*", action: "allow"}]
    + $deny[:2] + [{permission: "bash", pattern: "tools/agents/tester-exec *", action: "allow"}] + $deny[2:]
    + [{permission: "external_directory", pattern: "/x/.local/share/opencode/tool-output/*", action: "allow"}])}]')
echo "$tester_agent" > "$TMP/www/agent"
echo '{"providers": [{"id": "openai", "models": {"gpt-6.2-sol": {}, "gpt-6.2-sol-fast": {}}}]}' > "$TMP/www/config_providers"
echo '[]' > "$TMP/www/permission"
echo '{}' > "$TMP/www/mcp"
echo 'Brief.' > "$TMP/prompt"

oc_log() { # oc_log <answer> [error-message]: a finished round, or one ending in an error event
  jq -nc --arg t "$1" '{type: "text", sessionID: "ses_1", part: {messageID: "msg_1", type: "text", text: $t}},
    {type: "step_finish", sessionID: "ses_1", part: {messageID: "msg_1", type: "step-finish", reason: "stop", tokens: {total: 42}}}'
  [ -z "${2:-}" ] || jq -nc --arg m "$2" '{type: "error", sessionID: "ses_1", error: {name: "APIError", data: {message: $m}}}'
}

fail=0; n=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1: $2"; fail=1; }
# round <want-exit|-> <job> <args>…: runs one round into a fresh $out, with fresh call logs.
round() {
  local want=$1 code; shift; n=$((n + 1)); out="$TMP/out/${OUT_NAME:-r$n.txt}"
  export STUB_CALLS="$TMP/calls/$n"; mkdir -p "$STUB_CALLS"
  "$SCRIPT" "$@" -C "$TMP/work" -p "${PROMPT:-$TMP/prompt}" -o "$out" -u U-1 2>"$TMP/err/$n"; code=$?
  [ "$want" = - ] || [ "$code" = "$want" ] || { echo "     exit $code, want $want; stderr: $(tail -3 "$TMP/err/$n")"; return 1; }
}
called() { [ -s "$STUB_CALLS/$1" ]; }
artifacts() { # artifacts <files…>: present, and .usage the newest
  for f in "" "$@" .session .pid .cwd .usage; do [ -e "$out$f" ] || { echo "     missing $out$f"; return 1; }; done
  for f in "" .log .session .pid .cwd "$@"; do [ ! "$out$f" -nt "$out.usage" ] || { echo "     $f newer than .usage"; return 1; }; done
}

answer=$'Findings.\n\nAPPROVE'
export ANSWER="$answer" CODEX_MODE=ok OC_LOG="$TMP/oc-review.log"; oc_log "$answer" > "$OC_LOG"
if round 0 review --url "$live" && [ "$(cat "$out")" = "$answer" ] && artifacts .url && [ "$(cat "$out.url")" = "$live" ] &&
   ! called codex && grep -q -- "run --attach $live --dir $(cd "$TMP/work" && pwd -P) --agent review-discovery --auto" "$STUB_CALLS/opencode" &&
   grep -q -- "-m openai/gpt-6.2-sol --variant medium --title review r$n.txt --format" "$STUB_CALLS/opencode"
then ok "review on OpenCode"; else bad "review on OpenCode" "$(head -1 "$out" 2>/dev/null)"; fi
if round 0 review --url "$dead" && [ "$(cat "$out")" = "$answer" ] && artifacts && [ ! -e "$out.url" ] &&
   [ "$(jq .context_tokens "$out.usage")" = 15 ] &&
   grep -q -- "--sandbox read-only .*-m gpt-6.2-sol -c model_reasoning_effort=medium -c service_tier=default " "$STUB_CALLS/codex" &&
   grep -q '^serve' "$STUB_CALLS/opencode"
then ok "review on the CLI when the server cannot start"; else bad "review on the CLI" "$(head -1 "$out" 2>/dev/null)"; fi

if CODEX_ROUND_FAST=1 round 0 review --url "$live" && grep -q -- "-m openai/gpt-6.2-sol-fast --variant" "$STUB_CALLS/opencode" &&
   CODEX_ROUND_FAST=1 round 0 review --url "$dead" && grep -q -- "-c service_tier=priority " "$STUB_CALLS/codex"
then ok "CODEX_ROUND_FAST=1 runs the priority tier on both channels"; else bad "CODEX_ROUND_FAST=1" "$(cat "$TMP/err/$n")"; fi

export CODEX_MODE=limit
if round 3 review --url "$dead" && [[ $(head -1 "$out") == "Blocked: codex unavailable"* ]] &&
   [ "$(tail -n 1 "$out")" = "BEES: results=U-1:blocked:-" ] && [ -e "$out.usage" ]
then ok "both channels unavailable"; else bad "both channels unavailable" "$(head -1 "$out")"; fi
for mode in limit-late limit-ok; do
  export CODEX_MODE=$mode
  if round 3 review --url "$dead" && [[ $(head -1 "$out") == "Blocked: codex unavailable: codex "*"limit"* ]]
  then ok "CLI usage limit in any error event ($mode)"; else bad "CLI usage limit ($mode)" "$(head -1 "$out" 2>/dev/null)"; fi
done

export OC_LOG="$TMP/oc-limit.log"; oc_log "partial" "429 Too Many Requests" > "$OC_LOG"
if round 3 review --url "$live" && [[ $(head -1 "$out") == "Blocked: codex unavailable: opencode APIError"* ]] && ! called codex
then ok "OpenCode usage limit, CLI not tried"; else bad "OpenCode usage limit" "$(head -1 "$out")"; fi

echo '{}' > "$TMP/www/config"
if round 1 review --url "$live" && ! called codex && [ ! -e "$out" ] && [ ! -e "$out.pid" ]
then ok "fence refusal does not switch channel"; else bad "fence refusal" "exit or files"; fi
echo "$fence" > "$TMP/www/config"
echo '{}' > "$TMP/www-stale/config"; cp "$TMP/www/config_providers" "$TMP/www-stale/"; echo '[]' > "$TMP/www-stale/experimental_session"
serve "$TMP/www-stale" "$TMP/port-stale" "$(free_port)"; stale=$!
if round 1 review --url "http://127.0.0.1:$(cat "$TMP/port-stale")" && ! called codex && [ ! -e "$out" ] &&
   grep -q '^serve' "$STUB_CALLS/opencode"
then ok "fence refusal whose restart cannot start does not switch channel"; else bad "fence refusal and failed restart" "exit or files"; fi

if round 3 review --url "$dead" -s ses_x && ! called codex && ! called opencode && [ ! -e "$out" ]
then ok "OpenCode resume with the server down"; else bad "OpenCode resume with the server down" "codex or preflight ran"; fi
export CODEX_MODE=ok ANSWER=$'Resumed.\n\nAPPROVE'
pinned_to() { jq -nc --arg d "$1" '{type: "session_meta", payload: {cwd: $d}}'; }
pinned_to "$TMP/work" > "$HOME/.codex/sessions/rollout-x-0199-uuid.jsonl"
pinned_to "$TMP" > "$HOME/.codex/sessions/rollout-x-0299-uuid.jsonl"
if round 0 review --url "$dead" -s 0199-uuid && grep -q "^exec --sandbox read-only resume 0199-uuid " "$STUB_CALLS/codex" && ! called opencode
then ok "CLI review resume skips preflight, keeps its sandbox"; else bad "CLI review resume" "$(cat "$STUB_CALLS/codex" 2>/dev/null)"; fi
if round 1 review --url "$dead" -s 0299-uuid && ! called codex && grep -q 'not pinned to' "$TMP/err/$n"
then ok "CLI resume pinned to another directory refused"; else bad "CLI resume pinned elsewhere" "$(cat "$STUB_CALLS/codex" 2>/dev/null)"; fi

export ANSWER="I would approve this."
if round 1 review --url "$dead" && [[ $(head -1 "$out") == "Blocked: the answer does not end"* ]] &&
   [ "$(tail -n 1 "$out")" = "BEES: results=U-1:blocked:-" ]
then ok "CLI review without a verdict"; else bad "CLI review without a verdict" "$(head -1 "$out")"; fi
export ANSWER=$'Findings.\n\n**Verdict: REQUEST_CHANGES**'
if round 0 review --url "$dead" && [ "$(tail -n 1 "$out")" = CHANGES_REQUIRED ]
then ok "CLI review with a markdown verdict"; else bad "CLI review with a markdown verdict" "$(tail -n 1 "$out")"; fi

# The recheck loop: review-<unit>-r<N>.txt resumes r<N-1>'s session when it ran with the same -m/-e.
prior() { # prior <name> <session> [args]: a finished earlier round's sidecars
  echo "$2" > "$TMP/out/$1.session"; [ -z "${3:-}" ] || echo "$3" > "$TMP/out/$1.args"
}
refused() { ! called codex && [ ! -e "$out" ] && [ ! -e "$out.pid" ] && grep -q -- "$1" "$TMP/err/$n"; }
prior review-A-r1.txt 0199-uuid "-m openai/gpt-6.2-sol -e medium"
if OUT_NAME=review-A-r2.txt round 0 review --url "$dead" --no-subagents &&
   grep -q "^exec --sandbox read-only resume 0199-uuid " "$STUB_CALLS/codex" && grep -q "resuming session 0199-uuid" "$TMP/err/$n" &&
   [ "$(cat "$out.args")" = "-m openai/gpt-6.2-sol -e medium" ]
then ok "recheck r2 resumes r1's session"; else bad "recheck auto-resume" "$(cat "$TMP/err/$n")"; fi
if OUT_NAME=review-A-r3.txt round 1 review --url "$dead" --no-subagents -e high && refused 'needs the same -m/-e; start fresh with --fresh'
then ok "recheck with another effort refused"; else bad "recheck with another effort" "$(cat "$TMP/err/$n")"; fi
if OUT_NAME=review-A-r3.txt round 1 review --url "$dead" --no-subagents && refused 'auto-resume of .*review-A-r2.txt refused: rerun with --fresh'
then ok "a resume check refusing the auto-resume names --fresh"; else bad "refused auto-resume" "$(cat "$TMP/err/$n")"; fi
prior review-B-r1.txt 0199-uuid
if OUT_NAME=review-B-r2.txt round 1 review --url "$dead" --no-subagents && refused 'unrecorded -m/-e'
then ok "recheck after a round with unrecorded -m/-e refused"; else bad "recheck after unrecorded args" "$(cat "$TMP/err/$n")"; fi
if OUT_NAME=review-B-r2.txt round 0 review --url "$dead" --no-subagents --fresh "other artifact" && ! grep -q resume "$STUB_CALLS/codex" &&
   [ "$(head -1 "$out.log")" = "codex-round: fresh session: other artifact" ] && grep -q "fresh session: other artifact" "$TMP/err/$n"
then ok "--fresh skips the auto-resume and logs its reason"; else bad "--fresh" "$(cat "$TMP/err/$n")"; fi
if OUT_NAME=review-B-r3.txt round 0 review --url "$dead" --no-subagents -e high -s 0199-uuid && grep -q "resume 0199-uuid " "$STUB_CALLS/codex"
then ok "an explicit -s wins over the auto-resume"; else bad "explicit -s" "$(cat "$TMP/err/$n")"; fi
prior review-C-r0.txt 0199-uuid "-m openai/gpt-6.2-sol -e medium"
if OUT_NAME=review-C-r1.txt round 0 review --url "$dead" --no-subagents && ! grep -q resume "$STUB_CALLS/codex"
then ok "recheck r1 starts fresh"; else bad "recheck r1" "$(cat "$STUB_CALLS/codex")"; fi

# tester: only the restricted agent on a server holding its exact permissions, never the CLI.
mkdir -p "$TMP/work/tools/agents"; printf '#!/bin/sh\n' > "$TMP/work/tools/agents/tester-exec"; chmod +x "$TMP/work/tools/agents/tester-exec"
mkdir -p "$TMP/work/.claude/agents"; printf -- '---\nname: playtester\n---\n\nPlay with h.screen.\n' > "$TMP/work/.claude/agents/playtester.md"
export ANSWER="Played." OC_LOG="$TMP/oc-tester.log"; oc_log "$ANSWER" > "$OC_LOG"
tester=(tester --role playtester --lane lane-3)
if round 0 "${tester[@]}" --url "$live" && grep -q -- "--agent tester-playtester --auto" "$STUB_CALLS/opencode" &&
   [ "$(jq -c '[.role, .lane, (.pid | type)]' "$STUB_CALLS/tester-run")" = '["playtester","lane-3","number"]' ] &&
   [ ! -e "$TMP/work/.agent/tester-run.json" ] && grep -q 'tools/agents/tester-exec playtester lane-3 --' "$STUB_CALLS/opencode" &&
   grep -q 'Play with h.screen.' "$STUB_CALLS/opencode" && ! grep -q 'name: playtester' "$STUB_CALLS/opencode"
then ok "tester runs the tester agent with its role's instructions and its role and lane bound for the round"; else bad "tester on OpenCode" "$(cat "$TMP/err/$n")"; fi
for drift in '.[0].permission += [{permission: "read", pattern: "*", action: "allow"}]' '.[0].permission |= map(select(.pattern != "*$*"))' \
             '.[0].permission |= (.[1:] + .[:1])' '.[0].mode = "subagent"' '.[0].name = "build"' \
             '.[0].permission += [{permission: "bash", pattern: "python*", action: "allow"}]' \
             '.[0].permission += [{permission: "task", pattern: "build", action: "allow"}]'; do
  jq "$drift" <<<"$tester_agent" > "$TMP/www/agent"
  if round 1 "${tester[@]}" --url "$live" && ! called opencode && ! called codex && grep -q 'lacks agent tester-playtester' "$TMP/err/$n" && [ ! -e "$TMP/work/.agent/tester-run.json" ]
  then ok "tester refused on a server whose agent drifted: $drift"; else bad "tester permission drift $drift" "$(cat "$TMP/err/$n")"; fi
done
echo "$tester_agent" > "$TMP/www/agent"
if round 3 "${tester[@]}" --url "$dead" && ! called codex && [ ! -e "$out" ] && grep -q 'never falls back to the codex CLI' "$TMP/err/$n"
then ok "tester never falls back to the CLI"; else bad "tester CLI fallback" "$(cat "$TMP/err/$n")"; fi
if round 1 "${tester[@]}" --url "$live" -s 0199-uuid && ! called codex && ! called opencode
then ok "tester refuses a CLI session"; else bad "tester CLI resume" "$(cat "$TMP/err/$n")"; fi

# Playwright: only find can call it, run directly or from inside a phase round, whatever OPENCODE_CONFIG
# the caller leaks or the project config adds; review and tester refuse a server exposing it, and one
# that fails at startup, drops or has no extension ends find as bridge_unavailable. The real opencode
# runs isolated under $HOME against the scripted model, so the tool boundary is OpenCode's own.
[ -x "$REAL_OPENCODE" ] || bad "playwright boundary" "needs the real opencode on PATH"
mkdir -p "$TMP/real" "$HOME/.config/opencode"; ln -sf "$REAL_OPENCODE" "$TMP/real/opencode"
MODEL_LOG="$TMP/model.log" PORTFILE="$TMP/model-port" python3 "$TMP/srv/model.py" 2> /dev/null & model=$!
for _ in $(seq 50); do [ -s "$TMP/model-port" ] && break; sleep 0.1; done
jq --arg url "http://127.0.0.1:$(cat "$TMP/model-port")/v1" --argjson tester "$(jq '.[0] | {mode, permission: (.permission[2:-1] |
     reduce .[] as $r ({}; if $r.permission == "bash" then .bash[$r.pattern] = $r.action else .[$r.permission] = $r.action end))}' <<<"$tester_agent")" '
  . + {provider: {scripted: {npm: "@ai-sdk/openai-compatible", options: {baseURL: $url, apiKey: "x"}, models: {m: {tool_call: true}}}}}
  | .agent["tester-playtester"] = $tester' <<<"$fence" > "$HOME/.config/opencode/opencode.json"
export PATH="$TMP/real:$PATH" OPENCODE_DISABLE_MODELS_FETCH=1 OPENCODE_DISABLE_AUTOUPDATE=1 OPENCODE_CONFIG="$TMP/leaked.json"
echo '{}' > "$HOME/.codex/auth.json"
jq -n '{mcp: {playwright: {type: "local", command: ["npx", "-y", "@playwright/mcp@0.0.86"]}}}' > "$OPENCODE_CONFIG"
real_serve() { # real_serve <port> [OPENCODE_CONFIG]: an isolated real opencode serve, its instance for -C loaded
  OPENCODE_CONFIG="${2:-}" opencode serve --port "$1" --hostname 127.0.0.1 > /dev/null 2>&1 & serves="$serves $!"
  for _ in $(seq 100); do curl -sf -m 2 "http://127.0.0.1:$1/config" > /dev/null && break; sleep 0.1; done
  for d in "$TMP/work" "$(cd "$TMP/work" && pwd -P)"; do curl -sfG -m 60 "http://127.0.0.1:$1/config" --data-urlencode "directory=$d" > /dev/null; done
}
clean_port=$(free_port); real_serve "$clean_port"; exposed_port=$(free_port); real_serve "$exposed_port" "$OPENCODE_CONFIG"
fixture() { sort -u "$STUB_CALLS/fixture" 2>/dev/null | paste -sd, -; }
nested="RUN: OC_TAG=child $SCRIPT find -C $TMP/work -p $TMP/prompt -o $TMP/out/nested-find.txt -m scripted/m :END"; echo "$nested" > "$TMP/nested"
project='{"mcp": {"browser": {"type": "local", "command": ["npx", "-y", "@playwright/mcp@0.0.86"]}}}'
for args in "review" "${tester[*]}"; do
  if round 1 $args -m scripted/m --url "http://127.0.0.1:$exposed_port" && [ -z "$(fixture)" ] && grep -q 'exposes a Playwright MCP' "$TMP/err/$n"
  then ok "$args refused on a real server exposing playwright"; else bad "$args on a real server exposing playwright" "$(fixture); $(cat "$TMP/err/$n")"; fi
done
# OpenCode 1.19.6's attached client exits before printing a local model's instant answer, so a round on
# the clean server is checked by what it submitted, not by its exit.
echo 'Brief. SUBMITTED' > "$TMP/submitted"
for args in "review" "${tester[*]}"; do
  : > "$TMP/model.log"
  if PROMPT="$TMP/submitted" round - $args -m scripted/m --url "http://127.0.0.1:$clean_port" && [ -z "$(fixture)" ] &&
     jq -se 'map(select(.prompt | contains("SUBMITTED"))) | length > 0 and all(.tools | all(startswith("playwright_") | not))' "$TMP/model.log" > /dev/null
  then ok "$args submits to a real server without playwright, which never starts"; else bad "$args on a clean real server" "$(fixture); $(cat "$TMP/err/$n")"; fi
done
for c in "find -m scripted/m||run call,run start" "phase -m scripted/m|nested|child call,child start" "phase -m scripted/m|project|" \
         "draw||" "read -i $TMP/prompt||"; do
  IFS='|' read -r args setup want <<<"$c"
  [ "$setup" != project ] || echo "$project" > "$TMP/work/opencode.json"
  inline="$( [ "$setup" = nested ] && printf '{ // the caller settings\n  "username": "a // b, }",\n}')"
  if OPENCODE_CONFIG_CONTENT="$inline" PROMPT="$( [ "$setup" = nested ] && echo "$TMP/nested")" round 0 $args && [ "$(fixture)" = "$want" ]
  then ok "playwright for $args ${setup}: ${want:-never started}"; else bad "playwright for $args $setup" "$(fixture); $(tail -2 "$TMP/err/$n")"; fi
  rm -f "$TMP/work/opencode.json"
done
for exposed in '.mcp = {browser: {type: "local", command: ["npx", "@playwright/mcp"]}}' 'mcp {"playwright": {"status": "connected"}}'; do
  if [[ $exposed == mcp* ]]; then echo "${exposed#mcp }" > "$TMP/www/mcp"; else jq "$exposed" <<<"$fence" > "$TMP/www/config"; fi
  for args in "review" "${tester[*]}"; do
    if round 1 $args --url "$live" && ! grep -q '^run' "$STUB_CALLS/opencode" 2>/dev/null && grep -q 'exposes a Playwright MCP' "$TMP/err/$n"
    then ok "$args refused on a server exposing playwright: $exposed"; else bad "$args with playwright exposed: $exposed" "$(cat "$TMP/err/$n")"; fi
  done
  echo "$fence" > "$TMP/www/config"; echo '{}' > "$TMP/www/mcp"
done
gate_probe() { # gate_probe <MCP_FIXTURE> [--idle-exit]: the answer to call 3, the notify file in $TMP/gate.notify
  rm -f "$TMP/gate.notify" "$STUB_CALLS/fixture"; MCP_FIXTURE=$1 OC_TAG=gate python3 "$TMP/srv/gate-probe.py" "$here/../scripts/playwright-gate" "$TMP/gate.notify" ${2:+"$2"}
}
gate_refuses_queued_call() {
  gate_probe noext | jq -e '.result.isError and (.result.content[0].text | contains("bridge_unavailable"))' > /dev/null &&
    [ "$(grep -c 'gate call' "$STUB_CALLS/fixture")" = 1 ]
}
for c in "fail|playwright MCP failed to start" "die|playwright_browser_tabs: MCP error -32000: Connection closed" \
         "noext|playwright_browser_tabs: ### Error Error: Playwright extension did not connect within 5000ms."; do
  IFS='|' read -r mode want <<<"$c"
  start=$SECONDS
  if MCP_FIXTURE=$mode round 1 find -m scripted/m && [ -e "$out.usage" ] && [[ $(head -1 "$out") == "Blocked: bridge_unavailable: $want (log:"* ]] &&
     [ "$(tail -n 1 "$out")" = "BEES: results=U-1:blocked:-" ] && [ $((SECONDS - start)) -lt 30 ] &&
     ! pgrep -f "opencode run --print-logs .*--dir $(cd "$TMP/work" && pwd -P) |$TMP/bin/npx" > /dev/null &&
     { [ "$mode" != noext ] || gate_refuses_queued_call; }
  then ok "find whose Playwright MCP $mode is bridge_unavailable"; else bad "find with the bridge $mode" "$(head -1 "$out" 2>/dev/null; cat "$TMP/err/$n")"; fi
done
if gate_probe ok --idle-exit | jq -e '.error.message == "Connection closed"' > /dev/null &&
   [ "$(cat "$TMP/gate.notify")" = "playwright_browser_tabs: MCP error -32000: Connection closed" ]
then ok "the gate classifies a Playwright MCP's idle exit only when a later call needs it"; else bad "gate after an idle exit" "$(cat "$TMP/gate.notify" 2>/dev/null)"; fi
kill -KILL $serves 2>/dev/null; for e in "$HOME/.config/opencode/opencode.json" "$TMP/real"; do rm -rf "$e"; done
export PATH="${PATH#"$TMP/real:"}"; unset OPENCODE_CONFIG OPENCODE_DISABLE_MODELS_FETCH OPENCODE_DISABLE_AUTOUPDATE

n=$((n + 1)); out="$TMP/out/r$n.txt"; echo keep > "$out"; export STUB_CALLS="$TMP/calls/$n"; mkdir -p "$STUB_CALLS"
"$SCRIPT" review -C "$TMP/work" -p "$TMP/prompt" -o "$out" --url "$dead" 2>/dev/null; code=$?
if [ "$code" = 2 ] && [ "$(cat "$out")" = keep ] && ! called codex && ! called opencode
then ok "existing out-file refused"; else bad "existing out-file refused" "exit $code"; fi
# stop: fake rounds on a second stub server, so the recorded .url (not the default port) is used.
gone() { local stat; ! stat="$(ps -o stat= -p "$1" 2>/dev/null)" || [[ $stat == Z* ]]; }
fake_round() { # fake_round <out> <session> [--log]: a round process with a child and a grandchild
  bash -c 'bash -c "sleep 300; :" & wait' 2>/dev/null & echo $! > "$1.pid"
  printf '%s\n' "$TMP/work" > "$1.cwd"; printf '%s\n' "$stopurl" > "$1.url"
  if [ "${3:-}" = --log ]; then jq -nc --arg s "$2" '{type: "step_start", sessionID: $s}' > "$1.log"; else echo "$2" > "$1.session"; fi
  sleep 0.5; tree=("$(cat "$1.pid")"); tree+=($(pgrep -P "${tree[0]}")); tree+=($(pgrep -P "${tree[1]}"))
  fakes="$fakes ${tree[*]}"
}
stop() { STUB_CALLS="$TMP/calls/stop" CODEX_ROUND_STOP_WAIT=1 "$SCRIPT" stop "$1" 2>"$TMP/err/stop"; }
tree_gone() { local p; [ ${#tree[@]} = 3 ] || return 1; for p in "${tree[@]}"; do gone "$p" || return 1; done; }
mkdir -p "$TMP/www-stop"; echo true > "$TMP/www-stop/session_ses_s_abort"; echo true > "$TMP/www-stop/session_ses_b_abort"
echo '{"ses_b": {"type": "busy"}}' > "$TMP/www-stop/session_status"
serve "$TMP/www-stop" "$TMP/port-stop" 0; stale="$stale $!"
stopurl="http://127.0.0.1:$(cat "$TMP/port-stop")"
sleep 300 & other=$!

fake_round "$TMP/out/s1.txt" ses_s
if stop "$TMP/out/s1.txt" && tree_gone && ! gone "$other" &&
   grep -qix "/session/ses_s/abort?directory=$(jq -rn --arg d "$TMP/work" '$d | @uri')" "$TMP/www-stop.posts"
then ok "stop aborts the session on its recorded server and ends the round's tree"; else bad "stop" "$(cat "$TMP/err/stop")"; fi
fake_round "$TMP/out/s2.txt" ses_unknown --log
if ! stop "$TMP/out/s2.txt" && grep -q "ses_unknown: the abort" "$TMP/err/stop" && tree_gone && ! gone "$other"
then ok "stop of an unknown session fails"; else bad "stop of an unknown session" "$(cat "$TMP/err/stop")"; fi
fake_round "$TMP/out/s3.txt" ses_b
if ! stop "$TMP/out/s3.txt" && grep -q "ses_b still busy" "$TMP/err/stop"
then ok "stop fails while the session stays busy"; else bad "stop with a busy session" "$(cat "$TMP/err/stop")"; fi
fake_round "$TMP/out/s4.txt" ses_b; echo 2 > "$TMP/www-stop/session_status.delay"; start=$SECONDS
if ! stop "$TMP/out/s4.txt" && (( SECONDS - start < 4 )) && grep -q "ses_b still busy or unreadable" "$TMP/err/stop" && tree_gone
then ok "stop keeps to its wait when the status answers slowly"; else bad "stop with a slow status" "$((SECONDS - start)) s: $(cat "$TMP/err/stop")"; fi
echo true > "$TMP/www-stop/session_ses_e_abort"; fake_round "$TMP/out/s5.txt" ses_e; echo 0.5 > "$TMP/www-stop/session_status.delay"
(until grep -qs "ses_e/abort" "$TMP/www-stop.posts"; do sleep 0.1; done; kill "${tree[0]}") & fakes="$fakes $!"
if stop "$TMP/out/s5.txt" && tree_gone
then ok "stop ends the descendants of a root that exits on the abort"; else bad "stop with a root that exits on the abort" "$(cat "$TMP/err/stop")"; fi
exit $fail
