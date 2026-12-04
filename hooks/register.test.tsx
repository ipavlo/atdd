import { expect, test } from 'claude-code/testing'

import { parseProgress } from './progress'

const OUTPUT = [
  '== docs/acceptance/shop.md  approved 2026-12-04 by po  1/4',
  '',
  'C1. A shopper signs in',
  '  [x] AC1.E1 Signed-in user is identified',
  '  [~] AC1.E2 No session, no data',
  '',
  'C2. A shopper buys',
  '  [ ] AC2.E1 Cart total (assumes open A5)',
  '  [!] AC2.E2 Receipt',
  '',
  '== docs/acceptance/old.md  auto-approved 2026-12-04 (unreviewed)  2/2',
  '',
  'Done: 3 of 6 · active: AC1.E2 · open: 1 · no test: 1 · open assumptions: 1 · unapproved analyses: 1',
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

test('parses states, collapsed analyses and the footer', () => {
  const progress = parseProgress(OUTPUT)

  expect(progress).toMatchObject({
    done: 3,
    total: 6,
    active: ['AC1.E2'],
    open: 1,
    noTest: 1,
    openAssumptions: 1,
    unapproved: 1,
  })
  expect(progress.analyses.map(a => [a.file, a.done, a.total, a.capabilities.length])).toEqual([
    ['docs/acceptance/shop.md', 1, 4, 2],
    ['docs/acceptance/old.md', 2, 2, 0],
  ])
  expect(progress.analyses[1]?.status).toBe('auto-approved 2026-12-04 (unreviewed)')
  expect(progress.analyses[0]?.capabilities[1]?.items).toEqual([
    { id: 'AC2.E1', title: 'Cart total', state: 'open', assumesOpen: 'A5' },
    { id: 'AC2.E2', title: 'Receipt', state: 'noTest' },
  ])
})

test('parses exempt and not automated examples', () => {
  const progress = parseProgress(
    ['== a.md  draft  0/2', '', 'C1. X', '  [-] R1.E1 Web only (exempt: cli)', '  [n] R1.E2 Manual', ''].join('\r\n'),
  )
  const [first, second] = progress.analyses[0]?.capabilities[0]?.items ?? []

  expect(first).toEqual({ id: 'R1.E1', title: 'Web only', state: 'exempt', channel: 'cli' })
  expect(second?.state).toBe('notAutomated')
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

    expect((await ui.find({ type: 'Text', text: /^Done/ }))?.text).toBe('Done 3 of 6')
    expect(await ui.find({ type: 'Text', text: /^▶ AC1\.E2/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /AC1\.E1/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /old\.md/ })).toBeDefined()
    await ui.press({ key: 'toggle' })
    expect(await ui.find({ type: 'Text', text: /AC1\.E1/ })).toBeUndefined()
    expect(await ui.find({ type: 'Text', text: /old\.md/ })).toBeUndefined()
    expect(await ui.find({ type: 'Text', text: /AC2\.E1/ })).toBeDefined()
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
