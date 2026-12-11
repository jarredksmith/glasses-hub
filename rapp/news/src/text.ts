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

const NAMED: Record<string, string> = {amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', mdash: '-', ndash: '-', hellip: '...', rsquo: "'", lsquo: "'", rdquo: '"', ldquo: '"'}

function decode(text: string): string {
  return text.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (whole, name: string) => {
    if (name[0] === '#') {
      const code = name[1] === 'x' || name[1] === 'X' ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10)
      return Number.isFinite(code) && code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : ''
    }
    return NAMED[name.toLowerCase()] ?? whole
  })
}

/** Feed text made plain: no markup, and only characters the glasses' font is known to have. */
export function plain(raw: string): string {
  let text = raw.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1')
  // tags first with their quoted attributes respected (feeds do put a "<" inside one), then anything left over
  text = decode(text).replace(/<\/?[a-zA-Z][^\s>]*(?:\s+[^\s=>]+(?:=(?:"[^"]*"|'[^']*'|[^\s>]*))?)*\s*\/?>/g, ' ').replace(/<[^>]*>/g, ' ')
  text = decode(text)
  return text.replace(/[‘’‚′]/g, "'").replace(/[“”„″]/g, '"').replace(/[‐-―−]/g, '-')
    .replace(/…/g, '...').replace(/[  -​ ﻿]/g, ' ').replace(/\s+/g, ' ').trim()
}

export interface Story { title: string; summary: string; link: string; at: number; image: string }

/** Pulls the stories out of an RSS or Atom feed. Feeds in the wild aren't always strict, so this doesn't insist. */
export function stories(xml: string, most = 25): Story[] {
  const out: Story[] = []
  const blocks = xml.match(/<(item|entry)[\s>][\s\S]*?<\/\1>/g) ?? []
  for (const block of blocks) {
    const field = (name: string): string => {
      const found = block.match(new RegExp(`<${name}(?:\\s[^>]*)?>([\\s\\S]*?)</${name}>`, 'i'))
      return found ? found[1] : ''
    }
    const title = plain(field('title'))
    if (title === '') continue
    let summary = plain(field('description') || field('summary') || field('content'))
    if (summary === title) summary = ''
    let link = plain(field('link'))
    if (link === '') { const href = block.match(/<link[^>]*href=["']([^"']+)["']/i); if (href) link = href[1] }
    const when = Date.parse(plain(field('pubDate') || field('published') || field('updated')))
    out.push({title, summary, link, at: Number.isFinite(when) ? when : 0, image: picture(block)})
    if (out.length >= most) break
  }
  return out
}

/** "5 min ago", "3 h ago", "2 d ago". */
export function age(at: number, now: number): string {
  if (!at) return ''
  const minutes = Math.max(0, Math.round((now - at) / 60000))
  if (minutes < 1) return 'just now'
  if (minutes < 60) return `${minutes} min ago`
  if (minutes < 60 * 36) return `${Math.round(minutes / 60)} h ago`
  return `${Math.round(minutes / 1440)} d ago`
}

/** Where pictures may come from: a mini-app can only reach hosts named in its manifest. */
const PICTURE_HOSTS = ['npr.brightspotcdn.com', 'ichef.bbci.co.uk']

/** A story's picture, if the feed names one on a host the app may reach. */
function picture(block: string): string {
  const open = decode(block.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1'))
  const tag = /<(?:media:thumbnail|media:content|enclosure|img)\b[^>]*?\b(?:url|src)=["']([^"']+)["']/gi
  for (let found = tag.exec(open); found !== null; found = tag.exec(open)) {
    const url = decode(found[1])
    if (PICTURE_HOSTS.some(host => url.startsWith(`https://${host}/`))) return url
  }
  return ''
}

const NOT_STORY = /hide caption|toggle caption|enlarge this image|^copyright|all rights reserved|^listen|^sponsor message|sign up for|^related:|^follow /i

function paragraphs(region: string): string[] {
  const out: string[] = []
  const tag = /<p[\s>][\s\S]*?<\/p>/gi
  for (let found = tag.exec(region); found !== null; found = tag.exec(region)) {
    const text = plain(found[0])
    if (NOT_STORY.test(text)) continue
    if (text.length >= 40 || (text.length >= 15 && /[.!?"']$/.test(text))) out.push(text)
  }
  return out
}

const enough = (found: string[]) => found.length >= 3 && found.join(' ').length >= 500

/** The paragraphs of an article page, or none if the page doesn't look like an article we can read. */
export function article(html: string): string[] {
  const clean = html.replace(/<(script|style|noscript|figure|figcaption|nav|header|footer|aside|form|button)\b[\s\S]*?<\/\1>/gi, ' ')
  // the likeliest places first, then anything on the page that reads like a paragraph
  const places = [
    clean.match(/<div[^>]*class="[^"]*paragraphs-container[^"]*"[^>]*>([\s\S]*?)<\/div>/i)?.[1],
    clean.match(/<div[^>]*id="storytext"[^>]*>[\s\S]*/i)?.[0],
    clean.match(/<article[\s>][\s\S]*<\/article>/i)?.[0],
    clean.match(/<main[\s>][\s\S]*<\/main>/i)?.[0],
    clean,
  ]
  for (const place of places) {
    if (!place) continue
    const found = paragraphs(place)
    if (enough(found)) return found
  }
  return []
}
