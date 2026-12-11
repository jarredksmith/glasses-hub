import {AsyncImage, Column, KeyEvent, Lottie, Row, Space, Text, UIScene, state, type InputEvent, type Size, type UI} from 'rapp'
import {AREA, BLACK, FAINT, GREEN, PICTURE, barWidth, bodyFont, bodyHeight, bodyText, busy, chip, chipWidth, fade, feats, head, headFont, headWidth, key,
  menuBack, menuColor, menuText, meta, next, pictureFailed, pictureGap, pictureUrl, pictureWidth, slideX, slideY, thumbHeight, thumbY, trackHeight} from './news'

/** An empty box of a colour: a Text with nothing in it, since that is a part these glasses are known to draw. */
function box(style: Record<string, unknown>): UI { return Text({str: ''}).style(style) }
const round = (radius: number) => feats.round ? {borderRadius: radius} : {}

/**
 * What every page on the glasses shares: black, the safe margins, the crown going to the app (nothing
 * here takes the focus), and a top strip with the source, a dim note and a busy sign. Each piece of
 * dressing-up is only used once `feats` says these glasses can draw it.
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
      feats.fill
        ? Text({str: chip, maxLines: 1}).style({width: chipWidth, height: 26, fontSize: 18, textColor: BLACK, background: GREEN, ...round(6)})
        : Text({str: chip, maxLines: 1}).style({width: chipWidth, height: 26, fontSize: 18, textColor: GREEN}),
      Space(10),
      Text({str: meta, maxLines: 1}).style({width: 300, height: 26, fontSize: 18, textColor: GREEN, opacity: 0.5}),
      feats.spin ? Lottie({res: '@spin.json', autoplay: true, loop: true, fit: 'fit'}).style({width: 22, height: 22, opacity: busy}) : Space(1),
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
  private inside(): UI {
    return Row({}, [
      feats.picture
        ? AsyncImage({url: pictureUrl, fit: 'crop', onLoadState: (how) => { if (how === 'error' && pictureUrl.get() !== '') pictureFailed() }})
            .style({width: pictureWidth, height: PICTURE.height, ...round(6)})
        : Space(1),
      feats.picture ? box({width: pictureGap, height: 1}) : Space(1),
      Text({str: head, maxLines: 3}).style({width: headWidth, height: 104, fontSize: headFont, textColor: GREEN}),
    ]).style(feats.move ? {translateX: slideX, opacity: fade} : {})
  }

  protected override below(): UI {
    return Column({}, [
      feats.fill
        // the frame: a lit box with a slightly smaller black one on top of it, leaving a lit edge
        ? Column({}, [
            Space(2),
            Row({}, [
              Space(2),
              Column({}, [Space(8), Row({}, [Space(12), this.inside()])]).style({width: AREA.width - 4, height: 120, background: BLACK, ...round(10)}),
            ]),
          ]).style({width: AREA.width, height: 124, background: GREEN, ...round(12)})
        : Column({}, [Space(10), Row({}, [Space(14), this.inside()])]).style({width: AREA.width, height: 124}),
      Space(8),
      feats.fill
        ? Row({}, [box({width: barWidth, height: 4, background: GREEN, ...round(2)})]).style({width: AREA.width, height: 4, background: FAINT, ...round(2)})
        : Space(4),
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
        .style(feats.move ? {width: AREA.width - 14, translateY: slideY, opacity: fade} : {width: AREA.width - 14}),
      Space(10),
      feats.fill && feats.move
        ? Column({}, [box({width: 4, height: thumbHeight, background: GREEN, translateY: thumbY, ...round(2)})]).style({width: 4, height: trackHeight, background: FAINT, ...round(2)})
        : Space(4),
    ])
  }
}

/** The sources, with the chosen one as a solid bar where the glasses can draw that, or marked with ">" where not. */
export class SourcesScene extends Page {
  private item(at: number): UI {
    return feats.menu
      ? Text({str: menuText[at], maxLines: 1}).style({width: 320, height: 30, fontSize: 22, textColor: menuColor[at], background: menuBack[at], ...round(6)})
      : Text({str: menuText[at], maxLines: 1}).style({width: 320, height: 30, fontSize: 22, textColor: GREEN})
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
    return Column({}, [Space(1)]).style({width: 540, height: 220, background: BLACK})
  }
}
