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

export function widthOf(text: string): number { let total = 0; for (const ch of text) total += span(ch); return total }

/** Breaks text into lines that fit one row each. `room` is the row's width in units of the text size. */
export function wrap(text: string, room: number): string[] {
  const out: string[] = []
  let line = ''
  for (let word of text.trim().split(/\s+/).filter(each => each !== '')) {
    while (widthOf(word) > room) {                                      // a word too long for a row is cut up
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
  return out
}

/** Cuts one line to fit, ending in dots if anything was lost. */
export function fit(text: string, room: number): string {
  if (widthOf(text) <= room) return text
  let out = ''
  for (const ch of text) { if (widthOf(out + ch) > room - 0.9) break; out += ch }
  return `${out.trimEnd()}...`
}
