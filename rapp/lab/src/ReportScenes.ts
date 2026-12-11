import {audioCapture, fetch, location, media, sensors, speechRecognition, type UI} from 'rapp'
import {TestScene} from './TestScene'
import {note, reason} from './lab'

/** Speech to text through the glasses' microphone. */
export class SpeechScene extends TestScene {
  private session = ''
  private stops: Array<() => void> = []

  protected override onCreate(): void {
    this.title.set('Speech to text')
    this.body.set('Starting...')
    this.stops.push(speechRecognition.onResult(result => {
      this.body.set(result.text || '...')
      if (result.isFinal) note(`Heard: ${result.text}`)
    }))
    this.stops.push(speechRecognition.onError(error => { this.body.set(`Speech error ${error.code}: ${error.message}`); note(`Speech error ${error.code}: ${error.message}`) }))
    this.stops.push(speechRecognition.onState(now => { this.foot.set(`${now.state} (${now.source}) · click: back`) }))
    this.container.registerSceneCleanup(() => {
      for (const stop of this.stops) stop()
      if (this.session) void speechRecognition.cancel(this.session).catch(() => {})
    })
    void this.begin()
  }

  private async begin(): Promise<void> {
    try {
      const caps = await speechRecognition.capabilities()
      note(`Speech: ${caps.available ? 'available' : 'not available'}, sources ${caps.sources.join('/') || 'none'}, live ${caps.streaming}, limit ${Math.round(caps.maxDurationMs / 1000)} s`)
      if (!caps.available) { this.body.set('Speech recognition is not available here.'); return }
      const source = caps.sources.includes('glasses') ? 'glasses' : caps.defaultSource
      this.body.set(`Listening through the ${source} microphone. Say something.`)
      this.session = (await speechRecognition.start({source, language: 'en-US'})).sessionId
    } catch (error) {
      this.body.set(`Didn't work: ${reason(error)}`)
      note(`Speech failed: ${reason(error)}`)
    }
  }

}

/** The internet and the phone's location, through the app. */
export class NetScene extends TestScene {
  protected override onCreate(): void {
    this.title.set('Internet and location')
    this.body.set('Trying...')
    void this.begin()
  }

  private async begin(): Promise<void> {
    const found: string[] = []
    try {
      const started = Date.now()
      // this service turns away requests that don't say what is asking
      const reply = await fetch('https://api.github.com/zen', {headers: {'User-Agent': 'GlassesHubLab/0.5', 'Accept': 'text/plain'}})
      const text = (await reply.text()).slice(0, 60)
      found.push(`Internet: ${reply.status} in ${Date.now() - started} ms`, `"${text}"`)
    } catch (error) { found.push(`Internet failed: ${reason(error)}`) }
    this.body.set(found.join('\n'))
    try {
      const started = Date.now()
      const fix = await location.phone.getCurrentPosition({timeoutMs: 15000})
      // shown rounded: enough to prove it works without putting an address in a screenshot
      found.push(`Location: about ${fix.latitude.toFixed(1)}, ${fix.longitude.toFixed(1)} (to ${Math.round(fix.accuracyMeters ?? 0)} m) in ${Date.now() - started} ms`)
    } catch (error) { found.push(`Location failed: ${reason(error)}`) }
    for (const line of found) note(line)
    this.body.set(found.join('\n'))
  }

}

/** Everything this phone and pair of glasses say they offer. */
export class InfoScene extends TestScene {
  protected override onCreate(): void {
    this.title.set('What this setup offers')
    this.body.set('Asking...')
    void this.begin()
  }

  private async begin(): Promise<void> {
    const found: string[] = []
    const ask = async <T>(what: string, call: () => Promise<T>, say: (value: T) => string): Promise<void> => {
      try { found.push(`${what}: ${say(await call())}`) } catch (error) { found.push(`${what}: ${reason(error)}`) }
      this.body.set(found.slice(-6).join('\n'))
    }
    await ask('Motion', () => sensors.imu.capabilities({target: 'glasses'}), caps => caps.available ? `${caps.components.join(', ')} to ${caps.maxFrequencyHz} Hz` : 'none')
    await ask('Speech', () => speechRecognition.capabilities(), caps => caps.available ? caps.sources.join(', ') : 'none')
    await ask('Mics', () => audioCapture.sources(), mics => mics.length ? mics.map(mic => `${mic.kind} ${mic.channelId}`).join(', ') : 'none')
    await ask('Glasses camera', () => media.forTarget('glasses').capabilities(), caps => `live ${caps.liveCamera}, photo ${caps.takePhoto}`)
    await ask('Phone camera', () => media.forTarget('phone').capabilities(), caps => `live ${caps.liveCamera}, photo ${caps.takePhoto}`)
    await ask('Glasses location', () => location.glasses.capabilities(), caps => caps.available ? 'yes' : 'no')
    await ask('Light sensor', () => sensors.ambientLight({kind: 'glasses'}), sensor => sensor ? 'yes' : 'no')
    await ask('Pressure sensor', () => sensors.airPressure({kind: 'glasses'}), sensor => sensor ? 'yes' : 'no')
    await ask('Wear sensor', () => sensors.proximity({kind: 'glasses'}), sensor => sensor ? 'yes' : 'no')
    await ask('Compass', () => sensors.magnetometer({kind: 'glasses'}), sensor => sensor ? 'yes' : 'no')
    for (const line of found) note(line)
  }

}
