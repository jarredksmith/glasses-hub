import {Button, Column, Row, Space, Text, UIScene, state, type Size, type UI} from 'rapp'
import {GREEN, go, last, menu} from './lab'

const TESTS: ReadonlyArray<readonly [string, string]> = [
  ['Keys', 'keys'], ['Motion', 'motion'], ['Level', 'level'],
  ['Draw', 'draw'], ['Video', 'video'], ['Anim', 'anim'],
  ['Camera', 'camera'], ['Photo', 'photo'], ['Mic', 'mic'],
  ['Speech', 'speech'], ['Net', 'net'], ['Info', 'info'],
]
const SCREENS = Math.ceil(TESTS.length / 3)

/**
 * The list of tests, three to a screen in one row with "More" at the end: the crown only moves the
 * highlight left and right, so nothing is put where it would take an up or a down to reach.
 */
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

  private test(slot: number): UI {
    const entry = TESTS[menu.screen * 3 + slot]
    return Button({label: entry ? entry[0] : '-'}).design({kind: 'secondary'}).style({width: 121, height: 48, borderRadius: 10})
      .onClick(() => { if (entry) go(entry[1]) })
  }

  protected override buildContent(): UI {
    this.setFocusWrapEnabled(false)
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [
          Text({str: `Glasses Hub Lab · tests ${menu.screen * 3 + 1} to ${Math.min(TESTS.length, menu.screen * 3 + 3)} of ${TESTS.length}`, maxLines: 1})
            .style({width: this.inner, height: 28, fontSize: 20, textColor: GREEN}),
          Space(10),
          Row({}, [
            this.test(0), Space(8), this.test(1), Space(8), this.test(2), Space(8),
            Button({label: 'More'}).design({kind: 'secondary'}).style({width: 121, height: 48, borderRadius: 10})
              .onClick(() => { menu.screen = (menu.screen + 1) % SCREENS; go('menu') }),
          ]),
          Space(12),
          Text({str: last, maxLines: 3}).style({width: this.inner, height: 76, fontSize: 18, textColor: GREEN, opacity: 0.4}),
        ]).style({width: this.inner}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
