import {state} from 'rapp'

/** What the lab has found out so far: shown on the phone so it can be copied or screenshotted. */
const lines: string[] = []
export const report = state('Nothing yet. Use the buttons on the glasses.')

export function note(text: string): void {
  const now = new Date()
  const stamp = [now.getHours(), now.getMinutes(), now.getSeconds()].map(n => String(n).padStart(2, '0')).join(':')
  lines.push(`${stamp} ${text}`)
  if (lines.length > 40) lines.splice(0, lines.length - 40)
  report.set(lines.slice().reverse().join('\n'))
}

export function reason(error: unknown): string {
  if (error && typeof error === 'object') {
    const e = error as {code?: unknown; message?: unknown}
    return [e.code, e.message].filter(part => typeof part === 'string' && part).join(': ') || String(error)
  }
  return String(error)
}

/** Ways to change the page on the glasses, filled in at start so the pages needn't import each other. */
export const scenes: {main?: () => Promise<void>; keyTest?: () => Promise<void>} = {}
