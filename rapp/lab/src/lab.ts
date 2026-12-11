import {state, storage} from 'rapp'

/** What the lab has found out so far: shown on the phone so it can be copied or screenshotted. */
const lines: string[] = []
export const report = state('Nothing yet. Pick a test on the glasses.')
/** The last thing a test found, shown on the glasses' menu page. */
export const last = state('Turn to choose, click to run.')
/** Which screen of the test menu is showing. */
export const menu = {screen: 0}

export const GREEN = 0x44ff66
/** Crown keys on the iO: click, turn forward, turn back. */
export const KEY = {click: 13, forward: 39, back: 37} as const

function publish(): void { report.set(lines.slice().reverse().join('\n')) }

export function note(text: string): void {
  const now = new Date()
  const stamp = [now.getHours(), now.getMinutes(), now.getSeconds()].map(n => String(n).padStart(2, '0')).join(':')
  lines.push(`${stamp} ${text}`)
  if (lines.length > 80) lines.splice(0, lines.length - 80)
  publish()
  last.set(text)
  void storage.set('log', lines).catch(() => {})
}

/** Notes something and waits until it is safely stored, for use just before a step that might crash the app. */
export async function noteFirst(text: string): Promise<void> {
  note(text)
  await storage.set('log', lines).catch(() => {})
}

/** Brings back the log from before a crash or restart. */
export async function restoreLog(): Promise<void> {
  const saved = await storage.get('log').catch(() => null)
  if (Array.isArray(saved)) {
    lines.splice(0, lines.length, ...saved.filter((each): each is string => typeof each === 'string').slice(-70))
    if (lines.length > 0) lines.push('---- app started again ----')
    publish()
  }
}

export function clearLog(): void {
  lines.length = 0
  publish()
  report.set('Cleared. Pick a test on the glasses.')
  void storage.remove('log').catch(() => {})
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
