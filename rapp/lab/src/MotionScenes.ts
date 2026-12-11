import {Custom, Lottie, State, lottieController, sensors, state, timers, type IMUEvent, type IMULease, type UI} from 'rapp'
import {TestScene} from './TestScene'
import {note, reason} from './lab'

const GREEN = 0xff44ff66

/** Starts head-motion data from the glasses and stops it when the page goes. */
abstract class MotionScene extends TestScene {
  private lease: IMULease | undefined
  protected samples = 0
  protected since = 0

  protected override onCreate(): void {
    this.container.registerSceneCleanup(() => { void this.lease?.stop().catch(() => {}); this.lease = undefined })
    void this.begin()
  }

  private async begin(): Promise<void> {
    try {
      const caps = await sensors.imu.capabilities({target: 'glasses'})
      if (!caps.available || caps.components.length === 0) { this.body.set('The glasses offer no motion data.'); note('Motion: none on offer'); return }
      const wanted = caps.components.filter(name => name !== 'magnetometer')
      this.since = Date.now()
      this.lease = await sensors.imu.start({target: 'glasses', components: wanted.length ? wanted : caps.components,
        frequencyHz: Math.min(50, caps.maxFrequencyHz || 25), coordinateFrame: caps.coordinateFrames.includes('device') ? 'device' : 'sensor'})
      note(`Motion: ${caps.components.join('+')} up to ${caps.maxFrequencyHz} Hz; running at ${this.lease.frequencyHz} Hz (${this.lease.source})`)
    } catch (error) {
      this.body.set(`Didn't work: ${reason(error)}`)
      note(`Motion failed: ${reason(error)}`)
    }
  }

  protected rate(): number { return Math.round(this.samples * 1000 / Math.max(1, Date.now() - this.since)) }

  /** Which way is down, from gravity: tilt forward or back, and lean left or right, in degrees. */
  protected static tilt(event: IMUEvent): {pitch: number; roll: number} | undefined {
    const a = event.accelerometer
    if (!a) return undefined
    return {pitch: Math.atan2(a.y, Math.sqrt(a.x * a.x + a.z * a.z)) * 180 / Math.PI, roll: Math.atan2(a.x, a.z) * 180 / Math.PI}
  }
}

const AXES = ['x', 'y', 'z'] as const

/**
 * Head angles without assuming how the sensor sits in the frame. The first half second, with the head
 * held still, says which way is down and counts as level. Which of the other two directions is "lean"
 * and which way is positive can't be told from that, so the crown steps through the four choices.
 */
abstract class AngleScene extends MotionScene {
  private sum = [0, 0, 0]
  private seen = 0
  private rest: number[] | undefined
  private down = 0
  private choice = 2                                                    // right for these glasses: down is x, lean shows on z
  protected abstract readonly name: string

  protected angles(event: IMUEvent): {roll: number; pitch: number} | undefined {
    const a = event.accelerometer
    if (!a) return undefined
    const now = [a.x, a.y, a.z]
    if (!this.rest) {
      for (let i = 0; i < 3; i++) this.sum[i] += now[i]
      this.seen += 1
      if (this.seen < 15) return undefined
      this.rest = this.sum.map(total => total / this.seen)
      this.down = [0, 1, 2].reduce((best, i) => Math.abs(this.rest![i]) > Math.abs(this.rest![best]) ? i : best, 0)
      note(`${this.name}: at rest the pull is ${this.rest.map(v => v.toFixed(1)).join(' ')}, so down is ${this.rest[this.down] < 0 ? '-' : '+'}${AXES[this.down]}`)
      this.say()
    }
    const others = [0, 1, 2].filter(i => i !== this.down)
    const side = others[this.choice >> 1], fore = others[1 - (this.choice >> 1)]
    const sign = this.choice & 1 ? -1 : 1
    const angle = (v: number[], i: number) => Math.atan2(v[i], Math.abs(v[this.down])) * 180 / Math.PI
    return {roll: sign * (angle(now, side) - angle(this.rest, side)), pitch: angle(now, fore) - angle(this.rest, fore)}
  }

  private say(): void {
    const others = [0, 1, 2].filter(i => i !== this.down)
    const words = `setting ${this.choice + 1} of 4 (lean read from ${this.choice & 1 ? '-' : '+'}${AXES[others[this.choice >> 1]]})`
    this.foot.set(`${words} · turn: try the next · click: back`)
    note(`${this.name}: ${words}`)
  }

  protected override onTurn(by: number): void {
    if (!this.rest) return
    this.choice = (this.choice + by + 4) % 4
    this.say()
  }
}

/** The numbers as they arrive. */
export class MotionNumbersScene extends MotionScene {
  private shownAt = 0

  protected override onCreate(): void {
    this.title.set('Head motion')
    this.body.set('Asking the glasses for motion...')
    super.onCreate()
  }

  protected override onMotion(event: IMUEvent): void {
    this.samples += 1
    const now = Date.now()
    if (now - this.shownAt < 250) return
    this.shownAt = now
    const parts: string[] = []
    const tilt = MotionScene.tilt(event), a = event.accelerometer, g = event.gyroscope
    if (tilt && a) parts.push(`Tilt ${Math.round(tilt.pitch)} deg, lean ${Math.round(tilt.roll)} deg`, `Accel ${a.x.toFixed(1)} ${a.y.toFixed(1)} ${a.z.toFixed(1)}`)
    if (g) parts.push(`Turn ${g.x.toFixed(2)} ${g.y.toFixed(2)} ${g.z.toFixed(2)}`)
    parts.push(`${this.rate()} samples a second (${event.coordinateFrame} frame)`)
    this.body.set(parts.join('\n'))
  }

}

@State
class Horizon { roll = 0; pitch = 0; draws = 0 }

/** A drawn horizon line that leans and rises with the head: the first thing an instrument would need. */
export class LevelScene extends AngleScene {
  protected readonly name = 'Level'
  private readonly horizon = state(new Horizon())
  private draws = 0
  private smoothRoll = 0
  private smoothPitch = 0
  private wantRoll = 0
  private wantPitch = 0
  private clock: ReturnType<typeof timers.setInterval> | undefined
  private clockSince = 0

  protected override onCreate(): void {
    this.title.set('Level (drawn, follows your head)')
    this.foot.set('Hold your head level and still for a moment...')
    super.onCreate()
  }

  // Motion arrives in bursts, a few times a second, so the line is moved by a steady clock that eases
  // towards the latest reading instead of jumping each time a burst lands.
  protected override onMotion(event: IMUEvent): void {
    this.samples += 1
    const tilt = this.angles(event)
    if (!tilt) return
    this.wantRoll = tilt.roll
    this.wantPitch = tilt.pitch
    if (this.clock !== undefined) return
    this.clock = timers.setInterval(() => {
      this.smoothRoll += (this.wantRoll - this.smoothRoll) * 0.25
      this.smoothPitch += (this.wantPitch - this.smoothPitch) * 0.25
      this.draws += 1
      this.horizon.update(draft => { draft.roll = this.smoothRoll; draft.pitch = this.smoothPitch; draft.draws = this.draws })
      if (this.draws === 150) note(`Level: ${this.rate()} samples a second in, ${Math.round(150000 / Math.max(1, Date.now() - this.clockSince))} redraws a second asked`)
    }, 33)
    this.clockSince = Date.now()
    this.container.registerSceneCleanup(() => { if (this.clock !== undefined) timers.clearInterval(this.clock); this.clock = undefined })
  }

  protected override content(): UI {
    return (
      Custom({
        bind: this.horizon,
        draw: ({canvas, rect, context}) => {
          if (!rect) return
          const cx = rect.x + rect.width / 2, cy = rect.y + rect.height / 2
          const lean = context.roll * Math.PI / 180
          const rise = Math.max(-60, Math.min(60, context.pitch * 2))
          const reach = 180, dx = Math.cos(lean) * reach, dy = Math.sin(lean) * reach
          canvas.drawLine({color: GREEN, style: 'stroke', strokeWidth: 3}, cx - dx, cy + rise - dy, cx + dx, cy + rise + dy)
          // fixed marks for where level is
          canvas.drawLine({color: GREEN, style: 'stroke', strokeWidth: 2}, cx - 230, cy, cx - 200, cy)
          canvas.drawLine({color: GREEN, style: 'stroke', strokeWidth: 2}, cx + 200, cy, cx + 230, cy)
          canvas.drawCircle({color: GREEN, style: 'stroke', strokeWidth: 2}, cx, cy, 6)
        },
      }).style({width: 508, height: 150})
    )
  }
}

/**
 * A way round canvas drawing where it is unreliable: an animation of a line turning, not played but set
 * to whichever frame matches the lean of the head. If this follows the head, needles and gauges can be
 * built the same way.
 */
export class TiltScene extends AngleScene {
  protected readonly name = 'Tilt'
  private readonly player = lottieController()
  private lean = 0
  private setAt = 0

  protected override onCreate(): void {
    this.title.set('Tilt (animation set by your head)')
    this.foot.set('Hold your head level and still for a moment...')
    super.onCreate()
  }

  protected override onMotion(event: IMUEvent): void {
    this.samples += 1
    const tilt = this.angles(event)
    if (!tilt) return
    this.lean += (tilt.roll - this.lean) * 0.3
    const now = Date.now()
    if (now - this.setAt < 100) return                                   // ten changes a second
    this.setAt = now
    // the animation runs from 45 degrees one way to 45 the other
    this.player.seek(Math.min(1, Math.max(0, (this.lean + 45) / 90)))
  }

  protected override onError(error: Error): void { note(`Tilt page error: ${reason(error)}`); this.title.set(`Tilt failed: ${reason(error)}`) }

  protected override content(): UI {
    return Lottie({res: '@tilt.json', autoplay: false, loop: false, fit: 'fit', controller: this.player}).style({width: 400, height: 150})
  }
}
