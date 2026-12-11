import {state, storage, timers} from 'rapp'

/** Crown keys as the glasses send them: a click, a turn forward and a turn back. Holding the crown leaves the app. */
export const KEY = {click: 13, forward: 39, back: 37} as const

/** RayNeo's sizes for Latin text on these glasses: 20, 24 and 28, never under 18; four to six lines a screen. */
export const SIZES = [
  {name: 'Small', font: 20},
  {name: 'Medium', font: 24},
  {name: 'Large', font: 28},
] as const

export const GREEN = 0x44ff66
/** The lit area inside the safe margins: 16 at the sides, 8 top and bottom, on a 540 by 220 screen. */
export const AREA = {width: 508, height: 204}
export const ROWS = 6
const HINT = 'Type or paste your script in the Reader page on your phone.'

// ---- what the two pages share
export const script = state('')
export const size = state(1)
export const font = state<number>(SIZES[1].font)
export const pitch = state<number>(31)
/** 1 to 10. */
export const speed = state(5)
export const status = state('Ready')
export const playLabel = state('Start')
export const rowText = Array.from({length: ROWS}, () => state(''))
export const rowOpacity = Array.from({length: ROWS}, () => state(0.4))
export const rowHeight = Array.from({length: ROWS}, () => state(31))

type Mode = 'menu' | 'playing' | 'hidden'
const MENU = ['Start', 'Top', 'Hide'] as const
let mode: Mode = 'menu'
let choice = 0
let lines: string[] = []
/** The line being read. It sits on the second row, with one line of what came before above it. */
let current = 0
let shownRows = ROWS
let ticker: ReturnType<typeof timers.setInterval> | undefined
let saveLater: ReturnType<typeof timers.setTimeout> | undefined

// ---- fitting words to the lens

/** Roughly how wide a character is, in units of the text size, for the glasses' narrow font. */
function span(ch: string): number {
  const code = ch.codePointAt(0) ?? 0
  if (code >= 0x1100 && (code <= 0x115f || (code >= 0x2e80 && code <= 0xa4cf) || (code >= 0xac00 && code <= 0xd7a3) ||
      (code >= 0xf900 && code <= 0xfaff) || (code >= 0xfe30 && code <= 0xfe4f) || (code >= 0xff00 && code <= 0xff60))) return 1.0
  if (ch === ' ') return 0.26
  if ('iIl.,;:\'|!jt'.includes(ch)) return 0.3
  if ('mwMW@%'.includes(ch)) return 0.8
  if (ch >= 'A' && ch <= 'Z') return 0.62
  return 0.5
}

function widthOf(text: string): number { let total = 0; for (const ch of text) total += span(ch); return total }

/** Breaks the script into lines that fit one row each. A blank line in the script stays as a pause. */
export function wrap(text: string, room: number): string[] {
  const out: string[] = []
  for (const paragraph of text.replace(/\r\n?/g, '\n').split('\n')) {
    const words = paragraph.trim().split(/\s+/).filter(word => word !== '')
    if (words.length === 0) { if (out.length > 0 && out[out.length - 1] !== '') out.push(''); continue }
    let line = ''
    for (let word of words) {
      // a word too long for a row by itself is cut into pieces
      while (widthOf(word) > room) {
        let piece = ''
        for (const ch of word) { if (widthOf(piece + ch) > room) break; piece += ch }
        if (line !== '') { out.push(line); line = '' }
        out.push(piece)
        word = word.slice(piece.length)
      }
      if (word === '') continue
      const joined = line === '' ? word : `${line} ${word}`
      if (widthOf(joined) <= room) line = joined
      else { out.push(line); line = word }
    }
    if (line !== '') out.push(line)
  }
  while (out.length > 0 && out[out.length - 1] === '') out.pop()
  return out
}

function relayout(keepPlace: boolean): void {
  const size = font.get()
  const step = Math.round(size * 1.3)
  pitch.set(step)
  shownRows = Math.min(ROWS, Math.max(4, Math.floor(AREA.height / step)))
  const before = lines.length > 1 ? current / (lines.length - 1) : 0
  lines = wrap(script.get(), AREA.width * 0.94 / size)
  current = keepPlace && lines.length > 1 ? Math.round(before * (lines.length - 1)) : 0
  rowHeight.forEach((height, row) => height.set(row < shownRows ? step : 0))
  draw()
}

// ---- drawing

function menuLine(): string {
  const first = current > 0 && current < lines.length - 1 ? 'Resume' : 'Start'
  return [first, MENU[1], MENU[2]].map((name, at) => at === choice ? `[ ${name} ]` : `  ${name}  `).join(' ')
}

function draw(): void {
  const empty = lines.length === 0
  for (let row = 0; row < ROWS; row++) {
    let text = '', opacity = 0.4
    if (row < shownRows && mode !== 'hidden') {
      const menuRow = shownRows - 1
      if (mode === 'menu' && row === menuRow) { text = menuLine(); opacity = 1 }
      else if (empty) { const hint = wrap(HINT, AREA.width * 0.94 / font.get()); if (row >= 1 && row - 1 < hint.length) { text = hint[row - 1]; opacity = 1 } }
      else {
        const at = current - 1 + row
        if (at >= 0 && at < lines.length) text = lines[at]
        if (row === 1) opacity = 1                                   // the line to read is the bright one
      }
    }
    if (rowText[row].get() !== text) rowText[row].set(text)
    if (rowOpacity[row].get() !== opacity) rowOpacity[row].set(opacity)
  }
  const where = empty ? 'No script yet' : `Line ${Math.min(current + 1, lines.length)} of ${lines.length}`
  status.set(`${mode === 'playing' ? 'Scrolling' : mode === 'hidden' ? 'Hidden on the glasses' : 'Paused'} · ${where} · speed ${speed.get()}`)
  playLabel.set(mode === 'playing' ? 'Pause' : 'Start')
}

// ---- moving through the script

function stopTicker(): void {
  if (ticker !== undefined) timers.clearInterval(ticker)
  ticker = undefined
}

export function pause(): void {
  stopTicker()
  mode = 'menu'; choice = 0
  draw()
}

export function play(): void {
  if (lines.length === 0) return
  if (current >= lines.length - 1) current = 0                      // at the end: go round again
  stopTicker()
  mode = 'playing'
  // about 150 words a minute at the middle setting
  const linesPerMinute = 6 + speed.get() * 3
  ticker = timers.setInterval(() => {
    if (current >= lines.length - 1) { pause(); return }
    current += 1
    draw()
  }, Math.round(60000 / linesPerMinute))
  draw()
}

export function toggle(): void { if (mode === 'playing') pause(); else play() }

export function toTop(): void {
  current = 0
  if (mode === 'hidden') mode = 'menu'
  draw()
}

function nudge(by: number): void {
  if (lines.length === 0) return
  current = Math.min(lines.length - 1, Math.max(0, current + by))   // stops at each end, no wrapping round
  draw()
}

/** A key from the crown. Anything that isn't one of the three known keys does nothing. */
export function key(code: number, repeat: boolean): void {
  if (code !== KEY.click && code !== KEY.forward && code !== KEY.back) return
  if (mode === 'hidden') { if (code === KEY.click && !repeat) pause(); return }
  if (mode === 'playing') {
    if (code === KEY.click) { if (!repeat) pause() }
    else nudge(code === KEY.forward ? 1 : -1)
    return
  }
  if (code === KEY.forward) { choice = Math.min(MENU.length - 1, choice + 1); draw() }
  else if (code === KEY.back) { choice = Math.max(0, choice - 1); draw() }
  else if (!repeat) {
    if (choice === 0) play()
    else if (choice === 1) { current = 0; choice = 0; draw() }
    else { stopTicker(); mode = 'hidden'; draw() }
  }
}

// ---- settings

export function setSize(index: number): void {
  const picked = Math.min(SIZES.length - 1, Math.max(0, Math.round(index)))
  size.set(picked)
  font.set(SIZES[picked].font)
  void storage.set('size', picked)
  relayout(true)
}

function applySpeed(value: number): void {
  const picked = Math.min(10, Math.max(1, Math.round(value)))
  if (picked !== value) { speed.set(picked); return }
  void storage.set('speed', picked)
  if (mode === 'playing') play(); else draw()                       // a running clock takes the new pace at once
}

/** Brings back the last script and settings, then keeps them saved as they change. */
export async function restore(): Promise<void> {
  const [text, savedSize, savedSpeed] = await Promise.all([storage.get('script'), storage.get('size'), storage.get('speed')])
  if (typeof text === 'string') script.set(text)
  if (typeof savedSpeed === 'number') speed.set(Math.min(10, Math.max(1, Math.round(savedSpeed))))
  const picked = typeof savedSize === 'number' ? Math.min(SIZES.length - 1, Math.max(0, Math.round(savedSize))) : 1
  size.set(picked)
  font.set(SIZES[picked].font)
  relayout(false)
  script.subscribe(text => {
    if (text.trim() === '' && mode === 'playing') pause()
    relayout(true)
    if (saveLater !== undefined) timers.clearTimeout(saveLater)
    saveLater = timers.setTimeout(() => { void storage.set('script', text) }, 800)        // not on every keystroke
  })
  speed.subscribe(applySpeed)
}
