export type Scenario = { id: string; title: string; isDone: boolean }
export type Capability = { title: string; items: Scenario[] }
export type Progress = { capabilities: Capability[]; done: number; total: number }
export type Board = { progress: Progress | null; error: string | null; isHidingDone: boolean }

declare module 'claude-code' {
  interface PluginState {
    atdd: { board: Shaped<Board> }
  }
}
