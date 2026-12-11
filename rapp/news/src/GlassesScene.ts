import {Column, KeyEvent, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {GREEN, font, key, rowHeight, rowOpacity, rowText, stop} from './news'

/**
 * Headlines on the glasses, a row to a line, in the glasses' one green on black. The top row is a dim
 * strip saying where you are; the headline is at full brightness and what's next is dimmed under it.
 * Nothing here takes the focus, so the crown reaches the app.
 */
export class GlassesScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)
  private readonly inner = state(508)

  protected override onCreate(): void { this.container.registerSceneCleanup(() => stop()) }

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
  }

  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof KeyEvent) key(event.code, event.repeat)
  }

  private row(at: number): UI {
    return Text({str: rowText[at], maxLines: 1})
      .style({width: this.inner, height: rowHeight[at], fontSize: font, textColor: GREEN, opacity: rowOpacity[at]})
  }

  protected override buildContent(): UI {
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [this.row(0), this.row(1), this.row(2), this.row(3), this.row(4), this.row(5)]).style({width: this.inner}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
