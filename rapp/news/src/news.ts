import {state, storage, timers} from 'rapp'
import {age, fit, stories, wrap, type Story} from './text'

/** Crown keys as the glasses send them. Holding the crown leaves the app. */
export const KEY = {click: 13, forward: 39, back: 37} as const
export const GREEN = 0x44ff66
export const ROWS = 6
/** The lit area inside the safe margins on the 540 by 220 screen. */
const AREA = {width: 508, height: 204}

export const SOURCES = [
  {id: 'npr', name: 'NPR News', url: 'https://feeds.npr.org/1001/rss.xml'},
  {id: 'npr-world', name: 'NPR World', url: 'https://feeds.npr.org/1004/rss.xml'},
  {id: 'npr-business', name: 'NPR Business', url: 'https://feeds.npr.org/1006/rss.xml'},
  {id: 'npr-tech', name: 'NPR Technology', url: 'https://feeds.npr.org/1019/rss.xml'},
  {id: 'bbc', name: 'BBC News', url: 'https://feeds.bbci.co.uk/news/rss.xml'},
  {id: 'bbc-tech', name: 'BBC Technology', url: 'https://feeds.bbci.co.uk/news/technology/rss.xml'},
  {id: 'hn', name: 'Hacker News', url: 'https://hnrss.org/frontpage'},
] as const
export const SIZES = [{name: 'Small', font: 20}, {name: 'Medium', font: 24}, {name: 'Large', font: 28}] as const
const STALE = 10 * 60 * 1000

// ---- what the two pages share
export const rowText = Array.from({length: ROWS}, () => state(''))
export const rowOpacity = Array.from({length: ROWS}, () => state(0.4))
export const rowHeight = Array.from({length: ROWS}, () => state(31))
export const font = state<number>(24)
export const size = state(1)
/** Seconds each headline stays up when moving by itself; 0 is off. */
export const auto = state(0)
export const autoLabel = state('Headlines change only when you turn the crown')
export const status = state('Starting...')
export const nowTitle = state('')
export const nowLink = state('')
export const sourceLabel = SOURCES.map(each => state(`On: ${each.name}`))

type Mode = 'list' | 'story' | 'sources' | 'hidden'
let mode: Mode = 'list'
const on: boolean[] = SOURCES.map((_, at) => at === 0 || at === 4 || at === 6)
const held: Array<{stories: Story[]; at: number; error: string; busy: boolean}> = SOURCES.map(() => ({stories: [], at: 0, error: '', busy: false}))
let source = 0
let item = 0
let scroll = 0
let pick = 0
let shown = ROWS
let ticker: ReturnType<typeof timers.setInterval> | undefined

const room = () => AREA.width * 0.94 / font.get()
const active = () => SOURCES.map((_, at) => at).filter(at => on[at])
/** The sources page: each source that is on, then two actions. */
const menu = () => [...active().map(at => SOURCES[at].name), 'Refresh', 'Hide the display']

// ---- drawing

function put(lines: Array<[string, number]>): void {
  for (let row = 0; row < ROWS; row++) {
    const [text, opacity] = row < shown && lines[row] ? lines[row] : ['', 0.4]
    if (rowText[row].get() !== text) rowText[row].set(text)
    if (rowOpacity[row].get() !== opacity) rowOpacity[row].set(opacity)
  }
}

function draw(): void {
  const here = held[source], name = SOURCES[source].name, width = room()
  const lines: Array<[string, number]> = []
  if (mode === 'hidden') { put([]); status.set('Hidden on the glasses. Click the crown to bring it back.'); return }
  if (mode === 'sources') {
    const all = menu()
    lines.push(['Sources · turn to choose, click to open', 0.4])
    const first = Math.min(Math.max(0, pick - 2), Math.max(0, all.length - (shown - 1)))
    for (let at = first; at < all.length && lines.length < shown; at++) lines.push([at === pick ? `> ${all[at]}` : `   ${all[at]}`, at === pick ? 1 : 0.4])
    put(lines); status.set('Choosing a source on the glasses'); return
  }
  const story = here.stories[item]
  if (!story) {
    lines.push([name, 0.4])
    const words = here.busy ? 'Getting the headlines...' : here.error ? `Couldn't get this one: ${here.error}` : 'No stories.'
    for (const line of wrap(words, width).slice(0, shown - 2)) lines.push([line, 1])
    if (!here.busy) lines.push(['Turn back for other sources', 0.4])
    put(lines); nowTitle.set(''); nowLink.set(''); status.set(`${name}: ${words}`); return
  }
  const when = age(story.at, Date.now())
  const head = fit([name, `${item + 1}/${here.stories.length}`, when].filter(part => part !== '').join(' · '), width)
  if (mode === 'story') {
    const body = wrap(story.summary || 'This story has no summary in the feed.', width)
    const page = shown - 1
    scroll = Math.min(scroll, Math.max(0, body.length - page))
    lines.push([head, 0.4])
    for (const line of body.slice(scroll, scroll + page)) lines.push([line, 1])
    put(lines)
  } else {
    lines.push([head, 0.4])
    const title = wrap(story.title, width)
    const most = shown - 2                                             // always leave a row for what's next
    title.slice(0, most).forEach((line, at) => lines.push([at === most - 1 && title.length > most ? fit(`${line} ...`, width) : line, 1]))
    const next = here.stories[item + 1]
    if (next) {
      if (lines.length < shown - 1) lines.push(['', 0.4])
      for (const line of wrap(next.title, width)) { if (lines.length >= shown) break; lines.push([line, 0.4]) }
    }
    put(lines)
  }
  nowTitle.set(story.title); nowLink.set(story.link)
  status.set(`${name} · story ${item + 1} of ${here.stories.length}${mode === 'story' ? ' · reading the summary' : ''}`)
}

// ---- getting the headlines

async function load(at: number, force = false): Promise<void> {
  const here = held[at]
  if (here.busy || (!force && here.stories.length > 0 && Date.now() - here.at < STALE)) return
  here.busy = true; here.error = ''
  if (at === source) draw()
  try {
    const reply = await fetch(SOURCES[at].url, {headers: {'User-Agent': 'GlassesHubNews/0.1', 'Accept': 'application/rss+xml, application/xml, text/xml'}})
    if (!reply.ok) throw new Error(`the site answered ${reply.status}`)
    const found = stories(await reply.text())
    if (found.length === 0) throw new Error('nothing readable came back')
    here.stories = found; here.at = Date.now()
    if (at === source) item = Math.min(item, found.length - 1)
  } catch (error) {
    here.error = error instanceof Error && error.message ? error.message.slice(0, 80) : 'no connection'
  }
  here.busy = false
  if (at === source) draw()
}

function open(at: number): void {
  source = at; item = 0; scroll = 0; mode = 'list'
  void storage.set('source', SOURCES[at].id)
  draw()
  void load(at)
}

/** Forward past the last story of a source carries on into the next source that is on. */
function step(by: number): void {
  const here = held[source]
  if (item + by >= 0 && item + by < here.stories.length) { item += by; scroll = 0; draw(); return }
  if (by < 0) { mode = 'sources'; pick = Math.max(0, active().indexOf(source)); draw(); return }
  const list = active()
  if (list.length === 0) return
  open(list[(list.indexOf(source) + 1) % list.length])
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
  if (mode === 'hidden') { if (click) { mode = 'list'; draw() } return }
  if (mode === 'sources') {
    const all = menu()
    if (!click) { pick = Math.min(all.length - 1, Math.max(0, pick + by)); draw(); return }
    const list = active()
    if (pick < list.length) open(list[pick])
    else if (pick === list.length) { mode = 'list'; draw(); void load(source, true) }
    else { mode = 'hidden'; draw() }
    return
  }
  if (mode === 'story') {
    if (click) { mode = 'list'; scroll = 0; draw(); return }
    const story = held[source].stories[item]
    const length = story ? wrap(story.summary || '-', room()).length : 0
    const page = shown - 1, jump = Math.max(1, page - 1)                // a line of overlap so the place isn't lost
    if (by > 0 && scroll + page >= length) { mode = 'list'; step(1); return }
    if (by < 0 && scroll === 0) { mode = 'list'; draw(); return }
    scroll = Math.max(0, scroll + by * jump); draw(); return
  }
  if (click) { if (held[source].stories[item]) { mode = 'story'; scroll = 0; draw() } else void load(source, true); return }
  if (!held[source].stories[item] && by > 0) { const list = active(); if (list.length > 1) open(list[(list.indexOf(source) + 1) % list.length]); return }
  step(by)
}

// ---- settings, from the phone

function relayout(): void {
  const pitch = Math.round(font.get() * 1.3)
  shown = Math.min(ROWS, Math.max(4, Math.floor(AREA.height / pitch)))
  rowHeight.forEach((height, row) => height.set(row < shown ? pitch : 0))
  draw()
}

export function setSize(index: number): void {
  const picked = Math.min(SIZES.length - 1, Math.max(0, Math.round(index)))
  size.set(picked); font.set(SIZES[picked].font)
  void storage.set('size', picked)
  relayout()
}

function labels(): void { SOURCES.forEach((each, at) => sourceLabel[at].set(`${on[at] ? 'On' : 'Off'}: ${each.name}`)) }

export function toggleSource(at: number): void {
  if (on[at] && active().length === 1) return                           // always keep one
  on[at] = !on[at]
  labels()
  void storage.set('on', SOURCES.filter((_, each) => on[each]).map(each => each.id))
  if (!on[source]) open(active()[0])
  else { pick = 0; draw() }
}

export function refresh(): void { if (mode === 'hidden') mode = 'list'; void load(source, true) }

export async function start(): Promise<void> {
  const [savedOn, savedSize, savedAuto, savedSource] = await Promise.all(['on', 'size', 'auto', 'source'].map(name => storage.get(name).catch(() => null)))
  if (Array.isArray(savedOn) && savedOn.some(id => SOURCES.some(each => each.id === id))) SOURCES.forEach((each, at) => { on[at] = savedOn.includes(each.id) })
  if (typeof savedSize === 'number') { const picked = Math.min(2, Math.max(0, Math.round(savedSize))); size.set(picked); font.set(SIZES[picked].font) }
  if (typeof savedAuto === 'number') auto.set(Math.min(30, Math.max(0, Math.round(savedAuto / 5) * 5)))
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

export function stop(): void { if (ticker !== undefined) timers.clearInterval(ticker); ticker = undefined }
