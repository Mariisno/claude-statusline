import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'
import type { IsOn } from '../types'

const isOn = atom({ plugin: 'jul', key: 'isOn' } as const, true as IsOn)

const DEFAULT = 0x01000000
const FLAKES = ['·', '•', '*', '❅', '❆'].map(c => c.codePointAt(0) as number)
const COLORS = [0x5f7fa3, 0x7f9fc4, 0xa9c4e2, 0xd6e6f7]
const TICK = 300
const CELLS_PER_FLAKE = 85
const NARROW = 120 // smalere enn dette: to økter ved siden av hverandre
const TICKS_PER_SYNC = 17 // ca. 5 sekunder

type Flake = { x: number; y: number; speed: number; sway: number; glyph: number; color: number }

const pick = (list: readonly number[]) => list[Math.floor(Math.random() * list.length)] as number

const newFlake = (columns: number, y: number): Flake => ({
  x: Math.random() * columns,
  y,
  speed: 0.15 + Math.random() * 0.35,
  sway: Math.random() * 6.28,
  glyph: pick(FLAKES),
  color: pick(COLORS),
})

// Norsk vintertid er UTC+1.
const greeting = (now: number): string | null => {
  const d = new Date(now + 3_600_000)
  const day = d.getUTCDate()
  const month = d.getUTCMonth() + 1

  if (month === 12 && day < 23) return `${24 - day} dager til julaften`
  if (month === 12 && day === 23) return 'God lille julaften!'
  if (month === 12 && day < 27) return 'God jul!'
  if (month === 12 && day < 31) return 'God romjul!'
  if (month === 12) return 'Godt nyttår!'
  if (month === 1 && day <= 6) return 'Godt nytt år!'

  return null // jula er over
}

// Fila ~/.claude/jul-av er bryteren alle deler: finnes den, er jula av,
// også i andre økter og i en statuslinje som ser etter den.
const paths = async ($: EngineInterface) => {
  const home = await $.env.get('HOME')
  return home ? { off: `${home}/.claude/jul-av`, tmux: `${home}/.claude/scripts/jul-tmux.sh` } : null
}

const sync = async ($: EngineInterface) => {
  const p = await paths($)
  if (!p) return
  const now = !(await $.fs.exists(p.off))
  if (now !== (await read($, isOn))) await update($, isOn, () => now)
}

export const register: Register = on => {
  let columns = 0
  let rows = 0
  let flakes: Flake[] = []
  let ticks = 0

  const resize = (c: number, r: number) => {
    if (c === columns && r === rows) return
    columns = c
    rows = r
    flakes = Array.from({ length: Math.round((c * r) / (c < NARROW ? CELLS_PER_FLAKE * 2 : CELLS_PER_FLAKE)) }, () => newFlake(c, Math.random() * r))
  }

  const frame = (): string => {
    const words = new Uint32Array(columns * rows * 3)
    for (let i = 0; i < words.length; i += 3) {
      words[i] = 32
      words[i + 1] = DEFAULT
      words[i + 2] = DEFAULT
    }
    for (const f of flakes) {
      const x = Math.floor(f.x + Math.sin(f.sway) * 1.2)
      const y = Math.floor(f.y)
      if (x < 0 || x >= columns || y < 0 || y >= rows) continue
      const at = (y * columns + x) * 3
      words[at] = f.glyph
      words[at + 1] = f.color
    }
    return (new Uint8Array(words.buffer) as unknown as { toBase64(): string }).toBase64()
  }

  const fall = () => {
    flakes = flakes.map(f =>
      f.y + f.speed >= rows ? newFlake(columns, 0) : { ...f, y: f.y + f.speed, sway: f.sway + 0.12 },
    )
  }

  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'jul', description: 'Slå snøen og nissen av eller på' })
    await sync($).catch(() => undefined)
    $.clock.every(TICK, async () => {
      ticks += 1
      if (ticks % TICKS_PER_SYNC === 0) await sync($).catch(() => undefined)
      if (columns === 0 || !(await read($, isOn))) return
      fall()
      await $.ui.blit({ requestId: 'site:underlay', key: 'snow', cells: frame(), columns, rows })
    })

    return next(e)
  })

  on('command.run', { command: 'jul' }, async $ => {
    const p = await paths($)
    const now = p ? await $.fs.exists(p.off) : !(await read($, isOn))
    if (p && now) await $.fs.remove(p.off)
    if (p && !now) await $.fs.write(p.off, '')
    await update($, isOn, () => now)

    // Valgfri tmux-linje: skriptet kjøres bare der det finnes, og slås ikke på etter jul.
    const isSeason = greeting(await $.clock.now()) !== null
    if (p && (!now || isSeason) && (await $.fs.exists(p.tmux))) {
      const ran = await $.process.run(now ? [p.tmux] : [p.tmux, '--av']).catch(() => null)
      if (ran?.exitCode !== 0) return { text: `Jula er ${now ? 'på' : 'av'}, men tmux-linja svarte ikke.` }
    }

    return { text: now ? 'Jula er på 🎅' : 'Jula er av. Skriv /jul for å få den tilbake.' }
  })

  on('ui.render', { component: 'Underlay' }, async ($, e, next) => {
    if (e.surface !== 'terminal' || !(await read($, isOn)) || greeting(await $.clock.now()) === null) return next(e)
    const c = Math.min(e.props.columns, 512)
    const r = Math.min(e.props.rows, 256)
    resize(c, r)
    const { Raster } = $.ui.resolve(e)

    return <Raster key="snow" columns={c} rows={r} cells={frame()} />
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const text = greeting(await $.clock.now())
    if (e.surface !== 'terminal' || e.props.hasSurvey || e.props.maxRows < 5 || text === null || !(await read($, isOn))) {
      return next(e)
    }
    const { Box, Text } = $.ui.resolve(e)

    // Smalt vindu: én rolig rad i stedet for tre. I tmux står nedtellingen alt i linja nederst.
    if (e.props.bodyColumns < NARROW) {
      if (await $.env.get('TMUX').catch(() => undefined)) return next(e)
      return (
        <Box flexDirection="row" gap={1}>
          <Text>🎅</Text>
          <Text dimColor>{text}</Text>
        </Box>
      )
    }

    return (
      <Box flexDirection="row" gap={2}>
        <Box flexDirection="column">
          <Text color="#3fa34d">{'   ▲   '}</Text>
          <Text color="#3fa34d">{'  ▲▲▲  '}</Text>
          <Text color="#3fa34d">{' ▲▲▲▲▲ '}</Text>
        </Box>
        <Box flexDirection="column">
          <Text color="#e5484d">{'  ▟▙   '}</Text>
          <Text color="#ffd9b8">{' (••)  '}</Text>
          <Text color="#f5f5f5">{' ▝██▘  '}</Text>
        </Box>
        <Box flexDirection="column">
          <Text> </Text>
          <Text color="#e5484d" bold>{text}</Text>
          <Text dimColor>/jul slår av og på</Text>
        </Box>
      </Box>
    )
  })
}
