import {Column, KeyEvent, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {GREEN, ROWS, font, key, pause, rowHeight, rowOpacity, rowText} from './reader'

/**
 * The script on the glasses, a row to a line, in the glasses' one green on black. The line to read is at
 * full brightness and the rest are dimmed. Nothing here takes the focus, so the crown reaches the app:
 * while scrolling, a turn moves a line and a click pauses; paused, the bottom row is a three-item menu.
 */
export class GlassesScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)
  private readonly inner = state(508)

  protected override onCreate(): void {
    this.container.registerSceneCleanup(() => pause())
  }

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
    // the safe margins on these glasses: 16 at the sides, 8 top and bottom
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [this.row(0), this.row(1), this.row(2), this.row(3), this.row(4), this.row(5)]).style({width: this.inner}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
