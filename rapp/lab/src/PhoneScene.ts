import {Button, Column, Scroll, Space, Text, UIScene, state, type Size, type UI} from 'rapp'
import {clearLog, report} from './lab'

/** The phone side: a running list of everything the tests found, newest first. */
export class PhoneScene extends UIScene {
  private readonly width = state(360)
  private readonly height = state(700)
  private readonly inner = state(328)

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
  }

  protected override buildContent(): UI {
    return Scroll({}, [
      Column({}, [
        Text({str: 'Glasses Hub Lab'}).style({width: this.inner, fontSize: 22, textColor: 0xe6e6e6}),
        Space(6),
        Text({str: 'Pick tests on the glasses: turn the crown to choose, click to run, click again to come back. Everything found is listed here, newest first, and is kept if the app crashes. Screenshot this page and send it to Claude.'})
          .style({width: this.inner, fontSize: 14, textColor: 0x8fa39b}),
        Space(10),
        Button({label: 'Clear the log'}).design({kind: 'secondary'}).style({width: 160, height: 40}).onClick(() => clearLog()),
        Space(12),
        Text({str: report}).style({width: this.inner, fontSize: 14, textColor: 0xe6e6e6}),
      ]).style({width: this.width, padding: 16}),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
