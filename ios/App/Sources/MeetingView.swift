import SwiftUI
import HubCore

/// The Meeting assist page: start and stop, what the AI is told to do, what listens, and whose AI answers.
struct MeetingSettings: View {
    @EnvironmentObject private var model: HubModel

    var body: some View {
        Section {
            Button(model.meetingOn ? "Stop listening" : "Start listening") {
                if !model.meetingOn { model.program = .meeting }
                model.toggleMeeting()
            }
            if model.meetingOn {
                Button("Ask for help now") { model.askMeeting(nil) }.disabled(model.meetingBusy)
            }
            if model.meetingBusy { HStack { ProgressView(); Text("Thinking…").foregroundStyle(.secondary) } }
            if !model.meeting.answer.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if !model.meeting.asked.isEmpty { Text(model.meeting.asked).font(.caption).foregroundStyle(.secondary) }
                    Text(model.meeting.answer)
                }
                Button("Clear the answer") { model.clearMeetingAnswer() }
            }
            if !model.meetingNote.isEmpty { Text(model.meetingNote).font(.footnote).foregroundStyle(.secondary) }
        } footer: {
            Text("Put the phone where it can hear the room. Answers appear on the glasses. On the glasses: click to start, and click again any time to ask for help with what was just said; turn the crown to page through a long answer.\n\nIt can't tell voices apart, so it also answers questions you ask yourself.")
        }
        Section {
            TextEditor(text: $model.meetingPrompt).frame(minHeight: 110)
            if model.meetingPrompt != MeetingAssist.defaultPrompt {
                Button("Put the standard prompt back") { model.meetingPrompt = MeetingAssist.defaultPrompt }
            }
        } header: { Text("What the AI should do") } footer: {
            Text("Write this your way: a sales coach, an interviewer's helper, a fact checker, a negotiator. The length limit and plain-text rule are added for you.")
        }
        Section {
            TextEditor(text: $model.meetingNotes).frame(minHeight: 80)
        } header: { Text("Background (optional)") } footer: {
            Text("Things it should know: who you are, what you sell, prices, who's in the meeting, your goal for it.")
        }
        Section {
            Toggle("Answer questions by itself", isOn: $model.meetingAuto)
            Picker("Answer length", selection: $model.meetingWords) {
                Text("Very short (20 words)").tag(20)
                Text("Short (40 words)").tag(40)
                Text("Medium (70 words)").tag(70)
                Text("Long (120 words)").tag(120)
            }
        } footer: {
            Text("Off, it only answers when you click on the glasses or tap Ask for help now, which costs less and interrupts less.")
        }
        Section {
            Picker("Meeting language", selection: $model.meetingLanguage) { ForEach(TranslateLanguage.all) { Text($0.label).tag($0.speech) } }
            Picker("Listen with", selection: $model.meetingEars) {
                Text("This iPhone").tag("device")
                Text("Soniox").tag("soniox")
            }
            if model.meetingEars == "soniox" {
                SecureField("Soniox API key", text: $model.sonioxKey).textInputAutocapitalization(.never).autocorrectionDisabled()
            }
        } header: { Text("Listening") } footer: {
            Text("This iPhone turns speech into text on the phone and is free. Soniox is more accurate, copes with more languages and adds punctuation, which helps it spot questions; it needs your Soniox key and sends the audio to Soniox.")
        }
        Section {
            Picker("Answers from", selection: $model.meetingProvider) {
                Text("OpenAI").tag("openai")
                Text("Anthropic (Claude)").tag("anthropic")
            }
            if model.meetingProvider == "openai" {
                SecureField("OpenAI API key", text: $model.openaiKey).textInputAutocapitalization(.never).autocorrectionDisabled()
                LabeledContent("Model") {
                    TextField(HubModel.openaiDefault, text: $model.openaiModel).multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            } else {
                SecureField("Anthropic API key", text: $model.aiKey).textInputAutocapitalization(.never).autocorrectionDisabled()
                LabeledContent("Model") {
                    TextField("claude-haiku-5-5", text: $model.aiModel).multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            }
        } header: { Text("AI") } footer: {
            Text("Uses your own API key, kept in this iPhone's Keychain. Each answer sends the last few minutes of the transcript, your prompt and your background notes to the AI company you chose, and costs a fraction of a cent. A small, fast model is best here: a slow one answers after the moment has passed.\n\nTell people before you transcribe a meeting. In some places everyone has to agree.")
        }
    }
}
