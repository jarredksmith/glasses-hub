import {Image, Video, media, type CameraSession, type MediaClient, type UI} from 'rapp'
import {TestScene} from './TestScene'
import {note, reason} from './lab'

/** The phone's camera, opened before the page is built so the page can be given its live picture. */
let client: MediaClient | undefined
let session: CameraSession | undefined
let problem = ''

async function closeCamera(): Promise<void> {
  const open = session, held = client
  session = undefined; client = undefined
  await open?.close().catch(() => {})
  await held?.close().catch(() => {})
}

export async function prepareCamera(): Promise<void> {
  await closeCamera()
  problem = ''
  try {
    const glasses = await media.forTarget('glasses').capabilities().catch(() => undefined)
    note(`Glasses media: ${glasses ? `live camera ${glasses.liveCamera}, photo ${glasses.takePhoto}, preview ${glasses.preview}` : 'no answer'}`)
    client = media.forTarget('phone')
    const caps = await client.capabilities()
    note(`Phone media: live camera ${caps.liveCamera}, photo ${caps.takePhoto}, preview ${caps.preview}`)
    if (!caps.liveCamera) { problem = 'The phone offers no live camera to apps.'; return }
    session = await client.openCamera({lens: 'back', width: 640, height: 360, framesPerSecond: 15})
    const source = await session.inspect().catch(() => session!.source)
    note(`Camera open: ${source.width}x${source.height} at up to ${source.framesPerSecond}/s, on the ${source.target}; local view ${source.localView}, frames ${source.frames}, outputs ${source.maxOutputs}`)
  } catch (error) {
    problem = `Couldn't open the phone camera: ${reason(error)}`
    note(problem)
  }
}

/** Tries to put the phone camera's live picture on the glasses. */
export class CameraScene extends TestScene {
  protected override onCreate(): void {
    this.title.set(session ? 'Live camera from the phone' : 'Live camera')
    this.body.set(problem || 'No camera.')
    this.foot.set(session ? 'Turn forward: preview on the phone · click: back' : 'Click: back')
    this.container.registerSceneCleanup(() => { void closeCamera() })
    if (session) note('Camera page built with the live picture: is it showing on the glasses?')
  }

  protected override onError(error: Error): void {
    note(`Camera page error: ${reason(error)}`)
    this.title.set(`Camera failed: ${reason(error)}`)
  }

  protected override onTurn(by: number): void {
    if (by < 0 || !session) return
    session.preview().then(() => note('Camera preview opened on the phone')).catch(error => note(`Phone preview failed: ${reason(error)}`))
  }

  protected override content(): UI {
    if (!session) return this.words()
    return Video({camera: session.ref, autoplay: true, fit: 'fit'}).style({width: 368, height: 150})
  }
}

/** A photo taken on the phone, copied to the glasses and shown there. */
let photo = ''
let photoNote = 'Taking a photo on the phone...'

export async function preparePhoto(): Promise<void> {
  photo = ''
  const phone = media.forTarget('phone')
  try {
    const asset = await phone.takePhoto()
    if (!asset) { photoNote = 'No photo was taken.'; note('Photo: cancelled'); return }
    note(`Photo taken: ${asset.width}x${asset.height}, ${Math.round(asset.sizeBytes / 1024)} KB`)
    const started = Date.now()
    photo = await media.copy(asset.ref, {to: 'glasses'})
    note(`Photo copied to the glasses in ${((Date.now() - started) / 1000).toFixed(1)} s`)
    await media.release(asset.ref).catch(() => {})
  } catch (error) {
    photoNote = `Photo didn't work: ${reason(error)}`
    note(photoNote)
  } finally {
    await phone.close().catch(() => {})
  }
}

export class PhotoScene extends TestScene {
  protected override onCreate(): void {
    this.title.set(photo ? 'Photo from the phone' : 'Photo')
    this.body.set(photoNote)
    if (photo) note('Photo page built: is the photo showing on the glasses?')
    this.container.registerSceneCleanup(() => { if (photo) void media.release(photo).catch(() => {}); photo = '' })
  }
  protected override onError(error: Error): void { note(`Photo page error: ${reason(error)}`); this.title.set(`Photo failed: ${reason(error)}`) }
  protected override content(): UI {
    if (!photo) return this.words()
    return Image({ref: photo, fit: 'fit'}).style({width: 368, height: 150})
  }
}
