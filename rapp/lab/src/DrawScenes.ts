import {Custom, Lottie, State, Video, audioCapture, lottieController, sensors, state, timers, type IMUEvent, type IMULease, type UI} from 'rapp'
import {TestScene} from './TestScene'
import {note, noteFirst, reason} from './lab'

/** Canvas colours carry their opacity in front: fully opaque glasses green. */
const GREEN = 0xff44ff66
const STEPS = [
  'a box and a line',
  'the same box and line, drawn again',
  'a circle outline (colour with opacity in front)',
  'a filled circle',
  'a circle in plain colour',
  'a circle in plain colour with alpha',
  'a second rounded box',
  'text',
  'measured text with a box round it',
  'an image',
  'a moving dot, 5 redraws a second',
  'a moving dot, 10 a second',
  'a moving dot, 20 a second',
  'a moving dot, 30 a second',
] as const
const RATES = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 20, 30]

@State
class Sketch { step = 0; x = 40; tick = 0 }

/**
 * Drawing straight onto the lens, one step at a time: turn the crown forward for the next thing. Each
 * step is written to the log before it is tried, so if one crashes the app, the log says which.
 */
export class DrawScene extends TestScene {
  private readonly sketch = state(new Sketch())
  private timer: ReturnType<typeof timers.setInterval> | undefined
  private step = 0
  private going = 1
  private busy = false

  protected override onCreate(): void {
    this.title.set('Drawing')
    this.container.registerSceneCleanup(() => this.stop())
    void this.show(0)
  }

  private stop(): void {
    if (this.timer !== undefined) timers.clearInterval(this.timer)
    this.timer = undefined
  }

  private async show(step: number): Promise<void> {
    if (this.busy) return
    this.busy = true
    this.stop()
    this.step = Math.min(STEPS.length - 1, Math.max(0, step))
    this.foot.set(`${this.step + 1}/${STEPS.length}: ${STEPS[this.step]} · turn: next · click: back`)
    await noteFirst(`Draw step ${this.step + 1}: trying ${STEPS[this.step]}`)
    this.sketch.update(draft => { draft.step = this.step })
    const rate = RATES[this.step]
    if (rate > 0) {
      const perTick = 160 / rate                                        // the dot crosses at the same pace whatever the rate
      this.timer = timers.setInterval(() => {
        this.sketch.update(draft => {
          draft.tick += 1
          draft.x += perTick * this.going
          if (draft.x > 470) { draft.x = 470; this.going = -1 }
          if (draft.x < 40) { draft.x = 40; this.going = 1 }
        })
      }, Math.round(1000 / rate))
    }
    this.busy = false
  }

  protected override onTurn(by: number): void { void this.show(this.step + by) }

  protected override onError(error: Error): void { note(`Draw page error at step ${this.step + 1}: ${reason(error)}`) }

  protected override content(): UI {
    return (
      Custom({
        bind: this.sketch,
        draw: ({canvas, rect, context}) => {
          if (!rect) return
          const x = rect.x, y = rect.y, step = context.step
          const line = {color: GREEN, style: 'stroke' as const, strokeWidth: 2}
          canvas.drawRect(line, x + 1, y + 1, rect.width - 2, rect.height - 2, 8)
          canvas.drawLine(line, x + 30, y + 52, x + 480, y + 52)
          if (step >= 2) canvas.drawCircle({color: 0xff44ff66, style: 'stroke', strokeWidth: 3}, x + 40, y + 84, 14)
          if (step >= 3) canvas.drawCircle({color: 0xff44ff66, style: 'fill'}, x + 90, y + 84, 14)
          if (step >= 4) canvas.drawCircle({color: 0x44ff66, style: 'stroke', strokeWidth: 3}, x + 140, y + 84, 14)
          if (step >= 5) canvas.drawCircle({color: 0x44ff66, alpha: 255, style: 'stroke', strokeWidth: 3}, x + 190, y + 84, 14)
          if (step >= 6) canvas.drawRect(line, x + 230, y + 66, 60, 36, 8)
          if (step >= 7) canvas.drawText({color: GREEN, style: 'fill'}, 'Text', x + 310, y + 70, y + 92)
          if (step >= 8) {
            const words = 'Measured'
            const size = canvas.measureText(words, {fontSize: 20})
            canvas.drawText({color: GREEN, style: 'fill'}, words, x + 34, y + 112, y + 112 + size.baselineY)
            canvas.drawRect(line, x + 32, y + 110, size.width + 4, size.height + 4)               // should hug the word
          }
          if (step >= 9) canvas.drawImage('@logo.png', x + 420, y + 62, 48, 48, {fit: 'fit'})
          if (step >= 10) canvas.drawLine({color: GREEN, style: 'stroke', strokeWidth: 8, strokeCap: 'round'}, x + context.x - 6, y + 30, x + context.x + 6, y + 30)
        },
      }).style({width: 508, height: 150})
    )
  }
}

/** A short clip packed inside the app: a box crossing the screen. */
export class VideoScene extends TestScene {
  protected override onCreate(): void {
    this.title.set('Video (packed in the app)')
    this.foot.set('A box should cross the screen · click: back')
    note('Video test opened: a green box should cross a framed screen')
  }
  protected override onError(error: Error): void { note(`Video page error: ${reason(error)}`); this.title.set(`Video failed: ${reason(error)}`) }
  protected override content(): UI {
    return Video({source: {uri: '@clip.mp4'}, loop: true, autoplay: true, muted: true, fit: 'fit'}).style({width: 368, height: 150})
  }
}

/** A small animation file (Lottie): a square turning. */
export class AnimScene extends TestScene {
  protected override onCreate(): void {
    this.title.set('Animation (Lottie)')
    this.foot.set('A square should turn · click: back')
    note('Animation test opened: a square should be turning')
  }
  protected override onError(error: Error): void { note(`Animation page error: ${reason(error)}`); this.title.set(`Animation failed: ${reason(error)}`) }
  protected override content(): UI {
    return Lottie({res: '@spin.json', autoplay: true, loop: true, fit: 'fit'}).style({width: 150, height: 150})
  }
}

@State
class Meter { level = 0; peak = 0 }

/** The raw sound from the glasses' microphone, drawn as a level bar. */
export class MicScene extends TestScene {
  private readonly meter = state(new Meter())
  private stopData: (() => void) | undefined
  private frames = 0
  private drawnAt = 0
  private peak = 0

  protected override onCreate(): void {
    this.title.set('Microphone level')
    this.foot.set('Starting...')
    this.container.registerSceneCleanup(() => { this.stopData?.(); void audioCapture.stopStream().catch(() => {}) })
    void this.begin()
  }

  private async begin(): Promise<void> {
    try {
      const sources = await audioCapture.sources()
      const source = sources.find(each => each.kind === 'glasses') ?? sources[0]
      if (!source) { this.foot.set('No microphone on offer · click: back'); note('Mic: no sources'); return }
      note(`Mic: ${sources.map(each => `${each.kind} ${each.channelId}`).join(', ')}; using ${source.kind} ${source.channelId}, ${source.sampleRate} Hz ${source.format}`)
      this.stopData = audioCapture.onBinaryData(frame => {
        this.frames += 1
        const bytes = frame.bytes
        let sum = 0, count = 0
        for (let at = 0; at + 1 < bytes.length; at += 2) {             // 16-bit samples, low byte first
          let sample = bytes[at] | (bytes[at + 1] << 8)
          if (sample > 32767) sample -= 65536
          sum += sample * sample; count += 1
        }
        const level = count ? Math.min(1, Math.sqrt(sum / count) / 6000) : 0
        this.peak = Math.max(level, this.peak * 0.97)
        const now = Date.now()
        if (now - this.drawnAt < 100) return
        this.drawnAt = now
        this.meter.update(draft => { draft.level = level; draft.peak = this.peak })
        if (this.frames % 20 === 0) this.foot.set(`${this.frames} sound packets · speak or clap · click: back`)
      })
      await audioCapture.startStream({sources: [source], mode: 'independent', onSourceLoss: 'stopAll', delivery: 'binary'})
      this.foot.set('Listening · speak or clap · click: back')
    } catch (error) {
      this.foot.set(`Didn't work: ${reason(error)}`)
      note(`Mic failed: ${reason(error)}`)
    }
  }

  protected override content(): UI {
    return (
      Custom({
        bind: this.meter,
        draw: ({canvas, rect, context}) => {
          if (!rect) return
          const left = rect.x + 10, top = rect.y + 55, wide = rect.width - 20
          canvas.drawRect({color: GREEN, style: 'stroke', strokeWidth: 2}, left, top, wide, 40, 6)
          canvas.drawRect({color: GREEN, style: 'fill'}, left + 4, top + 4, Math.max(2, (wide - 8) * context.level), 32, 4)
          const mark = left + 4 + (wide - 8) * context.peak
          canvas.drawLine({color: GREEN, style: 'stroke', strokeWidth: 3}, mark, top - 8, mark, top + 48)
        },
      }).style({width: 508, height: 150})
    )
  }
}

/**
 * A way round canvas drawing, if that stays unreliable: an animation of a line turning, not played but
 * set to whichever frame matches the lean of the head. If this follows the head, needles and gauges can
 * be built the same way.
 */
export class TiltScene extends TestScene {
  private readonly player = lottieController()
  private lease: IMULease | undefined
  private lean = 0
  private setAt = 0
  private sets = 0
  private since = 0

  protected override onCreate(): void {
    this.title.set('Tilt (animation set by your head)')
    this.foot.set('Lean your head left and right · click: back')
    this.container.registerSceneCleanup(() => { void this.lease?.stop().catch(() => {}); this.lease = undefined })
    void this.begin()
  }

  private async begin(): Promise<void> {
    try {
      const caps = await sensors.imu.capabilities({target: 'glasses'})
      if (!caps.available || !caps.components.includes('accelerometer')) { this.foot.set('No motion data · click: back'); return }
      this.since = Date.now()
      this.lease = await sensors.imu.start({target: 'glasses', components: ['accelerometer'], frequencyHz: Math.min(25, caps.maxFrequencyHz || 25),
        coordinateFrame: caps.coordinateFrames.includes('device') ? 'device' : 'sensor'})
      note('Tilt test started: the line should lean as the head does')
    } catch (error) {
      this.foot.set(`Didn't work: ${reason(error)}`)
      note(`Tilt failed: ${reason(error)}`)
    }
  }

  protected override onMotion(event: IMUEvent): void {
    const a = event.accelerometer
    if (!a) return
    const roll = Math.atan2(a.x, a.z) * 180 / Math.PI
    this.lean += (roll - this.lean) * 0.3
    const now = Date.now()
    if (now - this.setAt < 100) return                                   // ten changes a second
    this.setAt = now
    this.sets += 1
    // the animation runs from 45 degrees one way to 45 the other
    this.player.seek(Math.min(1, Math.max(0, (this.lean + 45) / 90)))
    if (this.sets % 20 === 0) this.foot.set(`Lean ${Math.round(this.lean)} deg · ${Math.round(this.sets * 1000 / Math.max(1, now - this.since))} changes/s · click: back`)
  }

  protected override onError(error: Error): void { note(`Tilt page error: ${reason(error)}`); this.title.set(`Tilt failed: ${reason(error)}`) }

  protected override content(): UI {
    return Lottie({res: '@tilt.json', autoplay: false, loop: false, fit: 'fit', controller: this.player}).style({width: 400, height: 150})
  }
}
