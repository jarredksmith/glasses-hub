import {Custom, State, sensors, state, type IMUEvent, type IMULease, type UI} from 'rapp'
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
export class LevelScene extends MotionScene {
  private readonly horizon = state(new Horizon())
  private drawnAt = 0
  private draws = 0
  private smoothRoll = 0
  private smoothPitch = 0

  protected override onCreate(): void {
    this.title.set('Level (drawn, follows your head)')
    this.foot.set('Tilt and lean your head · click: back')
    super.onCreate()
  }

  protected override onMotion(event: IMUEvent): void {
    this.samples += 1
    const tilt = MotionScene.tilt(event)
    if (!tilt) return
    this.smoothRoll += (tilt.roll - this.smoothRoll) * 0.3              // a little smoothing so it doesn't jitter
    this.smoothPitch += (tilt.pitch - this.smoothPitch) * 0.3
    const now = Date.now()
    if (now - this.drawnAt < 50) return                                  // at most 20 redraws a second
    this.drawnAt = now
    this.draws += 1
    this.horizon.update(draft => { draft.roll = this.smoothRoll; draft.pitch = this.smoothPitch; draft.draws = this.draws })
    if (this.draws % 20 === 0) this.foot.set(`${this.rate()} samples/s in, ${Math.round(this.draws * 1000 / Math.max(1, now - this.since))} redraws/s asked · click: back`)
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
