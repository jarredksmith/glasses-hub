import {appContext} from 'rapp'
import {GlassesScene} from './GlassesScene'
import {PhoneScene} from './PhoneScene'
import {note, reason} from './lab'

export async function main(_argv: string[]) {
  await appContext.runScene(PhoneScene, {on: 'phone'}).catch(error => note(`Phone page failed: ${reason(error)}`))
  await appContext.runScene(GlassesScene, {on: 'glasses'}).catch(error => note(`Glasses page failed: ${reason(error)}`))
}
