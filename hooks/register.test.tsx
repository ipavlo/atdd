import { expect, test } from 'claude-code/testing'

import { parseProgress } from './progress'

const OUTPUT = [
  '== docs/acceptance/shop.md',
  '',
  'C1. A shopper signs in',
  '  [x] R1.E1 Signed-in user is identified',
  '  [ ] R1.E2 No session, no data** ⚠ A5',
  '',
  'C2. A shopper buys',
  '  [ ] R2.E1 Cart total',
  '',
  'Done: 1 of 3 scenarios (2 open in acceptance/wip.txt)',
].join('\n')

const PANE = {
  plugin: 'atdd',
  component: 'Pane',
  requestId: 'atdd-progress',
  props: {
    title: 'ATDD progress',
    isFocused: false,
    bodyColumns: 52,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 40 },
    view: {},
  },
} as const

test('parses capabilities, scenarios and the done count', () => {
  const progress = parseProgress(OUTPUT)

  expect(progress.done).toBe(1)
  expect(progress.total).toBe(3)
  expect(progress.capabilities.map(c => c.title)).toEqual([
    'C1. A shopper signs in',
    'C2. A shopper buys',
  ])
  expect(progress.capabilities[0]?.items[1]).toEqual({
    id: 'R1.E2',
    title: 'No session, no data ⚠ A5',
    isDone: false,
  })
})

test('the pane shows progress and can hide done scenarios', async ($, on) => {
  let opened = 0
  on('command.register', () => ({ value: { command: 'atdd-progress' } }))
  on('ui.open', () => {
    opened++
    return { value: { isPlaced: true } }
  })
  on('session.root', () => ({ value: '/proj' }))
  on('fs.exists', (_, e) => ({ value: e.path !== '/proj/docs/acceptance' }))
  on('fs.stat', () => ({ value: { kind: 'file', size: 1, mtimeMs: 1, isLink: false } }))
  on('process.run', () => ({ value: { exitCode: 0, stdout: OUTPUT, stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('clock.every', () => ({ value: undefined }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/proj', surface: 'desktop', isInteractive: true })
  expect(opened).toBe(1)

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })

    expect((await ui.find({ type: 'Text', text: /^Done/ }))?.text).toBe('Done 1 of 3')
    expect(await ui.find({ type: 'Text', text: /R1\.E1/ })).toBeDefined()
    await ui.press({ key: 'toggle' })
    expect(await ui.find({ type: 'Text', text: /R1\.E1/ })).toBeUndefined()
    expect(await ui.find({ type: 'Text', text: /R2\.E1/ })).toBeDefined()
    await ui.press({ key: 'toggle' })
    await ui.unmount()
  }
})

test('outside an ATDD project no pane opens', async ($, on) => {
  let opened = 0
  on('command.register', () => ({ value: { command: 'atdd-progress' } }))
  on('ui.open', () => {
    opened++
    return { value: { isPlaced: true } }
  })
  on('session.root', () => ({ value: '/elsewhere' }))
  on('fs.exists', () => ({ value: false }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/elsewhere', surface: 'desktop', isInteractive: true })

  expect(opened).toBe(0)
})
