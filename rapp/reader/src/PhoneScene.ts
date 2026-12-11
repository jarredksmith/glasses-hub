import {Button, Column, Row, Scroll, Slider, Space, Text, TextField, UIScene, clipboard, state, type Size, type UI} from 'rapp'
import {SIZES, playLabel, script, setSize, speed, status, toTop, toggle} from './reader'

const colors = {text: 0xe6e6e6, muted: 0x8fa39b}

/** The phone side: where the script is typed or pasted, and the controls. */
export class PhoneScene extends UIScene {
  private readonly width = state(360)
  private readonly height = state(700)
  private readonly inner = state(328)
  private readonly third = state(104)
  private readonly half = state(160)
  private readonly note = state('')

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    const inner = Math.max(120, size.width - 32)
    this.inner.set(inner)
    this.third.set(Math.floor((inner - 16) / 3))
    this.half.set(Math.floor((inner - 8) / 2))
  }

  private async paste(): Promise<void> {
    try {
      const text = await clipboard.read()
      if (text === null || text.trim() === '') { this.note.set('The clipboard has no text.'); return }
      script.set(text)
      toTop()
      this.note.set('Pasted.')
    } catch {
      this.note.set("Couldn't read the clipboard. Allow it when asked, or type the script in.")
    }
  }

  private label(text: string): UI {
    return Text({str: text}).style({width: this.inner, fontSize: 14, textColor: colors.muted})
  }

  protected override buildContent(): UI {
    return Scroll({}, [
      Column({}, [
        Text({str: 'Glasses Hub Reader'}).style({width: this.inner, fontSize: 22, textColor: colors.text}),
        Space(6),
        this.label('Your script shows on the glasses, with the line to read at full brightness. Paused, the bottom row is a menu: turn the crown to choose Start, Top or Hide and click to pick. While it scrolls, a turn moves one line and a click pauses. Hold the crown to leave.'),
        Space(14),
        TextField({bind: script, placeholder: 'Type or paste your script here', multiline: true, minLines: 6, maxLines: 12})
          .design({}).style({width: this.inner}),
        Space(8),
        Row({}, [
          Button({label: 'Paste'}).design({kind: 'secondary'}).style({width: this.half, height: 44}).onClick(() => { void this.paste() }),
          Space(8),
          Button({label: 'Clear'}).design({kind: 'secondary'}).style({width: this.half, height: 44}).onClick(() => { script.set(''); toTop(); this.note.set('') }),
        ]),
        Space(4),
        Text({str: this.note}).style({width: this.inner, fontSize: 13, textColor: colors.muted}),
        Space(14),
        this.label('Text size'),
        Space(6),
        Row({}, [
          Button({label: SIZES[0].name}).design({kind: 'secondary'}).style({width: this.third, height: 44}).onClick(() => setSize(0)),
          Space(8),
          Button({label: SIZES[1].name}).design({kind: 'secondary'}).style({width: this.third, height: 44}).onClick(() => setSize(1)),
          Space(8),
          Button({label: SIZES[2].name}).design({kind: 'secondary'}).style({width: this.third, height: 44}).onClick(() => setSize(2)),
        ]),
        Space(14),
        this.label('Scrolling speed (1 slow to 10 fast; 5 suits most speakers)'),
        Space(6),
        Slider({bind: speed, min: 1, max: 10, step: 1}).style({width: this.inner}),
        Space(14),
        Row({}, [
          Button({label: playLabel}).design({kind: 'primary'}).style({width: this.half, height: 48}).onClick(() => toggle()),
          Space(8),
          Button({label: 'Back to the top'}).design({kind: 'secondary'}).style({width: this.half, height: 48}).onClick(() => toTop()),
        ]),
        Space(8),
        Text({str: status}).style({width: this.inner, fontSize: 14, textColor: colors.text}),
        Space(24),
      ]).style({width: this.width, padding: 16}),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
