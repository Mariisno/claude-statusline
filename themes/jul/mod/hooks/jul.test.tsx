import { expect, test } from 'claude-code/testing'

const view = {}
const scroll = { offset: 0, bodyRows: 20 }

const band = {
  plugin: 'jul',
  component: 'AbovePrompt',
  requestId: 'site:above-prompt',
  surface: 'terminal',
  props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 15, bodyColumns: 176, scroll, view },
} as const

const at = (iso: string) => ({ value: Date.parse(iso) })

for (const [iso, text] of [
  ['2026-12-22T12:00:00Z', '2 dager til julaften'],
  ['2026-12-23T12:00:00Z', 'God lille julaften!'],
  ['2026-12-24T12:00:00Z', 'God jul!'],
  ['2026-12-31T12:00:00Z', 'Godt nyttår!'],
  ['2027-01-06T12:00:00Z', 'Godt nytt år!'],
] as const) {
  test(`nissen sier «${text}» ${iso.slice(0, 10)}`, async ($, on) => {
    on('clock.now', () => at(iso))
    const ui = await $.ui.mount(band)
    expect((await ui.find({ type: 'Text', text }))?.text).toBe(text)
    await ui.unmount()
  })
}

for (const [bodyColumns, isShort] of [[176, false], [120, false], [119, true], [85, true]] as const) {
  test(`${bodyColumns} kolonner: ${isShort ? 'én rad' : 'nisse og grantre'}`, async ($, on) => {
    on('clock.now', () => at('2026-12-22T12:00:00Z'))
    on('env.get', () => ({ value: undefined }))
    const ui = await $.ui.mount({ ...band, props: { ...band.props, bodyColumns } })
    expect((await ui.find({ type: 'Text', text: '2 dager til julaften' }))?.text).toBe('2 dager til julaften')
    expect((await ui.find({ type: 'Text', text: '/jul slår av og på' })) === undefined).toBe(isShort)
    await ui.unmount()
  })
}

for (const [bodyColumns, isShown] of [[85, false], [176, true]] as const) {
  test(`i tmux, ${bodyColumns} kolonner: ${isShown ? 'nissen står der' : 'ingen egen rad'}`, async ($, on) => {
    on('clock.now', () => at('2026-12-22T12:00:00Z'))
    on('env.get', ($, e) => ({ value: e.name === 'TMUX' ? '/tmp/tmux' : undefined }))
    on('ui.render', ($, e) => {
      const { Text } = $.ui.resolve(e)
      return <Text>engine</Text>
    })
    const ui = await $.ui.mount({ ...band, props: { ...band.props, bodyColumns } })
    expect((await ui.find({ type: 'Text', text: '2 dager til julaften' })) !== undefined).toBe(isShown)
    await ui.unmount()
  })
}

test('etter 6. januar er jula borte', async ($, on) => {
  on('clock.now', () => at('2027-01-07T12:00:00Z'))
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>engine</Text>
  })
  const ui = await $.ui.mount(band)
  expect((await ui.find({ type: 'Text' }))?.text).toBe('engine')
  await ui.unmount()
})

test('snøen tegnes i hele vinduet', async ($, on) => {
  on('clock.now', () => at('2026-12-22T12:00:00Z'))
  const ui = await $.ui.mount({
    plugin: 'jul',
    component: 'Underlay',
    requestId: 'site:underlay',
    surface: 'terminal',
    props: { columns: 90, rows: 41, isWorking: false, view },
  })
  expect(await ui.find({ type: 'Raster' })).toBeDefined()
  await ui.unmount()
})

const OFF = '/hjem/.claude/jul-av'
const TMUX = '/hjem/.claude/scripts/jul-tmux.sh'

for (const [name, iso, startsOff, hasScript, isOffAfter, runs] of [
  ['av slår av alt', '2026-12-22T12:00:00Z', false, true, true, [[TMUX, '--av']]],
  ['på slår på alt', '2026-12-22T12:00:00Z', true, true, false, [[TMUX]]],
  ['uten tmux-skript kjøres ingenting', '2026-12-22T12:00:00Z', false, false, true, []],
  ['etter jul slås ikke tmux-linja på', '2027-01-07T12:00:00Z', true, true, false, []],
] as const) {
  test(`/jul: ${name}`, async ($, on) => {
    const files = new Set<string>([...(startsOff ? [OFF] : []), ...(hasScript ? [TMUX] : [])])
    const ran: (readonly string[])[] = []
    on('clock.now', () => at(iso))
    on('env.get', () => ({ value: '/hjem' }))
    on('fs.exists', ($, e) => ({ value: files.has(e.path) }))
    on('fs.write', ($, e) => {
      files.add(e.path)
      return { value: undefined }
    })
    on('fs.remove', ($, e) => {
      files.delete(e.path)
      return { value: undefined }
    })
    on('process.run', ($, e) => {
      ran.push(e.argv)
      return { value: { exitCode: 0, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }
    })
    await $.command.run({ command: 'jul', args: '', origin: { kind: 'composer' }, presentation: { isFullscreen: true, columns: 80 } })
    expect(files.has(OFF)).toBe(isOffAfter)
    expect(ran).toEqual(runs)
  })
}
