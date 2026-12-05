import { expect, mock, test } from 'claude-code/testing'
import type { Engine } from 'claude-code/testing'
import type { AgentStatus, On, RenderElement } from 'claude-code'

const MINUTE = 60_000

const hive = (on: On, opts: { tokens: number; type?: string; status?: AgentStatus }) => {
  const clock = mock.clock(on, { now: 0 })
  const { type = 'bee-opus-low', status = 'completed' } = opts
  on('agent.list', () => ({ value: [{ id: 'a1', name: 'worker', description: 'unit', type, status }] }))
  on('turn.step', async function* () {
    const usage = { input_tokens: 1, output_tokens: 0, cache_read_input_tokens: opts.tokens - 1, cache_creation_input_tokens: 0, model: 'm' }
    return { turnId: 't', index: 0, answer: '', toolUses: [], stopReason: 'end_turn' as const, usage }
  })
  on('session.send', () => ({ isDelivered: true as const }))
  on('prompt.submit', (_$, e) => ({ text: e.text }))
  on('ui.render', () => h('Box', {}) as RenderElement)
  return clock
}

const stepAs = async ($: Engine, agentId: string) => {
  const stream = $.turn.step({ turnId: 't', index: 0, model: 'm', messageCount: 1, agentId })
  for await (const _ of stream);
}

const send = ($: Engine, text = 'next unit') =>
  $.session.send({ to: 'worker', text, origin: { kind: 'model' } })

test('a warm bee under the continue line gets the message', async ($, on) => {
  hive(on, { tokens: 99_000 })
  await stepAs($, 'a1')
  expect((await send($)).isDelivered).toBe(true)
})

test('a warm bee at the continue line is refused', async ($, on) => {
  hive(on, { tokens: 100_000 })
  await stepAs($, 'a1')
  const sent = await send($)
  expect(sent.isDelivered).toBe(false)
  expect(sent.reason).toMatch(/continue line/)
  expect(sent.reason).toMatch(/spawn a fresh bee/)
  expect(sent.reason).not.toMatch(/budgets/)
})

test('a bee at the retire line is refused', async ($, on) => {
  hive(on, { tokens: 200_000 })
  await stepAs($, 'a1')
  const sent = await send($)
  expect(sent.isDelivered).toBe(false)
  expect(sent.reason).toMatch(/retire/)
  expect(sent.reason).toMatch(/spawn a fresh bee/)
  expect(sent.reason).not.toMatch(/budgets/)
})

test('a bee just under the retire line gets the continue-line refusal', async ($, on) => {
  hive(on, { tokens: 199_999 })
  await stepAs($, 'a1')
  expect((await send($)).reason).toMatch(/continue line/)
})

test('a handover message reaches a bee past the retire line', async ($, on) => {
  hive(on, { tokens: 200_000 })
  await stepAs($, 'a1')
  expect((await send($, '[bees:handover] stop at a safe point')).isDelivered).toBe(true)
})

test('a cold bee at 100k or more is refused', async ($, on) => {
  const clock = hive(on, { tokens: 100_000 })
  await stepAs($, 'a1')
  await clock.advance(6 * MINUTE)
  expect((await send($)).reason).toMatch(/continue line/)
})

test('a cold bee under 100k is refused', async ($, on) => {
  const clock = hive(on, { tokens: 99_000 })
  await stepAs($, 'a1')
  await clock.advance(6 * MINUTE)
  const sent = await send($)
  expect(sent.isDelivered).toBe(false)
  expect(sent.reason).toMatch(/cold/)
  expect(sent.reason).toMatch(/spawn a fresh bee/)
})

test('a bee just inside its 5-minute cache gets the message', async ($, on) => {
  const clock = hive(on, { tokens: 99_000 })
  await stepAs($, 'a1')
  await clock.advance(5 * MINUTE)
  expect((await send($)).isDelivered).toBe(true)
})

test('a handover message reaches a cold bee', async ($, on) => {
  const clock = hive(on, { tokens: 99_000 })
  await stepAs($, 'a1')
  await clock.advance(6 * MINUTE)
  expect((await send($, '[bees:handover] stop at a safe point')).isDelivered).toBe(true)
})

test('a running bee is never cold', async ($, on) => {
  const clock = hive(on, { tokens: 99_000, status: 'running' })
  await stepAs($, 'a1')
  await clock.advance(30 * MINUTE)
  expect((await send($)).isDelivered).toBe(true)
})

test('a running bee at 100k is refused a new brief', async ($, on) => {
  const clock = hive(on, { tokens: 100_000, status: 'running' })
  await stepAs($, 'a1')
  await clock.advance(30 * MINUTE)
  const sent = await send($)
  expect(sent.isDelivered).toBe(false)
  expect(sent.reason).toMatch(/continue line/)
})

test('agents that are not bees pass untouched', async ($, on) => {
  hive(on, { tokens: 300_000, type: 'general-purpose' })
  await stepAs($, 'a1')
  expect((await send($)).isDelivered).toBe(true)
})

const typeToViewed = async ($: Engine, text = 'next unit') => {
  await $.ui.mount({
    plugin: 'bees-budget', surface: 'terminal', component: 'AbovePrompt',
    props: { hasSurvey: false, isWorking: false, maxRows: 10, bodyColumns: 100, scroll: { offset: 0, bodyRows: 10 }, view: { agentId: 'a1' } },
  })
  return $.prompt.submit({ text, wait: false, origin: { kind: 'composer' } })
}

test('the owner cannot type to an agent in view whose cache is cold', async ($, on) => {
  const clock = hive(on, { tokens: 1_000, type: 'general-purpose' })
  await stepAs($, 'a1')
  await clock.advance(6 * MINUTE)
  expect((await typeToViewed($)).drop).toMatch(/cold/)
})

test('the owner can type to a warm agent in view', async ($, on) => {
  const clock = hive(on, { tokens: 1_000, type: 'general-purpose' })
  await stepAs($, 'a1')
  await clock.advance(4 * MINUTE)
  expect((await typeToViewed($)).drop).toBeUndefined()
})

test('a handover prompt reaches a cold agent in view', async ($, on) => {
  const clock = hive(on, { tokens: 1_000, type: 'general-purpose' })
  await stepAs($, 'a1')
  await clock.advance(6 * MINUTE)
  expect((await typeToViewed($, '[bees:handover] wrap up')).drop).toBeUndefined()
})

const waits = (on: On) => {
  const seen: Record<string, unknown>[] = []
  on('tool.call', (_$, e) => {
    seen.push(e)
    return { result: { stdout: '', stderr: '', interrupted: false } }
  })
  return seen
}

const monitor = ($: Engine, timeout_ms: number, agentId?: string) =>
  $.tool.call({ tool: 'Monitor', description: 'gate', command: 'true', timeout_ms, ...(agentId ? { agentId } : {}) })

const bash = ($: Engine, timeout: number, agentId?: string, run_in_background = false) =>
  $.tool.call({ tool: 'Bash', command: 'true', timeout, run_in_background, ...(agentId ? { agentId } : {}) })

test('a sub-agent waits at most 4m30s on a Monitor or a foreground Bash, the main loop as long as it asks', async ($, on) => {
  const seen = waits(on)
  await monitor($, 1_500_000, 'a1')
  await monitor($, 1_500_000)
  const tooLong = await bash($, 600_000, 'a1')
  await bash($, 600_000, 'a1', true)
  await bash($, 120_000, 'a1')
  await bash($, 600_000)
  expect(tooLong.deny).toContain('run_in_background: true')
  expect(seen.map(e => e.timeout_ms ?? e.timeout)).toEqual([270_000, 1_500_000, 600_000, 120_000, 600_000])
})
