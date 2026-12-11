import {Column, IMUEvent, KeyEvent, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {GREEN, KEY, go} from './lab'

/**
 * A bare page for one test. Nothing on it takes the focus, so the crown reaches the app: a click goes
 * back to the menu, and turns are the test's to use.
 */
export abstract class TestScene extends UIScene {
  protected readonly width = state(540)
  protected readonly height = state(220)
  protected readonly inner = state(508)
  protected readonly title = state('')
  protected readonly body = state('')
  protected readonly foot = state('Click: back to the menu')

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
  }

  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof IMUEvent) { this.onMotion(event); return }
    if (!(event instanceof KeyEvent) || event.repeat) return
    if (event.code === KEY.click) this.onClick()
    else if (event.code === KEY.forward) this.onTurn(1)
    else if (event.code === KEY.back) this.onTurn(-1)
  }

  protected onClick(): void { go('menu') }
  protected onTurn(_by: number): void {}
  protected onMotion(_event: IMUEvent): void {}

  /** What the test shows between the title and the bottom line. Plain words unless the test draws something. */
  protected content(): UI { return this.words() }

  /** The usual layout: a title, the test's own content, and a dim line at the bottom. */
  protected override buildContent(): UI {
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [
          Text({str: this.title, maxLines: 1}).style({width: this.inner, height: 26, fontSize: 20, textColor: GREEN}),
          this.content(),
          Text({str: this.foot, maxLines: 1}).style({width: this.inner, height: 24, fontSize: 18, textColor: GREEN, opacity: 0.4}),
        ]).style({width: this.inner}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }

  /** Plain text in the middle, for tests that only report. */
  protected words(): UI {
    return Text({str: this.body, maxLines: 6}).style({width: this.inner, height: 150, fontSize: 20, textColor: GREEN})
  }
}
