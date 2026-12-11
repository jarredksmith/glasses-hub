import {state} from 'rapp'

/** What the lab has found out so far: shown on the phone so it can be copied or screenshotted. */
const lines: string[] = []
export const report = state('Nothing yet. Pick a test on the glasses.')
/** The last thing a test found, shown on the glasses' menu page. */
export const last = state('Turn to choose a test, click to run it.')

export const GREEN = 0x44ff66
/** Crown keys on the iO: click, turn forward, turn back. */
export const KEY = {click: 13, forward: 39, back: 37} as const

export function note(text: string): void {
  const now = new Date()
  const stamp = [now.getHours(), now.getMinutes(), now.getSeconds()].map(n => String(n).padStart(2, '0')).join(':')
  lines.push(`${stamp} ${text}`)
  if (lines.length > 80) lines.splice(0, lines.length - 80)
  report.set(lines.slice().reverse().join('\n'))
  last.set(text)
}

export function reason(error: unknown): string {
  if (error && typeof error === 'object') {
    const e = error as {code?: unknown; message?: unknown}
    return [e.code, e.message].filter(part => typeof part === 'string' && part).join(': ') || String(error)
  }
  return String(error)
}

/** Pages on the glasses by name, filled in at start so the pages needn't import each other. */
export const pages: Record<string, () => Promise<void>> = {}
export function go(name: string): void { void pages[name]?.() }

/** Something the phone page should show or do for a test (the camera preview, a photo). */
export const phoneTask: {run?: (what: string) => void} = {}
