import {Button, Column, Scroll, Slider, Space, Text, UIScene, state, type Size, type UI} from 'rapp'
import {PATTERNS, bpm, patternLabel, playLabel, setPattern, status, toggle} from './drums'

const colors = {text: 0xe6e6e6, muted: 0x8fa39b}

/** The phone side: pick the groove and the tempo. */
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

  private label(text: string): UI {
    return Text({str: text}).style({width: this.inner, fontSize: 14, textColor: colors.muted})
  }

  private groove(at: number): UI {
    return Button({label: patternLabel[at]}).design({kind: 'secondary'}).style({width: this.inner, height: 44}).onClick(() => setPattern(at))
  }

  protected override buildContent(): UI {
    return Scroll({}, [
      Column({}, [
        Text({str: 'Glasses Hub Drums'}).style({width: this.inner, fontSize: 22, textColor: colors.text}),
        Space(6),
        this.label('Notes come down four lanes: hi-hat, snare, tom and cymbal, left to right. Hit each drum as its note reaches the line. A bar right across is the kick. On the glasses, click to start or stop; while stopped, turn the crown to change the groove; while playing, turn it to change the tempo. Hold the crown to leave.'),
        Space(14),
        Text({str: status}).style({width: this.inner, fontSize: 15, textColor: colors.text}),
        Space(8),
        Button({label: playLabel}).design({kind: 'primary'}).style({width: this.inner, height: 48}).onClick(() => toggle()),
        Space(16),
        this.label('Tempo (50 to 180 beats a minute)'),
        Space(6),
        Slider({bind: bpm, min: 50, max: 180, step: 2}).style({width: this.inner}),
        Space(16),
        this.label('Groove'),
        Space(6),
        this.groove(0), Space(6), this.groove(1), Space(6), this.groove(2), Space(6), this.groove(3), Space(6),
        this.groove(4), Space(6), this.groove(5), Space(6), this.groove(6),
        Space(24),
      ]).style({width: this.width, padding: 16}),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
