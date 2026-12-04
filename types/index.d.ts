export type ScenarioState = 'done' | 'active' | 'open' | 'noTest' | 'exempt' | 'notAutomated'
export type Scenario = {
  id: string
  title: string
  state: ScenarioState
  channel?: string
  assumesOpen?: string
}
export type Capability = { title: string; items: Scenario[] }
// A collapsed analysis has no capabilities: every example is done, exempt or not automated.
export type Analysis = {
  file: string
  status: string
  done: number
  total: number
  capabilities: Capability[]
}
export type Progress = {
  analyses: Analysis[]
  done: number
  total: number
  active: string[]
  open: number
  noTest: number
  openAssumptions: number
  unapproved: number
}
export type Board = { progress: Progress | null; error: string | null; isHidingDone: boolean }

declare module 'claude-code' {
  interface PluginState {
    atdd: { board: Shaped<Board> }
  }
}
