import {appContext} from 'rapp'
import {GlassesScene} from './GlassesScene'
import {KeyTestScene} from './KeyTestScene'
import {PhoneScene} from './PhoneScene'
import {note, reason, scenes} from './lab'

export async function main(_argv: string[]) {
  scenes.main = () => appContext.runScene(GlassesScene, {on: 'glasses'}).catch(error => note(`Glasses page failed: ${reason(error)}`))
  scenes.keyTest = () => appContext.runScene(KeyTestScene, {on: 'glasses'}).catch(error => note(`Key test failed: ${reason(error)}`))
  await appContext.runScene(PhoneScene, {on: 'phone'}).catch(error => note(`Phone page failed: ${reason(error)}`))
  await scenes.main()
}
