import {State, state, storage, timers} from 'rapp'

/** Crown keys as the glasses send them. Holding the crown leaves the app. */
export const KEY = {click: 13, forward: 39, back: 37} as const
export const GREEN = 0x44ff66

/** The four lanes, left to right as they sit on a kit, plus the kick, which is drawn as a bar right across. */
export const LANES = ['HH', 'SN', 'TOM', 'CYM'] as const
type Bar = {H?: string; S?: string; T?: string; C?: string; K?: string}
interface Pattern { name: string; steps: number; bars: Bar[] }

const ROCK: Bar = {H: 'x-x-x-x-x-x-x-x-', S: '----x-------x---', K: 'x-------x-------'}
/** Each bar is a row of steps per drum: x is a hit. Sixteen steps is a bar of sixteenths; twelve is a bar of triplets. */
export const PATTERNS: Pattern[] = [
  {name: 'Basic rock', steps: 16, bars: [ROCK]},
  {name: 'Rock, busier kick', steps: 16, bars: [{H: 'x-x-x-x-x-x-x-x-', S: '----x-------x---', K: 'x-------x-x-----'}]},
  {name: 'Four on the floor', steps: 16, bars: [{H: '--x---x---x---x-', S: '----x-------x---', K: 'x---x---x---x---'}]},
  {name: 'Half time', steps: 16, bars: [{H: 'x-x-x-x-x-x-x-x-', S: '--------x-------', K: 'x---------x-----'}]},
  {name: 'Sixteenths', steps: 16, bars: [{H: 'xxxxxxxxxxxxxxxx', S: '----x-------x---', K: 'x-------x-x-----'}]},
  {name: 'Shuffle', steps: 12, bars: [{H: 'x-xx-xx-xx-x', S: '---x-----x--', K: 'x-----x-----'}]},
  {name: 'Rock with a fill', steps: 16, bars: [
    {...ROCK, H: '--x-x-x-x-x-x-x-', C: 'x---------------'}, ROCK, ROCK,
    {H: 'x-x-x-x---------', S: '----x---x-x-----', T: '------------x-x-', K: 'x---------------'},
  ]},
]
const KEYS = ['H', 'S', 'T', 'C'] as const

/** What the drawing follows: the time, bumped on every tick. */
@State
class Clock { now = 0 }
export const clock = state(new Clock())

export const bpm = state(90)
export const pattern = state(0)
export const foot = state('')
export const playLabel = state('Start')
export const status = state('')
export const patternLabel = PATTERNS.map(each => state(each.name))

let playing = false
/** When step 0 reaches the line. While stopped, the first bar sits still, ready to read. */
let startAt = 0
let ticker: ReturnType<typeof timers.setInterval> | undefined
let lastFoot = ''

const beatMs = () => 60000 / bpm.get()
const stepMs = () => beatMs() * 4 / PATTERNS[pattern.get()].steps
/** How far ahead the notes can be seen: about a bar at quick tempos, less at slow ones so they aren't crowded. */
export const aheadMs = () => Math.min(2600, Math.max(1500, beatMs() * 4))

export interface View { notes: Array<{lane: number; t: number}>; kicks: number[]; lines: Array<{t: number; bar: boolean}>; lit: boolean[]; kickLit: boolean }

/** Everything to draw at this moment. `t` runs from 0 at the line to 1 at the far end. */
export function view(now: number): View {
  const which = PATTERNS[pattern.get()], step = stepMs(), ahead = aheadMs()
  const elapsed = playing ? now - startAt : 0
  const out: View = {notes: [], kicks: [], lines: [], lit: [false, false, false, false], kickLit: false}
  const first = Math.max(0, Math.floor((elapsed - 120) / step)), last = Math.ceil((elapsed + ahead) / step)
  const perBeat = which.steps / 4
  for (let at = first; at <= last; at++) {
    const due = at * step - elapsed, t = due / ahead
    const bar = which.bars[Math.floor(at / which.steps) % which.bars.length], col = at % which.steps
    const just = playing && due <= 0 && due > -120                      // passed the line a moment ago: light it up
    if (t >= 0 && t <= 1 && col % perBeat === 0) out.lines.push({t, bar: col === 0})
    KEYS.forEach((name, lane) => {
      if (bar[name]?.[col] !== 'x') return
      if (just) out.lit[lane] = true
      else if (t >= 0 && t <= 1) out.notes.push({lane, t})
    })
    if (bar.K?.[col] === 'x') { if (just) out.kickLit = true; else if (t >= 0 && t <= 1) out.kicks.push(t) }
  }
  return out
}

function say(): void {
  const name = PATTERNS[pattern.get()].name, tempo = `${bpm.get()} BPM`
  let words: string
  if (!playing) words = `${name} · ${tempo} · click: start · turn: pattern`
  else {
    const lead = startAt - Date.now()
    words = lead > 0 ? `${name} · ${tempo} · starts in ${Math.ceil(lead / beatMs())}` : `${name} · ${tempo} · turn: tempo · click: stop`
  }
  if (words !== lastFoot) { lastFoot = words; foot.set(words) }
  status.set(`${playing ? 'Playing' : 'Stopped'} · ${name} · ${tempo}`)
  playLabel.set(playing ? 'Stop' : 'Start')
  PATTERNS.forEach((each, at) => { const label = at === pattern.get() ? `> ${each.name}` : each.name; if (patternLabel[at].get() !== label) patternLabel[at].set(label) })
}

function tick(): void { clock.update(draft => { draft.now = Date.now() }); if (playing) say() }

export function play(): void {
  if (playing) return
  playing = true
  startAt = Date.now() + beatMs() * 4                                   // a bar to get ready
  if (ticker === undefined) ticker = timers.setInterval(tick, 33)
  say(); tick()
}

export function stop(): void {
  playing = false
  if (ticker !== undefined) timers.clearInterval(ticker)
  ticker = undefined
  say()
  clock.update(draft => { draft.now = Date.now() })
}

export function toggle(): void { if (playing) stop(); else play() }

export function setPattern(at: number): void {
  const count = PATTERNS.length
  pattern.set(((Math.round(at) % count) + count) % count)
  void storage.set('pattern', pattern.get())
  if (playing) startAt = Date.now() + beatMs() * 4                      // a new pattern gets a new lead-in
  say()
  clock.update(draft => { draft.now = Date.now() })
}

let tempoNow = 90
/** Changing tempo mid-groove keeps your place: the note at the line stays at the line. */
function applyTempo(value: number): void {
  const picked = Math.min(180, Math.max(50, Math.round(value)))
  if (picked !== value) { bpm.set(picked); return }
  if (playing && picked !== tempoNow) {
    const now = Date.now()
    startAt = now - (now - startAt) * (tempoNow / picked)
  }
  tempoNow = picked
  void storage.set('bpm', picked)
  say()
  clock.update(draft => { draft.now = Date.now() })
}

/** A key from the crown. */
export function key(code: number, repeat: boolean): void {
  if (code === KEY.click) { if (!repeat) toggle(); return }
  if (code !== KEY.forward && code !== KEY.back) return
  const by = code === KEY.forward ? 1 : -1
  if (playing) bpm.set(Math.min(180, Math.max(50, bpm.get() + by * 4)))
  else setPattern(pattern.get() + by)
}

export async function start(): Promise<void> {
  const [savedBpm, savedPattern] = await Promise.all(['bpm', 'pattern'].map(name => storage.get(name).catch(() => null)))
  if (typeof savedBpm === 'number') { tempoNow = Math.min(180, Math.max(50, Math.round(savedBpm))); bpm.set(tempoNow) }
  if (typeof savedPattern === 'number' && savedPattern >= 0 && savedPattern < PATTERNS.length) pattern.set(Math.round(savedPattern))
  bpm.subscribe(applyTempo)
  say()
}
