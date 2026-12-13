import {Button, Column, Scroll, Space, Text, TextField, UIScene, state, type Size, type UI} from 'rapp'
import {aiReport, autoLabel, copy, forgetKey, heard, insightList, keyDraft, keyLabel, listenLabel, makeRecap, micLabel, modelLabel, newCall, notes, recap, recapNote,
  saveKey, status, toggleAuto, toggleListening, toggleMic, toggleModel, ask} from './pilot'

const colors = {text: 0xe6e6e6, muted: 0x8fa39b}

/** The phone side: the key, start and stop, what it's hearing, and the recap afterwards. */
export class PhoneScene extends UIScene {
  private readonly width = state(360)
  private readonly height = state(700)
  private readonly inner = state(328)

  protected override onResize(size: Size): void {
    super.onResize(size)
    this.width.set(size.width)
    this.height.set(size.height)
    this.inner.set(Math.max(120, size.width - 32))
  }

  private label(text: string): UI { return Text({str: text}).style({width: this.inner, fontSize: 14, textColor: colors.muted}) }
  private shown(text: typeof status, size = 14): UI { return Text({str: text}).style({width: this.inner, fontSize: size, textColor: colors.text}) }
  private button(text: string | typeof status, kind: 'primary' | 'secondary', act: () => void): UI {
    return Button({label: text}).design({kind}).style({width: this.inner, height: 46}).onClick(act)
  }

  protected override buildContent(): UI {
    return Scroll({}, [
      Column({}, [
        Text({str: 'CallPilot'}).style({width: this.inner, fontSize: 22, textColor: colors.text}),
        Space(6),
        this.label('Listens to a call or meeting and puts one short, useful thing at a time in your glasses: an answer, a question to ask, a point to make, or something to watch. On the glasses, click the crown to ask for one now; turn it to page and to look back at earlier ones.'),
        Space(14),
        this.shown(status, 15),
        Space(8),
        this.button(listenLabel, 'primary', () => toggleListening()),
        Space(8),
        this.button('Ask for an insight now', 'secondary', () => { void ask(null, true) }),
        Space(8),
        this.shown(aiReport, 13),
        Space(16),
        this.label('Background for this call (who is on it, what you want from it). Optional.'),
        Space(6),
        TextField({bind: notes, placeholder: 'e.g. Budget review with the CFO. I want approval for two hires.', multiline: true, minLines: 3, maxLines: 8}).design({}).style({width: this.inner}),
        Space(16),
        this.button(micLabel, 'secondary', () => toggleMic()),
        Space(6),
        this.button(modelLabel, 'secondary', () => toggleModel()),
        Space(6),
        this.button(autoLabel, 'secondary', () => toggleAuto()),
        Space(16),
        this.label('Your Anthropic API key. It is kept in this mini-app\'s storage on this phone and sent only to api.anthropic.com.'),
        Space(6),
        this.shown(keyLabel),
        Space(6),
        TextField({bind: keyDraft, placeholder: 'Paste your key here', obscureText: true}).design({}).style({width: this.inner}),
        Space(6),
        this.button('Save the key', 'secondary', () => saveKey()),
        Space(6),
        this.button('Forget the key', 'secondary', () => forgetKey()),
        Space(20),
        this.label('Insights so far (newest first)'),
        Space(6),
        this.shown(insightList),
        Space(16),
        this.label('Last things heard'),
        Space(6),
        this.shown(heard, 13),
        Space(20),
        this.button('Write a recap', 'primary', () => { void makeRecap() }),
        Space(6),
        this.shown(recapNote, 13),
        Space(6),
        this.shown(recap),
        Space(8),
        this.button('Copy the recap', 'secondary', () => { void copy('recap') }),
        Space(6),
        this.button('Copy the whole transcript', 'secondary', () => { void copy('transcript') }),
        Space(16),
        this.button('Clear for a new call', 'secondary', () => newCall()),
        Space(24),
      ]).style({width: this.width, padding: 16}),
    ]).style({width: this.width, height: this.height, background: 0x000000})
  }
}
