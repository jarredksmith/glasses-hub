import {state, storage, timers} from 'rapp'
import {age, article, fit, stories, widthOf, wrap, type Story} from './text'

/** Crown keys as the glasses send them. Holding the crown leaves the app. */
export const KEY = {click: 13, forward: 39, back: 37} as const
export const GREEN = 0x44ff66
/** A dim green as a colour of its own, for tracks and rules. */
export const FAINT = 0x14522a
export const BLACK = 0x000000
export const ROWS = 6
/** The lit area inside the safe margins on the 540 by 220 screen. */
export const AREA = {width: 508, height: 204}
export const PICTURE = {width: 112, height: 84, gap: 12}

export const SOURCES = [
  {id: 'npr', name: 'NPR News', url: 'https://feeds.npr.org/1001/rss.xml'},
  {id: 'npr-world', name: 'NPR World', url: 'https://feeds.npr.org/1004/rss.xml'},
  {id: 'npr-business', name: 'NPR Business', url: 'https://feeds.npr.org/1006/rss.xml'},
  {id: 'npr-tech', name: 'NPR Technology', url: 'https://feeds.npr.org/1019/rss.xml'},
  {id: 'bbc', name: 'BBC News', url: 'https://feeds.bbci.co.uk/news/rss.xml'},
  {id: 'bbc-tech', name: 'BBC Technology', url: 'https://feeds.bbci.co.uk/news/technology/rss.xml'},
  {id: 'hn', name: 'Hacker News', url: 'https://hnrss.org/frontpage'},
] as const
/** Headline size and reading size for each setting. */
export const SIZES = [{name: 'Small', head: 22, body: 20}, {name: 'Medium', head: 24, body: 22}, {name: 'Large', head: 26, body: 24}] as const
const STALE = 10 * 60 * 1000

// ---- what the pages show
export const chip = state('')
export const chipWidth = state(120)
export const meta = state('')
export const busy = state(0)
// the headline card
export const head = state('')
export const headFont = state<number>(24)
export const headWidth = state(480)
export const pictureUrl = state('')
export const pictureWidth = state(0)
export const pictureGap = state(0)
export const slideX = state(0)
export const fade = state(1)
export const barWidth = state(0)
export const next = state('')
// the story
export const bodyText = Array.from({length: ROWS}, () => state(''))
export const bodyHeight = Array.from({length: ROWS}, () => state(28))
export const bodyFont = state<number>(22)
export const slideY = state(0)
export const trackHeight = state(160)
export const thumbHeight = state(40)
export const thumbY = state(0)
// the sources page
export const menuText = Array.from({length: ROWS - 1}, () => state(''))
export const menuBack = Array.from({length: ROWS - 1}, () => state<number>(BLACK))
export const menuColor = Array.from({length: ROWS - 1}, () => state<number>(GREEN))
// the phone
export const size = state(1)
export const auto = state(0)
export const autoLabel = state('Headlines change only when you turn the crown')
export const status = state('Starting...')
export const nowTitle = state('')
export const nowLink = state('')
export const sourceLabel = SOURCES.map(each => state(`On: ${each.name}`))
export const pictureLabel = state('Pictures: on')

export type Mode = 'list' | 'story' | 'sources' | 'hidden'

/**
 * The dressing-up, a piece at a time. Each piece is something these glasses haven't been seen to draw,
 * and one of them crashed the app. So they start off and are tried one by one: a note is saved before a
 * piece is switched on, and if the app dies, the next start finds the note and leaves that piece off.
 */
export const STYLES = ['fill', 'round', 'move', 'spin', 'picture', 'menu'] as const
export type StyleName = typeof STYLES[number]
const STYLE_WORDS: Record<StyleName, string> = {fill: 'solid shapes', round: 'rounded corners', move: 'sliding and fading', spin: 'busy sign', picture: 'pictures', menu: 'solid menu bar'}
export const feats: Record<StyleName, boolean> = {fill: false, round: false, move: false, spin: false, picture: false, menu: false}
const verdict: Partial<Record<StyleName, 'ok' | 'bad'>> = {}
export const styleReport = state('Styling: not tried yet')
/** Set by the app's start: puts the page for a mode on the glasses. */
export const screens: {show?: (mode: Mode) => void} = {}

let mode: Mode = 'list'
const on: boolean[] = SOURCES.map((_, at) => at === 0 || at === 4 || at === 6)
const held: Array<{stories: Story[]; at: number; error: string; busy: boolean}> = SOURCES.map(() => ({stories: [], at: 0, error: '', busy: false}))
/** Full articles already fetched, by link. An empty list means the page couldn't be read. */
const full = new Map<string, string[]>()
/** Why a story's full text couldn't be had, by link: shown under the summary so it can be read off the glasses. */
const why = new Map<string, string>()
let reading = false
let pictures = true
let source = 0
let item = 0
let scroll = 0
let pick = 0
let bodyRows = 5
let bodyLines: string[] = []
let ticker: ReturnType<typeof timers.setInterval> | undefined
let mover: ReturnType<typeof timers.setInterval> | undefined

const active = () => SOURCES.map((_, at) => at).filter(at => on[at])
const menu = () => [...active().map(at => SOURCES[at].name), 'Refresh', 'Hide the display']
function set<T>(target: {get(): T; set(value: T): void}, value: T): void { if (target.get() !== value) target.set(value) }

function to(wanted: Mode): void {
  const changed = wanted !== mode
  mode = wanted
  draw()
  if (changed) screens.show?.(mode)
}

// ---- movement: new content slides in and fades up over a fifth of a second

function arrive(axis: 'x' | 'y', from: number): void {
  if (!feats.move) return
  if (mover !== undefined) timers.clearInterval(mover)
  const slide = axis === 'x' ? slideX : slideY
  let frame = 0
  slide.set(from); fade.set(0.15)
  mover = timers.setInterval(() => {
    frame += 1
    const left = Math.max(0, 1 - frame / 6), eased = left * left
    slide.set(Math.round(from * eased)); fade.set(1 - 0.85 * eased)
    if (frame >= 6 && mover !== undefined) { timers.clearInterval(mover); mover = undefined }
  }, 33)
}

// ---- drawing

function header(name: string, words: string): void {
  set(chip, feats.fill ? ` ${name}` : name)
  set(chipWidth, Math.round(widthOf(name) * 18 + 24))
  set(meta, words)
  set(busy, held[source].busy || reading ? 1 : 0)
}

function drawSources(): void {
  const all = menu(), rows = ROWS - 1
  header('Sources', 'turn to choose · click to open')
  const first = Math.min(Math.max(0, pick - 2), Math.max(0, all.length - rows))
  for (let row = 0; row < rows; row++) {
    const at = first + row, chosen = at === pick
    set(menuText[row], at < all.length ? `${feats.menu ? ' ' : chosen ? '>' : ' '} ${all[at]}` : '')
    set(menuBack[row], chosen && at < all.length ? GREEN : BLACK)       // the chosen row is a solid bar with dark words
    set(menuColor[row], chosen ? BLACK : GREEN)
  }
  status.set('Choosing a source on the glasses')
}

function bodyOf(story: Story): {lines: string[]; words: number; whole: boolean} {
  const paragraphs = full.get(story.link)
  const whole = !!paragraphs && paragraphs.length > 0
  const parts = whole ? paragraphs! : [story.summary || 'This story has no summary in the feed.']
  const reason = why.get(story.link)
  if (!whole && reason) parts.push(`[Full story not loaded. ${reason}]`)
  const width = (AREA.width - 14) * 0.94 / bodyFont.get()
  const lines: string[] = []
  for (const part of parts) { if (lines.length > 0) lines.push(''); lines.push(...wrap(part, width)) }
  return {lines, words: parts.join(' ').split(/\s+/).length, whole}
}

function drawStory(story: Story): void {
  const {lines, words, whole} = bodyOf(story)
  bodyLines = lines
  const jump = Math.max(1, bodyRows - 1)
  scroll = Math.min(scroll, Math.max(0, lines.length - bodyRows))
  const pages = Math.max(1, Math.ceil((lines.length - bodyRows) / jump) + 1), page = Math.min(pages, Math.ceil(scroll / jump) + 1)
  const kind = reading ? 'getting the full story...' : whole ? `${Math.max(1, Math.round(words / 230))} min read` : 'summary only'
  header(SOURCES[source].name, `${page}/${pages} · ${kind}`)
  for (let row = 0; row < ROWS; row++) set(bodyText[row], row < bodyRows ? lines[scroll + row] ?? '' : '')
  const track = trackHeight.get()
  const thumb = Math.max(16, Math.round(track * Math.min(1, bodyRows / Math.max(1, lines.length))))
  set(thumbHeight, thumb)
  set(thumbY, Math.round((track - thumb) * (lines.length > bodyRows ? scroll / (lines.length - bodyRows) : 0)))
  status.set(`${SOURCES[source].name} · reading story ${item + 1} · page ${page} of ${pages} (${kind})`)
}

function draw(): void {
  if (mode === 'hidden') { status.set('Hidden on the glasses. Click the crown to bring it back.'); return }
  if (mode === 'sources') { drawSources(); return }
  const here = held[source], name = SOURCES[source].name
  const story = here.stories[item]
  if (!story) {
    const words = here.busy ? 'Getting the headlines...' : here.error ? `Couldn't get this one: ${here.error}` : 'No stories.'
    header(name, '')
    set(head, words); set(pictureUrl, ''); set(pictureWidth, 0); set(pictureGap, 0); set(headWidth, AREA.width - 28)
    set(next, here.busy ? '' : 'Turn back for other sources · click to try again'); set(barWidth, 0)
    nowTitle.set(''); nowLink.set(''); status.set(`${name}: ${words}`)
    return
  }
  nowTitle.set(story.title); nowLink.set(story.link)
  if (mode === 'story') { drawStory(story); return }
  header(name, [`${item + 1}/${here.stories.length}`, age(story.at, Date.now())].filter(part => part !== '').join(' · '))
  const shown = pictures && feats.picture && story.image !== ''
  set(pictureUrl, shown ? story.image : '')
  set(pictureWidth, shown ? PICTURE.width : 0)
  set(pictureGap, shown ? PICTURE.gap : 0)
  set(headWidth, AREA.width - 28 - (shown ? PICTURE.width + PICTURE.gap : 0))
  set(head, story.title)
  set(barWidth, Math.round(AREA.width * (item + 1) / here.stories.length))
  const after = here.stories[item + 1]
  set(next, after ? fit(`Next: ${after.title}`, AREA.width * 0.94 / 18) : 'Last one here · turn on for the next source')
  status.set(`${name} · story ${item + 1} of ${here.stories.length}`)
}

/** A picture that wouldn't load gives its room back to the headline. */
export function pictureFailed(): void {
  const story = held[source].stories[item]
  if (story) story.image = ''
  if (mode === 'list') draw()
}

// ---- getting the headlines and the stories

const HEADERS = {'User-Agent': 'GlassesHubNews/0.2', 'Accept': 'text/html, application/rss+xml, application/xml, text/xml'}

async function load(at: number, force = false): Promise<void> {
  const here = held[at]
  if (here.busy || (!force && here.stories.length > 0 && Date.now() - here.at < STALE)) return
  here.busy = true; here.error = ''
  if (at === source) draw()
  try {
    const reply = await fetch(SOURCES[at].url, {headers: HEADERS})
    if (!reply.ok) throw new Error(`the site answered ${reply.status}`)
    const found = stories(await reply.text())
    if (found.length === 0) throw new Error('nothing readable came back')
    here.stories = found; here.at = Date.now()
    if (at === source) item = Math.min(item, found.length - 1)
  } catch (error) {
    here.error = error instanceof Error && error.message ? error.message.slice(0, 80) : 'no connection'
  }
  here.busy = false
  if (at === source) { draw(); if (mode === 'list') arrive('x', 0) }
}

/** Where a story's full text can be read, likeliest first; nowhere if this app isn't able to reach it. */
export function pagesFor(link: string): string[] {
  const npr = link.match(/^https?:\/\/(?:www\.)?npr\.org\/(?:\d{4}\/\d{2}\/\d{2}\/)?([a-z0-9]+-[a-z0-9-]+|\d{6,})(?:\/|$)/i)
  if (npr) return [`https://text.npr.org/${npr[1]}`, link.split(/[?#]/)[0].replace(/^http:/, 'https:')]   // NPR's plain-text edition, then the story page
  if (/^https:\/\/www\.bbc\.(com|co\.uk)\//i.test(link)) return [link.split(/[?#]/)[0]]
  return []
}

/** What happened the last time a full story was asked for: shown on the phone, so a failure can be seen. */
export const fetchReport = state('Full story: none asked for yet')

async function read(story: Story): Promise<void> {
  const pages = pagesFor(story.link)
  if (full.has(story.link) || reading) return
  if (pages.length === 0) { why.set(story.link, `No address this app can reach. Link: ${story.link}`); draw(); fetchReport.set(`Full story: this app can't reach ${story.link.split('/')[2] ?? 'that site'}, so the summary is all there is.`); return }
  reading = true
  draw()
  let found: string[] = []
  const tried: string[] = []
  for (const page of pages) {
    const where = page.split('/')[2]
    try {
      const started = Date.now()
      const reply = await fetch(page, {headers: HEADERS})
      const text = reply.ok ? await reply.text() : ''
      if (reply.ok) found = article(text)
      tried.push(`${where}: answered ${reply.status}, ${text.length} characters, ${found.length} paragraphs, ${Date.now() - started} ms`)
    } catch (error) {
      tried.push(`${where}: failed (${error instanceof Error && error.message ? error.message.slice(0, 90) : String(error).slice(0, 90)})`)
    }
    if (found.length > 0) break
  }
  fetchReport.set(`Full story for "${story.title.slice(0, 40)}": ${tried.join('; ')}.`)
  if (found.length === 0) why.set(story.link, `${tried.join('; ')}. Link: ${story.link}`)
  full.set(story.link, found)
  reading = false
  if (mode === 'story' && held[source].stories[item] === story && scroll > 0 && found.length > 0) {
    // keep the reader's place by the words they were on, not the line number
    const was = bodyLines[scroll] ?? ''
    const now = bodyOf(story).lines
    const same = now.findIndex(line => line !== '' && was.startsWith(line.slice(0, 12)))
    scroll = same >= 0 ? same : 0
  }
  draw()
}

function open(at: number): void {
  source = at; item = 0; scroll = 0
  void storage.set('source', SOURCES[at].id)
  to('list')
  arrive('x', 28)
  void load(at)
}

/** Forward past the last story of a source carries on into the next source that is on. */
function step(by: number): void {
  const here = held[source]
  if (item + by >= 0 && item + by < here.stories.length) { item += by; scroll = 0; to('list'); arrive('x', by * 28); return }
  if (by < 0) {
    pick = Math.max(0, active().indexOf(source))
    if (verdict.menu === undefined && verdict.fill === 'ok') { mode = 'sources'; void attempt('menu'); return }
    to('sources'); return
  }
  const list = active()
  if (list.length > 0) open(list[(list.indexOf(source) + 1) % list.length])
}

function restartTicker(): void {
  if (ticker !== undefined) timers.clearInterval(ticker)
  ticker = undefined
  const seconds = auto.get()
  autoLabel.set(seconds > 0 ? `A new headline every ${seconds} seconds` : 'Headlines change only when you turn the crown')
  if (seconds > 0) ticker = timers.setInterval(() => { if (mode === 'list' && held[source].stories.length > 0) step(1) }, seconds * 1000)
}

/** A key from the crown. */
export function key(code: number, repeat: boolean): void {
  if (code !== KEY.click && code !== KEY.forward && code !== KEY.back) return
  const click = code === KEY.click, by = code === KEY.forward ? 1 : -1
  if (click && repeat) return
  if (mode === 'hidden') { if (click) to('list'); return }
  if (mode === 'sources') {
    const all = menu()
    if (!click) { pick = Math.min(all.length - 1, Math.max(0, pick + by)); draw(); return }
    const list = active()
    if (pick < list.length) open(list[pick])
    else if (pick === list.length) { to('list'); void load(source, true) }
    else to('hidden')
    return
  }
  const story = held[source].stories[item]
  if (mode === 'story') {
    if (click || !story) { scroll = 0; to('list'); return }
    const jump = Math.max(1, bodyRows - 1)                              // a line of overlap so the place isn't lost
    if (by > 0 && scroll + bodyRows >= bodyLines.length) { step(1); return }
    if (by < 0 && scroll === 0) { to('list'); return }
    scroll = Math.max(0, scroll + by * jump); draw(); arrive('y', by * 14); return
  }
  if (click) {
    if (!story) { void load(source, true); return }
    scroll = 0; to('story'); arrive('y', 14); void read(story); return
  }
  if (!story && by > 0) { const list = active(); if (list.length > 1) open(list[(list.indexOf(source) + 1) % list.length]); return }
  step(by)
}

// ---- settings, from the phone

function relayout(): void {
  const picked = SIZES[size.get()]
  headFont.set(picked.head); bodyFont.set(picked.body)
  const pitch = Math.round(picked.body * 1.3), room = AREA.height - 34
  bodyRows = Math.min(ROWS, Math.max(3, Math.floor(room / pitch)))
  bodyHeight.forEach((height, row) => height.set(row < bodyRows ? pitch : 0))
  trackHeight.set(bodyRows * pitch)
  draw()
}

export function setSize(index: number): void {
  size.set(Math.min(SIZES.length - 1, Math.max(0, Math.round(index))))
  void storage.set('size', size.get())
  relayout()
}

function labels(): void {
  SOURCES.forEach((each, at) => sourceLabel[at].set(`${on[at] ? 'On' : 'Off'}: ${each.name}`))
  pictureLabel.set(`Pictures: ${pictures ? 'on' : 'off'}`)
}

export function toggleSource(at: number): void {
  if (on[at] && active().length === 1) return                           // always keep one
  on[at] = !on[at]
  labels()
  void storage.set('on', SOURCES.filter((_, each) => on[each]).map(each => each.id))
  if (!on[source]) open(active()[0])
  else { pick = 0; draw() }
}

export function togglePictures(): void {
  pictures = !pictures
  void storage.set('pictures', pictures)
  labels(); draw()
}

export function refresh(): void { if (mode === 'hidden') to('list'); void load(source, true) }

export async function start(): Promise<void> {
  const [savedOn, savedSize, savedAuto, savedSource, savedPictures] = await Promise.all(['on', 'size', 'auto', 'source', 'pictures'].map(name => storage.get(name).catch(() => null)))
  if (Array.isArray(savedOn) && savedOn.some(id => SOURCES.some(each => each.id === id))) SOURCES.forEach((each, at) => { on[at] = savedOn.includes(each.id) })
  if (typeof savedSize === 'number') size.set(Math.min(2, Math.max(0, Math.round(savedSize))))
  if (typeof savedAuto === 'number') auto.set(Math.min(30, Math.max(0, Math.round(savedAuto / 5) * 5)))
  if (typeof savedPictures === 'boolean') pictures = savedPictures
  const at = SOURCES.findIndex(each => each.id === savedSource)
  source = at >= 0 && on[at] ? at : active()[0]
  labels()
  auto.subscribe(value => {
    const picked = Math.min(30, Math.max(0, Math.round(value / 5) * 5))
    if (picked !== value) { auto.set(picked); return }
    void storage.set('auto', picked)
    restartTicker()
  })
  restartTicker()
  relayout()
  void load(source)
}

// ---- trying the styling out

const pause = (ms: number) => new Promise<void>(done => { timers.setTimeout(() => done(), ms) })

function report(trying?: StyleName): void {
  const parts = STYLES.map(name => `${STYLE_WORDS[name]}: ${verdict[name] === 'ok' ? 'on' : verdict[name] === 'bad' ? 'CRASHED, left off' : name === trying ? 'trying now' : 'not tried yet'}`)
  styleReport.set(`Styling on these glasses. ${parts.join('. ')}.`)
}

async function settle(name: StyleName, good: boolean): Promise<void> {
  verdict[name] = good ? 'ok' : 'bad'
  feats[name] = good
  await storage.set('styles', verdict).catch(() => {})
  await storage.remove('trying').catch(() => {})
  report()
}

let attempting = false
async function attempt(name: StyleName): Promise<void> {
  while (attempting) await pause(500)
  if (verdict[name] !== undefined) { draw(); screens.show?.(mode); return }
  attempting = true
  await storage.set('trying', name).catch(() => {})                    // saved before the risky bit, so a crash leaves a trace
  feats[name] = true
  report(name)
  draw()
  screens.show?.(mode)
  await pause(4000)
  await settle(name, true)
  attempting = false
}

/** Call once the first page is up. Works through the untried pieces while the app is in use. */
export async function tryStyles(): Promise<void> {
  const [saved, trying] = await Promise.all(['styles', 'trying'].map(name => storage.get(name).catch(() => null)))
  if (saved && typeof saved === 'object') for (const name of STYLES) { const was = (saved as Record<string, unknown>)[name]; if (was === 'ok' || was === 'bad') { verdict[name] = was; feats[name] = was === 'ok' } }
  if (typeof trying === 'string' && (STYLES as readonly string[]).includes(trying)) await settle(trying as StyleName, false)
  const plainCrashed = trying === 'plain'
  report()
  if (plainCrashed) styleReport.set(`The plain page crashed last time, before any styling was tried. ${styleReport.get()}`)
  await storage.set('trying', 'plain').catch(() => {})
  draw()
  if (STYLES.some(name => feats[name])) screens.show?.(mode)
  await pause(3000)
  await storage.remove('trying').catch(() => {})
  for (const name of STYLES) {
    if (verdict[name] !== undefined) continue
    if (name === 'menu') continue                                       // tried the first time the sources page opens
    if (name === 'picture') {
      // needs a headline with a picture on show
      let waited = 0
      const ready = () => mode === 'list' && pictures && (held[source].stories[item]?.image ?? '') !== ''
      while (!ready() && waited < 120) { await pause(1000); waited += 1 }
      if (!ready()) continue
    }
    while (mode === 'hidden' || mode === 'sources') await pause(1000)
    await attempt(name)
  }
}

export function stop(): void {
  if (ticker !== undefined) timers.clearInterval(ticker)
  if (mover !== undefined) timers.clearInterval(mover)
  ticker = undefined; mover = undefined
}
