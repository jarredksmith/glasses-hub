import {State, clipboard, speechRecognition, state, storage, timers, type SpeechResult} from 'rapp'
import {fit, wrap} from './text'

/** Crown keys as the glasses send them. Holding the crown leaves the app. */
export const KEY = {click: 13, forward: 39, back: 37} as const
export const GREEN = 0x44ff66
export const BODY = {rows: 4, font: 22, width: 400}

export type Kind = 'answer' | 'ask' | 'point' | 'flag'
const KIND_WORDS: Record<Kind, string> = {answer: 'ANSWER', ask: 'ASK THIS', point: 'POINT TO MAKE', flag: 'WATCH OUT'}
export interface Insight { kind: Kind; text: string; at: number; for: string }

export const MODELS = [{id: 'claude-haiku-5-5', name: 'Fast'}, {id: 'claude-sonnet-5-5', name: 'Deeper'}] as const
const API = 'https://api.anthropic.com/v1/messages'
const API_VERSION = '2026-10-21'

/** What the picture panel on the glasses follows. */
@State
class Panel { icon = 'mic'; listening = false }
export const panel = state(new Panel())

// ---- what the pages show
export const topLine = state('CallPilot')
export const label = state('')
export const rows = Array.from({length: BODY.rows}, () => state(''))
export const glow = state(1)
export const tail = state('')
// the phone
export const keyDraft = state('')
export const keyLabel = state('No key saved yet')
export const notes = state('')
export const status = state('Not listening')
export const listenLabel = state('Start listening')
export const micLabel = state('Microphone: glasses')
export const modelLabel = state('Thinking: fast')
export const autoLabel = state('Insights by itself: on')
export const heard = state('')
export const insightList = state('Nothing yet.')
export const recap = state('')
export const recapNote = state('')
/** What happened the last time the AI was asked: shown on the phone, so a silent failure can be seen. */
export const aiReport = state('AI: not asked yet')

let apiKey = ''
let mic: 'glasses' | 'phone' = 'glasses'
let model = 0
let auto = true

let running = false
let session = ''
let active = false
let startedAt = 0
let lastStart = 0
let retryAt = 0
let segment = ''
let segmentText = ''
let committed = 0
let changedAt = 0

/** Finished phrases, oldest first. */
const lines: Array<{at: number; text: string}> = []
let words = 0
const insights: Insight[] = []
let viewing = -1
let page = 0
let shownAt = 0
let busy = false
let waiting: {question: string | null} | undefined
let lastAsk = 0
let wordsAtAsk = 0
let trouble = ''
/** A short word on the glasses about an ask that produced no insight. */
let notice = ''
let pulse: ReturnType<typeof timers.setInterval> | undefined
const stops: Array<() => void> = []

function set<T>(target: {get(): T; set(value: T): void}, value: T): void { if (target.get() !== value) target.set(value) }
const reason = (error: unknown) => error instanceof Error && error.message ? error.message.slice(0, 120) : String(error).slice(0, 120)

// ---- hearing

const OPENERS = new Set(['what', "what's", 'whats', 'why', 'how', "how's", 'when', 'where', 'who', "who's", 'which', 'whose', 'can', 'could', 'would',
  'should', 'will', 'do', 'does', 'did', 'is', 'are', 'was', 'were', 'have', 'has', 'shall', 'may'])

/** Speech often arrives without punctuation, so a question is also told by how it opens. */
export function isQuestion(text: string): boolean {
  const trimmed = text.trim()
  if (trimmed === '') return false
  const last = trimmed[trimmed.length - 1]
  if (last === '?') return true
  if (last === '.' || last === '!') return false
  const parts = trimmed.toLowerCase().split(/[^a-z']+/).filter(each => each !== '')
  return parts.length >= 4 && OPENERS.has(parts[0])
}

function hear(phrase: string): void {
  const text = phrase.split(/\s+/).filter(each => each !== '').join(' ')
  if (text === '') return
  const now = Date.now()
  lines.push({at: now, text})
  if (lines.length > 3000) lines.splice(0, lines.length - 3000)
  words += text.split(' ').length
  set(heard, lines.slice(-12).map(each => each.text).join('\n'))
  if (auto && isQuestion(text) && now - lastAsk > 6000) void ask(text)
}

/** Whatever of the phrase being spoken hasn't been kept yet. */
function commit(): void {
  if (segmentText.length > committed) hear(segmentText.slice(committed))
  committed = segmentText.length
}

function onResult(result: SpeechResult): void {
  if (!running) return
  if (result.segmentId !== segment) { commit(); segment = result.segmentId; segmentText = ''; committed = 0 }
  if (result.text.length < committed) committed = 0                    // the recogniser rewrote it shorter: start the phrase over
  if (result.text !== segmentText) { segmentText = result.text; changedAt = Date.now() }
  if (result.isFinal) { commit(); segment = ''; segmentText = ''; committed = 0 }
  drawTail()
}

function drawTail(): void {
  const open = segmentText.slice(committed).trim()
  const recent = [...lines.slice(-3).map(each => each.text), open].filter(each => each !== '').join(' ')
  const room = 508 * 0.94 / 18
  let shown = recent
  while (shown.length > 0 && fit(shown, room) !== shown) shown = shown.slice(shown.indexOf(' ') + 1 || shown.length)   // keep the newest words
  set(tail, shown === '' ? (running ? 'Listening...' : '') : shown)
}

async function begin(): Promise<void> {
  if (!running || active) return
  lastStart = Date.now()
  try {
    const caps = await speechRecognition.capabilities()
    if (!caps.available) throw new Error('speech recognition is not available')
    const source = caps.sources.includes(mic) ? mic : caps.defaultSource
    active = true
    session = (await speechRecognition.start({source, language: 'en-US'})).sessionId
    trouble = ''
    retryAt = 0
  } catch (error) {
    active = false
    trouble = `Couldn't listen: ${reason(error)}`
    retryAt = Date.now() + 4000
  }
  drawStatus()
}

function ended(): void {
  commit(); segment = ''; segmentText = ''; committed = 0
  active = false
  if (running && retryAt === 0) retryAt = Date.now() + 250             // the recogniser stops after a while: pick straight back up
}

// ---- asking

const SYSTEM = `You are CallPilot, silently helping me during a live call or meeting. I can't talk to you; I only glance at a tiny display inside my glasses. From the transcript, give me the single most useful thing right now.

Start your reply with exactly one of these labels and a colon:
ANSWER: an answer to a question someone just asked that I may need.
ASK: a question I should raise.
POINT: a fact or point worth making.
FLAG: a risk, commitment, deadline or inconsistency I should notice.

After the label write at most 22 words of plain text: no markdown, no lists, no preamble. The transcript comes from speech recognition, so expect wrong words and no speaker names. Don't repeat anything you already told me. If there is nothing useful to add right now, reply with a single dash.`

const RECAP = `You are CallPilot. Write a recap of this call or meeting from its speech-recognition transcript (expect wrong words and no speaker names). Plain text, no markdown. Use these three headings on their own lines: SUMMARY (three to five short lines), DECISIONS (or "None noted"), ACTION ITEMS (one per line, with the owner and date only if they were said). Don't invent anything that isn't in the transcript.`

function transcript(most: number): string {
  const kept: string[] = []
  let count = 0
  for (let at = lines.length - 1; at >= 0; at--) {
    const size = lines[at].text.split(' ').length
    if (count + size > most && kept.length > 0) break
    kept.push(lines[at].text); count += size
  }
  const open = segmentText.slice(committed).trim()
  return [...kept.reverse(), open].filter(each => each !== '').join('\n')
}

async function call(system: string, user: string, most: number): Promise<string> {
  const reply = await fetch(API, {
    method: 'POST',
    headers: {'x-api-key': apiKey, 'anthropic-version': API_VERSION, 'content-type': 'application/json', 'anthropic-dangerous-direct-browser-access': 'true'},
    body: JSON.stringify({model: MODELS[model].id, max_tokens: most, system, messages: [{role: 'user', content: user}]}),
  })
  const body = await reply.text()
  let parsed: any
  try { parsed = JSON.parse(body) } catch { parsed = undefined }
  if (!reply.ok) throw new Error(parsed?.error?.message ? `${reply.status}: ${String(parsed.error.message).slice(0, 100)}` : `the service answered ${reply.status}`)
  const blocks: any[] = Array.isArray(parsed?.content) ? parsed.content : []
  return blocks.filter(each => each?.type === 'text' && typeof each.text === 'string').map(each => each.text).join(' ').trim()
}

/** Reads "LABEL: words" into a kind and plain words; nothing for a dash or an empty reply. */
export function parse(reply: string): {kind: Kind; text: string} | undefined {
  let text = reply.replace(/\*\*|__|`/g, '').split('\n').map(each => each.trim()).filter(each => each !== '').join(' ').replace(/\s+/g, ' ').trim()
  if (text === '' || /^[-–—.]+$/.test(text)) return undefined
  let kind: Kind = 'point'
  const found = text.match(/^(ANSWER|ASK|POINT|FLAG)\s*[:\-]\s*/i)
  if (found) { kind = found[1].toLowerCase() as Kind; text = text.slice(found[0].length).trim() }
  text = text.replace(/[‘’]/g, "'").replace(/[“”]/g, '"').replace(/[–—]/g, '-').replace(/…/g, '...')
  return text === '' ? undefined : {kind, text}
}

export async function ask(question: string | null, byHand = false): Promise<void> {
  if (apiKey === '') { trouble = 'Add your Anthropic key on the phone page'; drawStatus(); drawCard(); return }
  if (busy) { waiting = {question}; if (byHand) { notice = 'Already thinking...'; drawCard() } return }
  if (lines.length === 0 && segmentText.trim() === '') { notice = running ? 'Nothing has been heard yet. Check the dim line at the bottom shows your words.' : 'Not listening. Start it from the phone page.'; aiReport.set('AI: not asked, because nothing has been heard yet'); drawCard(); return }
  busy = true
  notice = byHand ? 'Thinking...' : ''
  if (byHand) drawCard()
  const began = Date.now()
  lastAsk = Date.now(); wordsAtAsk = words
  drawStatus()
  try {
    const told = insights.slice(-6).map(each => `- ${each.text}`).join('\n')
    const background = notes.get().trim()
    const user = `${background ? `Background I've given you:\n${background}\n\n` : ''}The last few minutes of the conversation:\n${transcript(450)}\n\n${told ? `Already told me:\n${told}\n\n` : ''}${
      question ? `Someone just asked: "${question}". If that was put to me, help me answer it; otherwise give me the most useful thing now.`
        : byHand ? 'I am asking you for help right now, so do not reply with a dash: give me your best answer, question, point or flag from what has been said, however little there is.'
        : 'Give me the most useful thing right now.'}`
    const raw = await call(SYSTEM, user, 120)
    const found = parse(raw)
    trouble = ''
    notice = found ? '' : byHand ? 'Nothing to add yet. Try again after more has been said.' : ''
    aiReport.set(`AI (${MODELS[model].name.toLowerCase()}, ${byHand ? 'asked by hand' : question ? 'heard a question' : 'by itself'}): answered in ${Date.now() - began} ms with "${raw.slice(0, 140)}"${found ? '' : ' - which means nothing to add'}`)
    if (found) {
      insights.push({...found, at: Date.now(), for: question ?? ''})
      if (insights.length > 200) insights.shift()
      viewing = insights.length - 1; page = 0; shownAt = Date.now()
      set(insightList, insights.slice(-25).reverse().map(each => `${KIND_WORDS[each.kind]}: ${each.text}`).join('\n\n'))
    }
  } catch (error) {
    trouble = `AI: ${reason(error)}`
    notice = ''
    aiReport.set(`AI: failed after ${Date.now() - began} ms - ${reason(error)}`)
  }
  busy = false
  drawStatus(); drawCard()
  if (waiting) { const next = waiting; waiting = undefined; if (Date.now() - lastAsk > 3000 || next.question) void ask(next.question) }
}

export async function makeRecap(): Promise<void> {
  if (apiKey === '') { recapNote.set('Add your Anthropic key first.'); return }
  if (lines.length === 0) { recapNote.set('Nothing has been heard yet.'); return }
  recapNote.set('Writing the recap...')
  try {
    const background = notes.get().trim()
    const text = await call(RECAP, `${background ? `Background:\n${background}\n\n` : ''}Transcript:\n${transcript(6000)}`, 900)
    recap.set(text.replace(/\*\*|__|`/g, ''))
    recapNote.set('Recap ready.')
  } catch (error) { recapNote.set(`Couldn't write it: ${reason(error)}`) }
}

export async function copy(what: 'recap' | 'transcript'): Promise<void> {
  const text = what === 'recap' ? recap.get() : lines.map(each => each.text).join('\n')
  if (text.trim() === '') { recapNote.set(what === 'recap' ? 'No recap yet.' : 'Nothing has been heard yet.'); return }
  try { await clipboard.write(text); recapNote.set(`Copied the ${what}.`) } catch (error) { recapNote.set(`Couldn't copy: ${reason(error)}`) }
}

// ---- drawing

function pagesOf(insight: Insight): string[][] {
  const all = wrap(insight.text, BODY.width * 0.94 / BODY.font)
  const out: string[][] = []
  for (let at = 0; at < all.length; at += BODY.rows) out.push(all.slice(at, at + BODY.rows))
  return out.length > 0 ? out : [[]]
}

function drawCard(): void {
  const insight = notice === '' ? insights[viewing] : undefined
  let icon = 'mic', title = '', body: string[] = []
  if (notice !== '') {
    title = 'CALLPILOT'; body = wrap(notice, BODY.width * 0.94 / BODY.font)
  } else if (insight) {
    const pages = pagesOf(insight)
    page = Math.min(page, pages.length - 1)
    icon = insight.kind
    const place = [pages.length > 1 ? `${page + 1}/${pages.length}` : '', viewing < insights.length - 1 ? `earlier (${viewing + 1} of ${insights.length})` : ''].filter(each => each !== '').join(' · ')
    title = place ? `${KIND_WORDS[insight.kind]} · ${place}` : KIND_WORDS[insight.kind]
    body = pages[page]
  } else if (apiKey === '') {
    title = 'SET UP'; body = wrap('Add your Anthropic key on the phone page, then start listening.', BODY.width * 0.94 / BODY.font)
  } else if (!running) {
    title = 'READY'; body = wrap('Start listening from the phone page.', BODY.width * 0.94 / BODY.font)
  } else {
    title = 'LISTENING'; body = wrap('Insights will appear here. Click the crown to ask for one now.', BODY.width * 0.94 / BODY.font)
  }
  set(label, title)
  rows.forEach((row, at) => set(row, body[at] ?? ''))
  set(glow, 1)
  if (panel.get().icon !== icon || panel.get().listening !== (running && active)) panel.update(draft => { draft.icon = icon; draft.listening = running && active })
}

function clock(): string {
  const seconds = Math.max(0, Math.floor((Date.now() - startedAt) / 1000))
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`
}

function drawStatus(): void {
  const state = trouble !== '' ? trouble : !running ? 'Not listening' : busy ? 'Thinking...' : `Listening (${mic}) ${clock()}`
  set(topLine, `CallPilot · ${state}`)
  set(status, running ? `${state} · ${words} words heard · ${insights.length} insights` : state)
  set(listenLabel, running ? 'Stop listening' : 'Start listening')
  if (panel.get().listening !== (running && active)) panel.update(draft => { draft.listening = running && active })
}

function tick(): void {
  const now = Date.now()
  if (running) {
    // a pause in speech ends a phrase, even when the recogniser hasn't said it's final
    if (segmentText.length > committed && now - changedAt > 1400) { commit(); drawTail() }
    if (!active && retryAt !== 0 && now >= retryAt) { retryAt = 0; void begin() }
    if (!active && retryAt === 0 && now - lastStart > 5000) void begin()
    if (auto && !busy && apiKey !== '' && now - lastAsk > 40000 && words - wordsAtAsk >= 30) void ask(null)
    drawStatus()
  }
  if (notice !== '' && !busy && now - lastAsk > 8000) { notice = ''; drawCard() }
  // an insight that has been up a while goes quiet, so it isn't a distraction
  if (insights[viewing] && now - shownAt > 60000 && glow.get() === 1) glow.set(0.45)
}

/** A key from the crown: turn to page through this insight and back through earlier ones; click to ask now. */
export function key(code: number, repeat: boolean): void {
  if (code === KEY.click) { if (!repeat) { shownAt = Date.now(); set(glow, 1); void ask(null, true) } return }
  if (code !== KEY.forward && code !== KEY.back) return
  if (notice !== '') { notice = ''; drawCard(); return }
  const insight = insights[viewing]
  if (!insight) return
  shownAt = Date.now()
  const count = pagesOf(insight).length
  if (code === KEY.forward) {
    if (page + 1 < count) page += 1
    else if (viewing + 1 < insights.length) { viewing += 1; page = 0 }
  } else {
    if (page > 0) page -= 1
    else if (viewing > 0) { viewing -= 1; page = 0 }
  }
  drawCard()
}

// ---- controls, from the phone

export function toggleListening(): void {
  if (running) {
    running = false
    commit()
    if (session) void speechRecognition.cancel(session).catch(() => {})
    active = false; session = ''; retryAt = 0; trouble = ''
  } else {
    running = true
    if (startedAt === 0) startedAt = Date.now()
    trouble = ''
    void begin()
  }
  drawStatus(); drawCard(); drawTail()
}

export function newCall(): void {
  lines.length = 0; insights.length = 0
  words = 0; wordsAtAsk = 0; viewing = -1; page = 0
  startedAt = running ? Date.now() : 0
  heard.set(''); insightList.set('Nothing yet.'); recap.set(''); recapNote.set('Cleared for a new call.')
  drawStatus(); drawCard(); drawTail()
}

function labels(): void {
  micLabel.set(`Microphone: ${mic}`)
  modelLabel.set(`Thinking: ${MODELS[model].name.toLowerCase()}`)
  autoLabel.set(`Insights by itself: ${auto ? 'on' : 'off (click the crown to ask)'}`)
  keyLabel.set(apiKey === '' ? 'No key saved yet' : `Key saved (ends in ${apiKey.slice(-4)})`)
}

export function saveKey(): void {
  const typed = keyDraft.get().trim()
  if (typed === '') return
  apiKey = typed
  keyDraft.set('')
  void storage.set('key', apiKey)
  trouble = ''
  labels(); drawStatus(); drawCard()
}

export function forgetKey(): void { apiKey = ''; void storage.remove('key'); labels(); drawCard() }

export function toggleMic(): void {
  mic = mic === 'glasses' ? 'phone' : 'glasses'
  void storage.set('mic', mic)
  labels()
  if (running) { if (session) void speechRecognition.cancel(session).catch(() => {}); ended() }
  drawStatus()
}

export function toggleModel(): void { model = (model + 1) % MODELS.length; void storage.set('model', model); labels() }
export function toggleAuto(): void { auto = !auto; void storage.set('auto', auto); labels() }

export async function start(): Promise<void> {
  const [savedKey, savedMic, savedModel, savedAuto, savedNotes] = await Promise.all(['key', 'mic', 'model', 'auto', 'notes'].map(name => storage.get(name).catch(() => null)))
  if (typeof savedKey === 'string') apiKey = savedKey
  if (savedMic === 'phone' || savedMic === 'glasses') mic = savedMic
  if (typeof savedModel === 'number' && savedModel >= 0 && savedModel < MODELS.length) model = Math.round(savedModel)
  if (typeof savedAuto === 'boolean') auto = savedAuto
  if (typeof savedNotes === 'string') notes.set(savedNotes)
  notes.subscribe(value => { void storage.set('notes', value) })
  stops.push(speechRecognition.onResult(onResult))
  stops.push(speechRecognition.onError(error => { if (!running) return; trouble = `Speech: ${error.message || error.code}`; ended(); retryAt = Date.now() + 2000; drawStatus() }))
  stops.push(speechRecognition.onState(now => {
    if (!running) return
    if (now.state === 'recording' || now.state === 'starting' || now.state === 'recognizing') { active = true; return }
    ended()
  }))
  pulse = timers.setInterval(tick, 500)
  labels(); drawStatus(); drawCard()
}

export function stop(): void {
  if (pulse !== undefined) timers.clearInterval(pulse)
  pulse = undefined
  for (const each of stops) each()
  stops.length = 0
  if (session) void speechRecognition.cancel(session).catch(() => {})
  running = false
}
