import {appContext, type UISceneConstructor} from 'rapp'
import {CardScene, HiddenScene, SourcesScene, StoryScene} from './GlassesScenes'
import {PhoneScene} from './PhoneScene'
import {screens, start, tryStyles, type Mode} from './news'

const PAGES: Record<Mode, UISceneConstructor> = {list: CardScene, story: StoryScene, sources: SourcesScene, hidden: HiddenScene}

export async function main(_argv: string[]) {
  screens.show = mode => { void appContext.runScene(PAGES[mode], {on: 'glasses'}).catch(() => {}) }
  await start().catch(() => {})
  await appContext.runScene(PhoneScene, {on: 'phone'}).catch(() => {})
  await appContext.runScene(CardScene, {on: 'glasses'}).catch(() => {})
  void tryStyles().catch(() => {})
}
