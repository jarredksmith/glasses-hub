import {AsyncImage, Column, KeyEvent, Lottie, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {AREA, BLACK, FAINT, GREEN, PICTURE, barWidth, bodyFont, bodyHeight, bodyText, busy, chip, chipWidth, fade, head, headFont, headWidth, key,
  menuBack, menuColor, menuText, meta, next, pictureFailed, pictureGap, pictureUrl, pictureWidth, slideX, slideY, thumbHeight, thumbY, trackHeight} from './news'

/**
 * What every page on the glasses shares: black, the safe margins, the crown going to the app (nothing
 * here takes the focus), and a top strip with the source as a solid tag, a dim note and a busy sign.
 */
abstract class Page extends UIScene {
  protected readonly width = state(540)
  protected readonly height = state(220)

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
  }

  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof KeyEvent) key(event.code, event.repeat)
  }

  protected strip(): UI {
    return Row({}, [
      // a lit tag with unlit words: the one "inverse" look a single-colour display allows
      Text({str: chip, maxLines: 1}).style({width: chipWidth, height: 26, fontSize: 18, textColor: BLACK, background: GREEN, borderRadius: 6, padding: {left: 10, top: 2}}),
      Space(10),
      Text({str: meta, maxLines: 1}).style({width: 300, height: 26, fontSize: 18, textColor: GREEN, opacity: 0.5, padding: {top: 2}}),
      Lottie({res: '@spin.json', autoplay: true, loop: true, fit: 'fit'}).style({width: 22, height: 22, opacity: busy}),
    ])
  }

  protected abstract below(): UI

  protected override buildContent(): UI {
    return Column({}, [
      Space(8),
      Row({}, [Space(16), Column({}, [this.strip(), Space(6), this.below()]).style({width: AREA.width})]),
    ]).style({width: this.width, height: this.height, background: BLACK})
  }
}

/** One headline in a frame, its picture beside it, a bar for how far through the list, and what's next. */
export class CardScene extends Page {
  protected override below(): UI {
    return Column({}, [
      // the frame: a lit rounded box with a slightly smaller black one inside it
      Column({}, [
        Row({}, [
          Space(12),
          Row({}, [
            AsyncImage({url: pictureUrl, fit: 'crop', onLoadState: (how) => { if (how === 'error' && pictureUrl.get() !== '') pictureFailed() }})
              .style({width: pictureWidth, height: PICTURE.height, borderRadius: 6}),
            Column({}, []).style({width: pictureGap, height: 1}),
            Text({str: head, maxLines: 3}).style({width: headWidth, height: 104, fontSize: headFont, textColor: GREEN}),
          ]).style({translateX: slideX, opacity: fade, padding: {top: 8}}),
        ]).style({width: AREA.width - 4, height: 120, background: BLACK, borderRadius: 10}),
      ]).style({width: AREA.width, height: 124, background: GREEN, borderRadius: 12, padding: 2}),
      Space(8),
      Row({}, [
        Column({}, []).style({width: barWidth, height: 4, background: GREEN, borderRadius: 2}),
      ]).style({width: AREA.width, height: 4, background: FAINT, borderRadius: 2}),
      Space(6),
      Text({str: next, maxLines: 1}).style({width: AREA.width, height: 24, fontSize: 18, textColor: GREEN, opacity: 0.5}),
    ])
  }
}

/** The story itself, a page at a time, with a bar at the side for how far down you are. */
export class StoryScene extends Page {
  private line(at: number): UI {
    return Text({str: bodyText[at], maxLines: 1}).style({width: AREA.width - 14, height: bodyHeight[at], fontSize: bodyFont, textColor: GREEN})
  }

  protected override below(): UI {
    return Row({}, [
      Column({}, [this.line(0), this.line(1), this.line(2), this.line(3), this.line(4), this.line(5)])
        .style({width: AREA.width - 14, translateY: slideY, opacity: fade}),
      Space(10),
      Column({}, [
        Column({}, []).style({width: 4, height: thumbHeight, background: GREEN, borderRadius: 2, translateY: thumbY}),
      ]).style({width: 4, height: trackHeight, background: FAINT, borderRadius: 2}),
    ])
  }
}

/** The sources, with the chosen one as a solid bar. */
export class SourcesScene extends Page {
  private item(at: number): UI {
    return Text({str: menuText[at], maxLines: 1}).style({width: 320, height: 30, fontSize: 22, textColor: menuColor[at], background: menuBack[at], borderRadius: 6, padding: {top: 1}})
  }

  protected override below(): UI {
    return Column({}, [this.item(0), Space(3), this.item(1), Space(3), this.item(2), Space(3), this.item(3), Space(3), this.item(4)])
  }
}

/** Nothing lit. A click brings the headlines back. */
export class HiddenScene extends UIScene {
  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof KeyEvent) key(event.code, event.repeat)
  }
  protected override buildContent(): UI {
    return Column({}, []).style({width: 540, height: 220, background: BLACK})
  }
}
