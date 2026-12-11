import {Button, Column, Row, Space, Text, UIScene, state, type Size, type UI} from 'rapp'
import {GREEN, go, last} from './lab'

/** The list of tests. The crown moves the highlight along the rows and a click runs the test. */
export class MenuScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)
  private readonly inner = state(508)

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
  }

  private test(label: string, page: string): UI {
    return Button({label}).design({kind: 'secondary'}).style({width: 121, height: 40, borderRadius: 10}).onClick(() => go(page))
  }

  protected override buildContent(): UI {
    this.setFocusWrapEnabled(false)
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [
          Row({}, [this.test('Keys', 'keys'), Space(8), this.test('Motion', 'motion'), Space(8), this.test('Level', 'level'), Space(8), this.test('Draw', 'draw')]),
          Space(6),
          Row({}, [this.test('Video', 'video'), Space(8), this.test('Camera', 'camera'), Space(8), this.test('Photo', 'photo'), Space(8), this.test('Mic', 'mic')]),
          Space(6),
          Row({}, [this.test('Speech', 'speech'), Space(8), this.test('Anim', 'anim'), Space(8), this.test('Net', 'net'), Space(8), this.test('Info', 'info')]),
          Space(8),
          Text({str: last, maxLines: 2}).style({width: this.inner, height: 48, fontSize: 18, textColor: GREEN, opacity: 0.4}),
        ]).style({width: this.inner}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
