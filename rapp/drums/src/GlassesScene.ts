import {Column, Custom, KeyEvent, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {GREEN, LANES, clock, foot, key, stop, view} from './drums'

/** Canvas colours carry their opacity in front. (Opacity as a separate number above 1 crashes these glasses.) */
const FULL = 0xff44ff66
const DIM = 0x5544ff66
const W = 508, H = 152
const FAR = {y: 6, half: 64}, LINE = {y: 126, half: 200}
const DEPTH = 2.2, SMALL = 1 / (1 + DEPTH)

/** Where something `t` of the way up the road sits: notes start small and far and grow as they come. */
function place(t: number): {y: number; half: number; near: number} {
  const near = (1 / (1 + DEPTH * t) - SMALL) / (1 - SMALL)
  return {y: FAR.y + (LINE.y - FAR.y) * near, half: FAR.half + (LINE.half - FAR.half) * near, near}
}

/**
 * The note road: four lanes coming towards a line, hit each drum as its note reaches the line. The kick
 * is a bar right across. In the glasses' one green, so the drums are told apart by lane, not colour.
 */
export class GlassesScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)

  protected override onCreate(): void { this.container.registerSceneCleanup(() => stop()) }

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
  }

  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof KeyEvent) key(event.code, event.repeat)
  }

  private name(at: number, pad: number): UI {
    return Row({}, [Space(pad), Text({str: LANES[at], maxLines: 1}).style({width: 100 - pad, height: 22, fontSize: 18, textColor: GREEN, opacity: 0.4})])
  }

  protected override buildContent(): UI {
    return Column({}, [
      Space(8),
      Row({}, [
        Space(16),
        Column({}, [
          Custom({
            bind: clock,
            draw: ({canvas, rect, context}) => {
              if (!rect) return
              const x = rect.x, y = rect.y, cx = x + W / 2
              const now = view(context.now)
              const thin = {color: DIM, style: 'stroke' as const, strokeWidth: 1}
              // the road: five edges running away
              for (let edge = -2; edge <= 2; edge++) canvas.drawLine(thin, cx + edge * FAR.half / 2, y + FAR.y, cx + edge * LINE.half / 2, y + LINE.y + 12)
              for (const mark of now.lines) {
                const at = place(mark.t)
                canvas.drawLine({color: DIM, style: 'stroke', strokeWidth: mark.bar ? 2 : 1}, cx - at.half, y + at.y, cx + at.half, y + at.y)
              }
              for (const t of now.kicks) {
                const at = place(t)
                canvas.drawLine({color: FULL, style: 'stroke', strokeWidth: 3 + 5 * at.near, strokeCap: 'round'}, cx - at.half + 6, y + at.y, cx + at.half - 6, y + at.y)
              }
              for (const note of now.notes) {
                const at = place(note.t), lane = at.half / 2
                const wide = lane * 0.7, tall = 5 + 9 * at.near
                canvas.drawRect({color: FULL, style: 'fill'}, cx + (note.lane - 1.5) * lane - wide / 2, y + at.y - tall / 2, wide, tall, 3)
              }
              // the line, with a box per drum that fills as its note lands
              const lane = LINE.half / 2
              for (let at = 0; at < 4; at++) {
                const left = cx + (at - 2) * lane + 10
                canvas.drawRect({color: FULL, style: now.lit[at] ? 'fill' : 'stroke', strokeWidth: 2}, left, y + LINE.y - 9, lane - 20, 18, 4)
              }
              canvas.drawLine({color: FULL, style: 'stroke', strokeWidth: now.kickLit ? 8 : 2, strokeCap: 'round'}, cx - LINE.half + 6, y + LINE.y + 18, cx + LINE.half - 6, y + LINE.y + 18)
            },
          }).style({width: W, height: H}),
          Row({}, [Space(54), this.name(0, 38), this.name(1, 38), this.name(2, 32), this.name(3, 32)]),
          Text({str: foot, maxLines: 1}).style({width: W, height: 24, fontSize: 18, textColor: GREEN, opacity: 0.4}),
        ]).style({width: W}),
      ]),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
