import {KeyEvent, TouchEvent, timers, type InputEvent, type UI} from 'rapp'
import {TestScene} from './TestScene'
import {go, note} from './lab'

const SECONDS = 25

/** Counts every key and touch that reaches the app. A click is one of the things tested, so this page hands back by the clock. */
export class KeyTestScene extends TestScene {
  private readonly counts = new Map<string, number>()
  private readonly order: string[] = []
  private left = SECONDS
  private timer: ReturnType<typeof timers.setInterval> | undefined

  protected override onCreate(): void {
    this.title.set(`Key test: ${SECONDS} s left`)
    this.body.set('Turn the crown each way, click it, double-click it, and touch the temple.')
    this.foot.set('Goes back by itself')
    this.timer = timers.setInterval(() => {
      this.left -= 1
      if (this.left > 0) { this.title.set(`Key test: ${this.left} s left`); return }
      this.stop()
      const summary = this.order.map(name => `${name} x${this.counts.get(name)}`).join(', ')
      note(summary ? `Key test totals: ${summary}` : 'Key test: nothing reached the app')
      go('menu')
    }, 1000)
    this.container.registerSceneCleanup(() => this.stop())
  }

  private stop(): void {
    if (this.timer !== undefined) timers.clearInterval(this.timer)
    this.timer = undefined
  }

  protected override onInputEvent(event: InputEvent): void {
    let name = ''
    if (event instanceof KeyEvent) name = `Key ${event.code}${event.key ? ` "${event.key}"` : ''}${event.repeat ? ' held' : ''}`
    else if (event instanceof TouchEvent) { if (event.phase === 'move') return; name = `Touch ${event.phase}` }
    else return
    const first = this.order.indexOf(name)
    if (first >= 0) this.order.splice(first, 1)
    this.order.unshift(name)
    this.counts.set(name, (this.counts.get(name) ?? 0) + 1)
    this.body.set(this.order.slice(0, 6).map(each => `${each}  x${this.counts.get(each)}`).join('\n'))
  }

}
