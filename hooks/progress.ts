import type { Capability, Progress } from '../types'

// Parses what scripts/progress.sh prints, so the script stays the one
// definition of "done" (DRY with the gate and the orchestrator's report).
export const parseProgress = (text: string): Progress => {
  const capabilities: Capability[] = []
  let current: Capability | undefined

  for (const raw of text.split('\n')) {
    const line = raw.replace(/\r$/, '')
    const item = /^ {2}\[( |x)\] (\S+) ?(.*)$/.exec(line)
    if (item) {
      const [, mark = '', id = '', title = ''] = item
      current ??= pushCapability(capabilities, '(no capability)')
      current.items.push({ id, title: title.replace(/\*\*/g, '').trim(), isDone: mark === 'x' })
    } else if (line !== '' && !line.startsWith('== ') && !line.startsWith('Done: ')) {
      current = pushCapability(capabilities, line.trim())
    }
  }

  const items = capabilities.flatMap(c => c.items)

  return {
    capabilities: capabilities.filter(c => c.items.length > 0),
    done: items.filter(i => i.isDone).length,
    total: items.length,
  }
}

const pushCapability = (list: Capability[], title: string): Capability => {
  const capability: Capability = { title, items: [] }
  list.push(capability)

  return capability
}
