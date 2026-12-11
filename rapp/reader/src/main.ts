import {appContext} from 'rapp'
import {GlassesScene} from './GlassesScene'
import {PhoneScene} from './PhoneScene'
import {restore} from './reader'

export async function main(_argv: string[]) {
  await restore().catch(() => {})
  await appContext.runScene(PhoneScene, {on: 'phone'}).catch(() => {})
  await appContext.runScene(GlassesScene, {on: 'glasses'}).catch(() => {})
}
