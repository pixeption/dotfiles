import { atom, read, update } from 'claude-code'
import type { EngineInterface, ModelUsage, Register } from 'claude-code'

// Break-even: a 20-step round resumed here reads ~0.2M cache-equivalent, as much as a fresh spawn.
const CONTINUE_LINE = 100_000
// A round resumed here costs well over a fresh spawn; bee-context-nudge pauses here.
const RETIRE_AT = 200_000
const CLAUDE_TTL_MS = 5 * 60_000
// A sub-agent waiting past its 5-minute cache wakes cold; 30s spare for the wake-up step.
const MAX_SUBAGENT_WAIT_MS = 4.5 * 60_000
const HANDOVER = '[bees:handover]'

const contexts = atom({ plugin: 'bees-budget', key: 'contexts' } as const, {})

type Row = { label: string; tokens: number; at: number; isRunning: boolean }

const contextTokens = (u: ModelUsage) =>
  u.input_tokens + u.cache_read_input_tokens + u.cache_creation_input_tokens + u.output_tokens

const kilo = (n: number) => `${Math.round(n / 1000)}k`
const isRetired = (tokens: number) => tokens >= RETIRE_AT
const isCold = (r: Row, now: number) => !r.isRunning && now - r.at > CLAUDE_TTL_MS
const isPastContinueLine = (tokens: number) => tokens >= CONTINUE_LINE

const spawnFresh = (why: string) =>
  `${why}: spawn a fresh bee and brief it from this one's report; a retirement message may start with ${HANDOVER}.`

const coldFor = (r: Row, now: number) => `${r.label}'s cache is cold, ${Math.floor((now - r.at) / 60_000)}m since its last step`

const refusal = (r: Row, now: number) => {
  if (isRetired(r.tokens)) return spawnFresh(`${r.label} is at ${kilo(r.tokens)} context, past the ${kilo(RETIRE_AT)} retire line`)
  if (isPastContinueLine(r.tokens)) return spawnFresh(`${r.label} is at ${kilo(r.tokens)} context, past the ${kilo(CONTINUE_LINE)} continue line`)
  if (isCold(r, now)) return spawnFresh(coldFor(r, now))
  return undefined
}

const capWait = (ms: number) => Math.min(ms, MAX_SUBAGENT_WAIT_MS)

const waitTooLong = (ms: number) =>
  `A sub-agent's foreground wait is capped at ${MAX_SUBAGENT_WAIT_MS} ms, past which its cache is cold; this asked ${ms} ms. Rerun it with run_in_background: true and act on its notification, or with a timeout of at most ${MAX_SUBAGENT_WAIT_MS} ms.`

const agentRows = async ($: EngineInterface, isWanted: (type: string) => boolean): Promise<(Row & { id: string })[]> => {
  const recorded = await read($, contexts)
  return (await $.agent.list()).flatMap(a => {
    const bee = recorded[a.id]
    return isWanted(a.type) && bee
      ? [{ id: a.id, label: a.name ?? a.description, tokens: bee.tokens, at: bee.at, isRunning: a.status === 'running' }]
      : []
  })
}

const beeRows = ($: EngineInterface) => agentRows($, type => type.startsWith('bee-'))

const isOwnersPrompt = (kind: string) => kind === 'composer' || kind === 'bridge'

let viewedAgentId: string | undefined

export const register: Register = on => {
  on('tool.call', { tool: 'Monitor' }, ($, e, next) =>
    next(e.agentId ? { ...e, timeout_ms: capWait(e.timeout_ms ?? 300_000) } : e))

  on('tool.call', { tool: 'Bash' }, ($, e, next) => {
    const isSubagentWait = e.agentId && !e.run_in_background && e.timeout
    return isSubagentWait && e.timeout! > MAX_SUBAGENT_WAIT_MS ? { deny: waitTooLong(e.timeout!) } : next(e)
  })

  on('turn.step', async function* ($, e, next) {
    const step = yield* next(e)
    const { agentId } = e
    const { usage } = step
    if (agentId && usage) {
      const bee = { tokens: contextTokens(usage), at: await $.clock.now() }
      await update($, contexts, all => ({ ...all, [agentId]: bee }))
    }
    return step
  })

  on('session.send', async ($, e, next) => {
    if (e.text.startsWith(HANDOVER)) return next(e)
    const to = e.to.replace(/ \[[^\]]*\]$/, '')
    const bee = (await beeRows($)).find(r => r.id === to || r.label === to)
    const reason = bee && refusal(bee, await $.clock.now())
    return reason ? { isDelivered: false, reason } : next(e)
  })

  on('prompt.submit', async ($, e, next) => {
    if (!viewedAgentId || !isOwnersPrompt(e.origin.kind) || e.text.startsWith(HANDOVER)) return next(e)
    const now = await $.clock.now()
    const agent = (await agentRows($, () => true)).find(r => r.id === viewedAgentId)
    return agent && isCold(agent, now)
      ? { drop: `${coldFor(agent, now)}: spawn a fresh agent instead, or start the message with ${HANDOVER} to send it anyway.` }
      : next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, ($, e, next) => {
    viewedAgentId = e.props.view.agentId
    return next(e)
  })
}
