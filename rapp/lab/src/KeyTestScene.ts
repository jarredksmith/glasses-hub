import {Column, KeyEvent, Space, Text, TouchEvent, UIScene, state, timers, type InputEvent, type Size, type UI} from 'rapp'
import {note, scenes} from './lab'

const SECONDS = 25

/**
 * A page with nothing on it that can take the focus, so the crown has nothing to move between and every
 * turn, press and touch reaches the app as a raw key. It hands back to the main page by itself.
 */
export class KeyTestScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)
  private readonly inner = state(508)
  private readonly title = state(`Key test: ${SECONDS} s left`)
  private readonly body = state('Turn the crown each way a few times, press it, hold it, and touch the temple.')
  private readonly counts = new Map<string, number>()
  private readonly order: string[] = []
  private left = SECONDS
  private timer: ReturnType<typeof timers.setInterval> | undefined

  protected override onCreate(): void {
    note(`Key test started (${SECONDS} s, nothing on the page takes the focus)`)
    this.timer = timers.setInterval(() => {
      this.left -= 1
      if (this.left > 0) { this.title.set(`Key test: ${this.left} s left`); return }
      this.finish()
    }, 1000)
    this.container.registerSceneCleanup(() => this.stop())
  }

  private stop(): void {
    if (this.timer !== undefined) timers.clearInterval(this.timer)
    this.timer = undefined
  }

  private finish(): void {
    this.stop()
    const summary = this.order.map(name => `${name} x${this.counts.get(name)}`).join(', ')
    note(summary ? `Key test totals: ${summary}` : 'Key test: nothing reached the app')
    void scenes.main?.()
  }

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
  }

  protected override onInputEvent(event: InputEvent): void {
    let name = ''
    if (event instanceof KeyEvent) name = `Key ${event.code}${event.key ? ` "${event.key}"` : ''}${event.repeat ? ' held' : ''}`
    else if (event instanceof TouchEvent) { if (event.phase === 'move') return; name = `Touch ${event.phase}` }
    else return
    note(name)
    if (!this.counts.has(name)) this.order.unshift(name)
    this.counts.set(name, (this.counts.get(name) ?? 0) + 1)
    // the newest kind of input first, each with how many times it has come in
    const first = this.order.indexOf(name)
    if (first > 0) { this.order.splice(first, 1); this.order.unshift(name) }
    this.body.set(this.order.slice(0, 5).map(each => `${each}  x${this.counts.get(each)}`).join('\n'))
  }

  protected override buildContent(): UI {
    return Column({}, [
      Text({str: this.title, maxLines: 1}).style({width: this.inner, height: 26, fontSize: 18, textColor: 0x02c28d}),
      Space(6),
      Text({str: this.body, maxLines: 6}).style({width: this.inner, height: 150, fontSize: 17, textColor: 0xe6e6e6}),
    ]).style({width: this.width, height: this.height, padding: 16, background: 0x000000})
  }
}
