// Denies a `scout` sub-agent's tool calls once OPENCODE_SCOUT_DEADLINE seconds (default 500) have passed
// since its first model call, so it reports with what it has instead of exploring on.
const limit = Number(process.env.OPENCODE_SCOUT_DEADLINE ?? 500)
const started = new Map()

export const ScoutDeadline = async () => ({
  "chat.params": async ({ sessionID, agent }) => {
    if (agent === "scout" && !started.has(sessionID)) started.set(sessionID, Date.now())
  },
  "tool.execute.before": async ({ sessionID }) => {
    const start = started.get(sessionID)
    if (start !== undefined && Date.now() - start >= limit * 1000)
      throw new Error(`Scout limit of ${limit} s reached: make no more tool calls and report now in your return format, \`Outcome: Needs diagnosis\` if unanswered.`)
  },
})
