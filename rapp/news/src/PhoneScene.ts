import {Button, Column, Row, Scroll, Slider, Space, Text, UIScene, state, type Size, type UI} from 'rapp'
import {SIZES, auto, autoLabel, nowLink, nowTitle, fetchReport, pictureLabel, refresh, styleReport, setSize, sourceLabel, status, togglePictures, toggleSource} from './news'

const colors = {text: 0xe6e6e6, muted: 0x8fa39b}

/** The phone side: which sources to follow and how the headlines look and move. */
export class PhoneScene extends UIScene {
  private readonly width = state(360)
  private readonly height = state(700)
  private readonly inner = state(328)
  private readonly third = state(104)

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    const inner = Math.max(120, size.width - 32)
    this.inner.set(inner)
    this.third.set(Math.floor((inner - 16) / 3))
  }

  private label(text: string): UI {
    return Text({str: text}).style({width: this.inner, fontSize: 14, textColor: colors.muted})
  }

  private source(at: number): UI {
    return Button({label: sourceLabel[at]}).design({kind: 'secondary'}).style({width: this.inner, height: 44}).onClick(() => toggleSource(at))
  }

  protected override buildContent(): UI {
    return Scroll({}, [
      Column({}, [
        Text({str: 'Glasses Hub News'}).style({width: this.inner, fontSize: 22, textColor: colors.text}),
        Space(6),
        this.label('On the glasses: turn the crown for the next or last headline, click to read the story (turn to page through it), click again to go back. Turn back past the first headline for the list of sources, a refresh and hiding the display. Hold the crown to leave.'),
        Space(14),
        Text({str: status}).style({width: this.inner, fontSize: 14, textColor: colors.text}),
        Space(6),
        Text({str: nowTitle}).style({width: this.inner, fontSize: 16, textColor: colors.text}),
        Space(2),
        Text({str: nowLink}).style({width: this.inner, fontSize: 12, textColor: colors.muted}),
        Space(8),
        Button({label: 'Refresh'}).design({kind: 'primary'}).style({width: this.inner, height: 44}).onClick(() => refresh()),
        Space(16),
        this.label('Sources (tap to turn on or off)'),
        Space(6),
        this.source(0), Space(6), this.source(1), Space(6), this.source(2), Space(6), this.source(3), Space(6),
        this.source(4), Space(6), this.source(5), Space(6), this.source(6),
        Space(16),
        this.label('Text size'),
        Space(6),
        Row({}, [
          Button({label: SIZES[0].name}).design({kind: 'secondary'}).style({width: this.third, height: 44}).onClick(() => setSize(0)),
          Space(8),
          Button({label: SIZES[1].name}).design({kind: 'secondary'}).style({width: this.third, height: 44}).onClick(() => setSize(1)),
          Space(8),
          Button({label: SIZES[2].name}).design({kind: 'secondary'}).style({width: this.third, height: 44}).onClick(() => setSize(2)),
        ]),
        Space(10),
        Button({label: pictureLabel}).design({kind: 'secondary'}).style({width: this.inner, height: 44}).onClick(() => togglePictures()),
        Space(16),
        this.label('Move through headlines by itself (0 is off, up to every 30 seconds)'),
        Space(6),
        Slider({bind: auto, min: 0, max: 30, step: 5}).style({width: this.inner}),
        Space(4),
        Text({str: autoLabel}).style({width: this.inner, fontSize: 13, textColor: colors.muted}),
        Space(16),
        Text({str: fetchReport}).style({width: this.inner, fontSize: 13, textColor: colors.muted}),
        Space(10),
        Text({str: styleReport}).style({width: this.inner, fontSize: 13, textColor: colors.muted}),
        Space(24),
      ]).style({width: this.width, padding: 16}),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
