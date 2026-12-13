import {Column, Custom, KeyEvent, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {BODY, GREEN, glow, key, label, panel, rows, tail, topLine} from './pilot'

/** Canvas colours carry their opacity in front. */
const FULL = 0xff44ff66
const PANEL = {width: 96, height: 138}

/**
 * One insight at a time: a framed picture of what kind it is on the left, the words on the right, and a
 * dim line along the bottom of what is being heard. Built only from parts these glasses are known to
 * draw: plain text rows, and a canvas with a rounded box, a circle and a packed picture.
 */
export class GlassesScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
  }

  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof KeyEvent) key(event.code, event.repeat)
  }

  private line(at: number): UI {
    return Text({str: rows[at], maxLines: 1}).style({width: BODY.width, height: 29, fontSize: BODY.font, textColor: GREEN, opacity: glow})
  }

  protected override buildContent(): UI {
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [
          Text({str: topLine, maxLines: 1}).style({width: 508, height: 24, fontSize: 18, textColor: GREEN, opacity: 0.4}),
          Space(6),
          Row({}, [
            Custom({
              bind: panel,
              draw: ({canvas, rect, context}) => {
                if (!rect) return
                const x = rect.x, y = rect.y
                canvas.drawRect({color: FULL, style: 'stroke', strokeWidth: 2}, x + 1, y + 1, PANEL.width - 2, PANEL.height - 2, 12)
                canvas.drawImage(`@${context.icon}.png`, x + 18, y + 22, 60, 60, {fit: 'fit'})
                // the light at the bottom: solid while the microphone is live, hollow while it isn't
                canvas.drawCircle({color: FULL, style: context.listening ? 'fill' : 'stroke', strokeWidth: 2}, x + PANEL.width / 2, y + 112, 7)
              },
            }).style({width: PANEL.width, height: PANEL.height}),
            Space(12),
            Column({}, [
              Text({str: label, maxLines: 1}).style({width: BODY.width, height: 22, fontSize: 18, textColor: GREEN, opacity: 0.6}),
              this.line(0), this.line(1), this.line(2), this.line(3),
            ]).style({width: BODY.width}),
          ]),
          Space(6),
          Text({str: tail, maxLines: 1}).style({width: 508, height: 24, fontSize: 18, textColor: GREEN, opacity: 0.4}),
        ]).style({width: 508}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
