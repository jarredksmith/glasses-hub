import {appContext, type UISceneConstructor} from 'rapp'
import {CameraScene, PhotoScene, prepareCamera, preparePhoto} from './CameraScenes'
import {AnimScene, DrawScene, MicScene, VideoScene} from './DrawScenes'
import {KeyTestScene} from './KeyTestScene'
import {MenuScene} from './MenuScene'
import {LevelScene, MotionNumbersScene} from './MotionScenes'
import {PhoneScene} from './PhoneScene'
import {InfoScene, NetScene, SpeechScene} from './ReportScenes'
import {note, noteFirst, pages, reason, restoreLog} from './lab'

function show(name: string, scene: UISceneConstructor, before?: () => Promise<void>): void {
  pages[name] = async () => {
    try {
      if (name !== 'menu') await noteFirst(`Opening the ${name} test`)
      if (before) await before()
      await appContext.runScene(scene, {on: 'glasses'})
    } catch (error) {
      note(`${name} page failed to open: ${reason(error)}`)
      if (name !== 'menu') await appContext.runScene(MenuScene, {on: 'glasses'}).catch(() => {})
    }
  }
}

export async function main(_argv: string[]) {
  await restoreLog()
  show('menu', MenuScene)
  show('keys', KeyTestScene)
  show('motion', MotionNumbersScene)
  show('level', LevelScene)
  show('draw', DrawScene)
  show('video', VideoScene)
  show('camera', CameraScene, prepareCamera)
  show('photo', PhotoScene, preparePhoto)
  show('mic', MicScene)
  show('speech', SpeechScene)
  show('anim', AnimScene)
  show('net', NetScene)
  show('info', InfoScene)
  await appContext.runScene(PhoneScene, {on: 'phone'}).catch(error => note(`Phone page failed: ${reason(error)}`))
  await pages.menu()
}
