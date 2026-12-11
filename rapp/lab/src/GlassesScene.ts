import {
  Button, Column, IMUEvent, KeyEvent, Row, Space, Text, TouchEvent, UIScene, audioCapture, sensors,
  speechRecognition, state, type IMULease, type InputEvent, type Size, type UI,
} from 'rapp'
import {note, reason, scenes} from './lab'

const colors = {background: 0x000000, text: 0xe6e6e6, muted: 0x8fa39b, accent: 0x02c28d}
type Mode = 'keys' | 'motion' | 'speech' | 'info'

/** Four small tests of what a mini-app can really do on these glasses. */
export class GlassesScene extends UIScene {
  private readonly width = state(540)
  private readonly height = state(220)
  private readonly inner = state(508)
  private readonly title = state('Glasses Hub Lab')
  private readonly body = state('Move with the crown, press to choose a test.')
  private readonly foot = state('No input yet')
  private mode: Mode = 'keys'
  private size = {width: 540, height: 220}
  private readonly inputs: string[] = []
  private lease: IMULease | undefined
  private samples = 0
  private shownAt = 0
  private countFrom = 0
  private speech = ''
  private stops: Array<() => void> = []

  protected override onCreate(): void {
    this.container.registerSceneCleanup(() => {
      for (const stop of this.stops) stop()
      void this.lease?.stop()
      if (this.speech) void speechRecognition.cancel(this.speech)
    })
    this.stops.push(sensors.imu.onStopped(stopped => {
      note(`Motion stopped: ${stopped.reason}`)
      this.lease = undefined
      if (this.mode === 'motion') this.body.set(`Motion stopped: ${stopped.reason}`)
    }))
    this.stops.push(speechRecognition.onResult(result => {
      if (result.sessionId !== this.speech && this.speech) return
      if (this.mode === 'speech') this.body.set(result.text || '...')
      if (result.isFinal) note(`Heard: ${result.text}`)
    }))
    this.stops.push(speechRecognition.onError(error => {
      note(`Speech error ${error.code}: ${error.message}`)
      if (this.mode === 'speech') this.body.set(`Speech error ${error.code}: ${error.message}`)
      this.speech = ''
    }))
    this.stops.push(speechRecognition.onState(session => {
      if (this.mode === 'speech') this.foot.set(`Speech: ${session.state} (${session.source})`)
      if (session.state === 'completed' || session.state === 'cancelled') this.speech = ''
    }))
  }

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.size = {width: size.width, height: size.height}
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
    note(`Glasses screen: ${size.width} x ${size.height}`)
  }

  protected override onInputEvent(event: InputEvent): void {
    if (event instanceof IMUEvent) { this.motion(event); return }
    let line = ''
    if (event instanceof KeyEvent) {
      line = `Key ${event.code}${event.key ? ` "${event.key}"` : ''}${event.repeat ? ' (held)' : ''}`
    } else if (event instanceof TouchEvent) {
      if (event.phase === 'move') return
      line = `Touch ${event.phase} at ${Math.round(event.x)},${Math.round(event.y)}`
    } else {
      line = `Input: ${event.type}`
    }
    note(line)
    this.inputs.unshift(line)
    this.inputs.length = Math.min(this.inputs.length, 4)
    this.foot.set(line)
    if (this.mode === 'keys') this.body.set(this.inputs.join('\n'))
  }

  private motion(event: IMUEvent): void {
    this.samples += 1
    const now = Date.now()
    if (now - this.shownAt < 250 || this.mode !== 'motion') return
    const rate = this.countFrom ? Math.round(this.samples * 1000 / Math.max(1, now - this.countFrom)) : 0
    this.shownAt = now
    const a = event.accelerometer, g = event.gyroscope
    const parts: string[] = []
    if (a) {
      // which way is down, from gravity: a rough tilt forward/back and left/right
      const pitch = Math.round(Math.atan2(a.y, Math.sqrt(a.x * a.x + a.z * a.z)) * 180 / Math.PI)
      const roll = Math.round(Math.atan2(a.x, a.z) * 180 / Math.PI)
      parts.push(`Tilt ${pitch} deg, lean ${roll} deg`)
      parts.push(`Accel ${a.x.toFixed(1)} ${a.y.toFixed(1)} ${a.z.toFixed(1)}`)
    }
    if (g) parts.push(`Turn ${g.x.toFixed(2)} ${g.y.toFixed(2)} ${g.z.toFixed(2)}`)
    this.body.set(parts.join('\n') || 'Samples arriving with no values')
    this.foot.set(`${rate} samples a second, frame: ${event.coordinateFrame}`)
  }

  private async leave(): Promise<void> {
    const lease = this.lease
    this.lease = undefined
    if (lease) await lease.stop().catch(() => {})
    const session = this.speech
    this.speech = ''
    if (session) await speechRecognition.cancel(session).catch(() => {})
  }

  private async show(mode: Mode): Promise<void> {
    await this.leave()
    this.mode = mode
    try {
      if (mode === 'keys') {
        // the buttons on this page swallow crown turns to move the highlight, so the test runs on a bare page
        this.title.set('Keys and touch')
        this.body.set('Opening the key test...')
        await scenes.keyTest?.()
      } else if (mode === 'motion') {
        this.title.set('Head motion')
        this.body.set('Asking the glasses for motion...')
        const caps = await sensors.imu.capabilities({target: 'glasses'})
        note(`Glasses motion: ${caps.available ? caps.components.join('+') : 'none'}, ${caps.source}, up to ${caps.maxFrequencyHz} Hz, frames ${caps.coordinateFrames.join('/')}`)
        if (!caps.available || caps.components.length === 0) { this.body.set('The glasses offer no motion data to apps.'); return }
        const wanted = caps.components.filter(name => name !== 'magnetometer')
        const frame = caps.coordinateFrames.includes('device') ? 'device' : 'sensor'
        this.samples = 0
        this.countFrom = Date.now()
        this.lease = await sensors.imu.start({target: 'glasses', components: wanted.length ? wanted : caps.components,
          frequencyHz: Math.min(25, caps.maxFrequencyHz || 25), coordinateFrame: frame})
        note(`Motion started at ${this.lease.frequencyHz} Hz (${this.lease.source})`)
        this.body.set('Started. Move your head.')
      } else if (mode === 'speech') {
        this.title.set('Speech to text')
        const caps = await speechRecognition.capabilities()
        note(`Speech: ${caps.available ? 'available' : 'not available'}, sources ${caps.sources.join('/') || 'none'}, live ${caps.streaming}, limit ${Math.round(caps.maxDurationMs / 1000)} s`)
        if (!caps.available) { this.body.set('Speech recognition is not available here.'); return }
        const source = caps.sources.includes('glasses') ? 'glasses' : caps.defaultSource
        this.body.set(`Listening through the ${source} microphone. Say something.`)
        const session = await speechRecognition.start({source, language: 'en-US'})
        this.speech = session.sessionId
      } else {
        this.title.set('What this setup offers')
        const found: string[] = [`Screen ${this.size.width} x ${this.size.height}`]
        const motion = await sensors.imu.capabilities({target: 'glasses'}).catch(error => { note(`Motion check failed: ${reason(error)}`); return undefined })
        found.push(motion?.available ? `Motion: ${motion.components.join(', ')}` : 'Motion: none')
        const speech = await speechRecognition.capabilities().catch(error => { note(`Speech check failed: ${reason(error)}`); return undefined })
        found.push(speech?.available ? `Speech: ${speech.sources.join(', ')}` : 'Speech: none')
        const mics = await audioCapture.sources().catch(error => { note(`Microphone check failed: ${reason(error)}`); return [] })
        found.push(mics.length ? `Mics: ${mics.map(mic => `${mic.kind} ${mic.channelId}`).join(', ')}` : 'Mics: none')
        for (const line of found) note(line)
        this.body.set(found.join('\n'))
      }
    } catch (error) {
      note(`${mode} failed: ${reason(error)}`)
      this.body.set(`Didn't work: ${reason(error)}`)
    }
  }

  private tab(label: string, mode: Mode): UI {
    return Button({label}).design({kind: 'secondary'}).style({width: 118, height: 36, borderRadius: 10})
      .onClick(() => { void this.show(mode) })
  }

  protected override buildContent(): UI {
    this.setFocusWrapEnabled(true)
    return Column({}, [
      Row({}, [this.tab('Key test', 'keys'), Space(8), this.tab('Motion', 'motion'), Space(8), this.tab('Speech', 'speech'), Space(8), this.tab('Info', 'info')]),
      Space(8),
      Text({str: this.title, maxLines: 1}).style({width: this.inner, height: 24, fontSize: 18, textColor: colors.accent}),
      Text({str: this.body, maxLines: 4}).style({width: this.inner, height: 92, fontSize: 17, textColor: colors.text}),
      Space(4),
      Text({str: this.foot, maxLines: 1}).style({width: this.inner, height: 20, fontSize: 13, textColor: colors.muted}),
    ]).style({width: this.width, height: this.height, padding: 16, background: colors.background})
  }
}
