export type BeeContext = { tokens: number; at: number }

declare module 'claude-code' {
  interface PluginState {
    'bees-budget': { contexts: Record<string, BeeContext> }
  }
}
