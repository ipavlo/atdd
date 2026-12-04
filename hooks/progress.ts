import type { Analysis, Capability, Progress, Scenario, ScenarioState } from '../types'

const STATES: Record<string, ScenarioState> = {
  x: 'done',
  '~': 'active',
  ' ': 'open',
  '!': 'noTest',
  '-': 'exempt',
  n: 'notAutomated',
}

// Parses what scripts/progress.sh prints, so the script stays the one
// definition of "done" (DRY with the gate and the orchestrator's report).
export const parseProgress = (text: string): Progress => {
  const analyses: Analysis[] = []
  let analysis: Analysis | undefined
  let capability: Capability | undefined
  let footer: Partial<Progress> = {}

  for (const raw of text.split('\n')) {
    const line = raw.replace(/\r$/, '')
    const header = /^== (.+?) {2}(.*?) {2}(\d+)\/(\d+)\s*$/.exec(line)
    const item = /^ {2}\[([ x~!\-n])\] (\S+) ?(.*)$/.exec(line)
    if (header) {
      const [, file = '', status = '', done = '0', total = '0'] = header
      analysis = { file, status, done: Number(done), total: Number(total), capabilities: [] }
      analyses.push(analysis)
      capability = undefined
    } else if (item) {
      const [, mark = ' ', id = '', rest = ''] = item
      analysis ??= pushAnalysis(analyses)
      if (!capability) {
        capability = { title: '(no capability)', items: [] }
        analysis.capabilities.push(capability)
      }
      capability.items.push(scenario(id, rest, STATES[mark] ?? 'open'))
    } else if (line.startsWith('Done: ')) {
      footer = parseFooter(line)
    } else if (line !== '' && analysis) {
      capability = { title: line.trim(), items: [] }
      analysis.capabilities.push(capability)
    }
  }

  const items = analyses.flatMap(a => a.capabilities.flatMap(c => c.items))
  const count = (state: ScenarioState) => items.filter(i => i.state === state).length

  return {
    analyses: analyses.map(a => ({ ...a, capabilities: a.capabilities.filter(c => c.items.length > 0) })),
    done: footer.done ?? count('done'),
    total: footer.total ?? items.length,
    active: footer.active ?? items.filter(i => i.state === 'active').map(i => i.id),
    open: footer.open ?? count('open'),
    noTest: footer.noTest ?? count('noTest'),
    openAssumptions: footer.openAssumptions ?? 0,
    unapproved: footer.unapproved ?? 0,
  }
}

const scenario = (id: string, rest: string, state: ScenarioState): Scenario => {
  let title = rest.replace(/\*\*/g, '').trim()
  const result: Scenario = { id, title, state }
  const assumes = / \(assumes open (A\d+)\)$/.exec(title)
  if (assumes) {
    result.assumesOpen = assumes[1]
    title = title.slice(0, assumes.index)
  }
  const exempt = / \(exempt: ([^)]*)\)$/.exec(title)
  if (exempt) {
    result.channel = exempt[1]
    title = title.slice(0, exempt.index)
  }
  result.title = title.trim()

  return result
}

const parseFooter = (line: string): Partial<Progress> => {
  const num = (re: RegExp) => {
    const m = re.exec(line)

    return m ? Number(m[1]) : undefined
  }
  const active = /active: ([^·]*?)\s*(?:·|$)/.exec(line)?.[1] ?? 'none'

  return {
    done: num(/^Done: (\d+) of/),
    total: num(/ of (\d+)/),
    active: active === 'none' || active === '' ? [] : active.split(/[\s,]+/).filter(Boolean),
    open: num(/open: (\d+)/),
    noTest: num(/no test: (\d+)/),
    openAssumptions: num(/open assumptions: (\d+)/),
    unapproved: num(/unapproved analyses: (\d+)/),
  }
}

const pushAnalysis = (list: Analysis[]): Analysis => {
  const analysis: Analysis = { file: '(unknown)', status: '', done: 0, total: 0, capabilities: [] }
  list.push(analysis)

  return analysis
}
