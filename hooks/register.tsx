import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Board } from '../types'
import { parseProgress } from './progress'

// ATDD progress pane: what scripts/progress.sh reports, kept beside the chat
// and refreshed whenever acceptance/wip.txt or docs/acceptance/*.md change.

const PANE = 'atdd-progress'
const TITLE = 'ATDD progress'
const POLL_MS = 2000

// Change the tag when Board's fields change: an older stored value is declined.
const board = atom({ plugin: 'atdd', key: 'board' } as const, emptyBoard(), {
  shape: 'board-1',
})

function emptyBoard(): Board {
  return { progress: null, error: null, isHidingDone: false }
}

const isAtddProject = async ($: EngineInterface, root: string) =>
  $.fs.exists(`${root}/.atdd`)

// What the progress depends on; a change means the script must run again.
const signature = async ($: EngineInterface, root: string): Promise<string> => {
  const paths = [`${root}/acceptance/wip.txt`]
  const docs = `${root}/docs/acceptance`
  if (await $.fs.exists(docs)) {
    for (const entry of await $.fs.list(docs)) {
      if (entry.kind === 'file' && entry.name.endsWith('.md')) paths.push(`${docs}/${entry.name}`)
    }
  }
  const parts = await Promise.all(
    paths.map(async path =>
      (await $.fs.exists(path)) ? `${path}@${(await $.fs.stat(path)).mtimeMs}` : `${path}@-`,
    ),
  )

  return parts.join('|')
}

const refresh = async ($: EngineInterface, root: string) => {
  const ran = await $.process
    .run(['bash', `${$.plugin.root}/scripts/progress.sh`], { cwd: root })
    .catch((error: unknown) => ({ exitCode: -1, stdout: '', stderr: String(error) }))
  await update($, board, current =>
    ran.exitCode === 0
      ? { ...current, progress: parseProgress(ran.stdout), error: null }
      : { ...current, error: ran.stderr.trim() || `progress.sh exited ${ran.exitCode}` },
  )
}

const open = ($: EngineInterface) => $.ui.open({ id: PANE, title: TITLE })

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const started = await next(e)
    await $.command.register({
      name: 'atdd-progress',
      description: 'Show ATDD scenario progress (done / open) in a pane',
    })
    const root = await $.session.root()
    if (!(await isAtddProject($, root))) return started

    let seen = ''
    const poll = async () => {
      const now = await signature($, root)
      if (now === seen) return
      seen = now
      await refresh($, root)
    }
    await poll()
    $.clock.every(POLL_MS, () => void poll())
    // Opened unasked, the engine seats it only where there is room beside the chat.
    void open($)

    return started
  })

  on('command.run', { command: 'atdd-progress' }, async $ => {
    const root = await $.session.root()
    if (!(await isAtddProject($, root))) {
      return { text: 'No .atdd/ here: not an ATDD project (run /atdd:setup).' }
    }
    await refresh($, root)
    await open($)

    return { text: 'ATDD progress pane opened.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button } = $.ui.resolve(e)
    const { progress, error, isHidingDone } = await read($, board)
    const width = Math.max(10, (e.props.bodyColumns ?? 40) - 12)

    if (!progress) {
      return (
        <Box flexDirection="column">
          <Text dimColor>{error ?? 'No progress yet (needs docs/acceptance/*.md).'}</Text>
        </Box>
      )
    }

    const filled = progress.total === 0 ? 0 : Math.round((progress.done / progress.total) * width)

    return (
      <Box flexDirection="column">
        <Text weight="bold">
          Done {progress.done} of {progress.total}
        </Text>
        <Text>
          <Text color="success">{'█'.repeat(filled)}</Text>
          <Text dimColor>{'░'.repeat(width - filled)}</Text>
        </Text>
        {error && <Text color="error">{error}</Text>}
        <Button
          key="toggle"
          hotkey="h"
          onPress={() => update($, board, b => ({ ...b, isHidingDone: !b.isHidingDone }))}
        >
          {isHidingDone ? 'Show done (h)' : 'Hide done (h)'}
        </Button>
        {progress.capabilities.map(capability => {
          const done = capability.items.filter(i => i.isDone).length
          const shown = isHidingDone ? capability.items.filter(i => !i.isDone) : capability.items

          return (
            <Box flexDirection="column" marginTop={1}>
              <Text weight="bold" color={done === capability.items.length ? 'success' : undefined}>
                {capability.title} ({done}/{capability.items.length})
              </Text>
              {shown.map(item => (
                <Text color={item.isDone ? 'success' : undefined}>
                  {item.isDone ? '✓' : '○'} {item.id} {item.title}
                </Text>
              ))}
            </Box>
          )
        })}
      </Box>
    )
  })
}
