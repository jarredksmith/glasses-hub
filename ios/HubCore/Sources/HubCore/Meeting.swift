import Foundation

/// Meeting assist: keeps the last few minutes of what was said, spots questions, and shows an AI's short
/// answer a page at a time.
public struct MeetingAssist: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public var time: Double
        public var text: String
    }

    /// Finished sentences and phrases, oldest first.
    public private(set) var lines = [Line]()
    /// The phrase being spoken right now.
    public var partial = ""
    /// Words from a running transcript that haven't reached the end of a sentence yet.
    private var fragment = ""
    public private(set) var answer = ""
    /// What the answer on show was for.
    public private(set) var asked = ""
    public var page = 0

    /// How far back the AI is told about, in seconds.
    public static let memory = 900.0
    public static let defaultPrompt = "You are quietly helping me during a business meeting. Answer the question that was just asked, or give me the single most useful fact or point to make. Be specific and practical."

    public init() {}

    // MARK: Hearing

    /// Words that open a question in English, for speech that arrives without punctuation.
    private static let openers: Set<String> = ["what", "what's", "whats", "why", "how", "how's", "when", "where", "who", "who's", "which", "whose",
        "can", "could", "would", "should", "will", "do", "does", "did", "is", "are", "was", "were", "have", "has", "shall", "may"]

    public static func isQuestion(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last else { return false }
        if last == "?" || last == "\u{FF1F}" || last == "\u{061F}" { return true }
        if last == "." || last == "!" { return false }                 // punctuated, and not as a question
        let words = trimmed.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" })
        guard words.count >= 4, let first = words.first else { return false }
        return openers.contains(String(first))
    }

    private mutating func keep(_ text: String, at now: Double) {
        lines.append(Line(time: now, text: text))
        lines.removeAll { now - $0.time > MeetingAssist.memory }
        if lines.count > 400 { lines.removeFirst(lines.count - 400) }
    }

    /// A finished phrase from the phone's own speech recognition. Returns it when it is a question.
    public mutating func hear(_ phrase: String, at now: Double) -> String? {
        let text = phrase.split(whereSeparator: { $0 == " " || $0 == "\n" }).joined(separator: " ")
        partial = ""
        guard !text.isEmpty else { return nil }
        keep(text, at: now)
        return MeetingAssist.isQuestion(text) ? text : nil
    }

    /// What a running transcript gained since it was last looked at. The transcript only keeps its newest
    /// part, so the start of `new` may have dropped off since `old`.
    public static func added(old: String, new: String) -> String {
        if old.isEmpty { return new }
        if new.count >= old.count, new.hasPrefix(old) { return String(new.dropFirst(old.count)) }
        for length in [120, 40, 16] where old.count >= length {
            if let found = new.range(of: String(old.suffix(length)), options: .backwards) { return String(new[found.upperBound...]) }
        }
        return ""
    }

    /// More words from a running, punctuated transcript (the cloud service). Returns the questions that
    /// were completed by them.
    public mutating func stream(_ added: String, at now: Double) -> [String] {
        var questions = [String]()
        for ch in added {
            if ch == "\n" { fragment.append(" "); continue }
            fragment.append(ch)
            if ".?!\u{3002}\u{FF1F}\u{FF01}\u{061F}".contains(ch) {
                let sentence = fragment.split(separator: " ").joined(separator: " ")
                fragment = ""
                guard sentence.count > 1 else { continue }
                keep(sentence, at: now)
                if MeetingAssist.isQuestion(sentence) { questions.append(sentence) }
            }
        }
        if fragment.count > 400 {                                       // a long run with no full stop: keep it anyway
            keep(fragment.split(separator: " ").joined(separator: " "), at: now); fragment = ""
        }
        return questions
    }

    /// The newest part of what was said, for the AI: at most this many words.
    public func transcript(maxWords: Int = 350) -> String {
        var parts = lines.map(\.text)
        let open = (fragment + " " + partial).split(separator: " ").joined(separator: " ")
        if !open.isEmpty { parts.append(open) }
        var kept = [String](), count = 0
        for part in parts.reversed() {
            let words = part.split(separator: " ").count
            if count + words > maxWords, !kept.isEmpty { break }
            kept.append(part); count += words
        }
        return kept.reversed().joined(separator: "\n")
    }

    public var hasHeard: Bool { !lines.isEmpty || !partial.isEmpty || !fragment.isEmpty }

    // MARK: Asking

    /// The standing instructions for the AI: the wearer's prompt, their notes, and how to shape the reply.
    public static func system(prompt: String, notes: String, words: Int) -> String {
        let base = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        var out = base.isEmpty ? defaultPrompt : base
        let extra = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty { out += "\n\nBackground I've given you:\n" + extra }
        out += "\n\nYour reply is shown on a tiny display inside my glasses while I'm talking with people. Reply in at most \(words) words, in plain text with no markdown, lists or preamble. Reply in the language the meeting is in. The transcript comes from speech recognition, so expect wrong words and no speaker names. If there's nothing useful to add, reply with a single dash."
        return out
    }

    /// What to send as the request: the recent transcript, and the question when one was spotted.
    public func request(question: String?) -> String {
        let said = transcript()
        var out = "The last few minutes of the meeting:\n" + (said.isEmpty ? "(nothing heard yet)" : said) + "\n\n"
        if let question, !question.isEmpty { out += "Answer this question that was just asked: " + question }
        else { out += "Help me with what was just said: answer the latest question if there is one, otherwise give me the most useful point to make now." }
        return out
    }

    /// Takes the markdown and odd spacing out of an AI's reply.
    public static func tidy(_ reply: String) -> String {
        var text = reply.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "").replacingOccurrences(of: "`", with: "")
        text = text.components(separatedBy: "\n").map { line -> String in
            var line = line.trimmingCharacters(in: .whitespaces)
            while let first = line.first, "#>*-\u{2022}".contains(first), line.count > 1 { line = String(line.dropFirst()).trimmingCharacters(in: .whitespaces) }
            return line
        }.filter { !$0.isEmpty }.joined(separator: " ")
        return text.split(separator: " ").joined(separator: " ")
    }

    public mutating func show(_ reply: String, for question: String) {
        answer = MeetingAssist.tidy(reply); asked = question; page = 0
    }

    public mutating func clearAnswer() { answer = ""; asked = ""; page = 0 }

    public mutating func reset() { self = MeetingAssist() }

    // MARK: Showing

    /// The answer cut into screens. With more than one, the last row of each says which it is.
    public func pages(screen: Screen) -> [[String]] {
        let all = TextLayout.wrap(answer, width: screen.columns)
        guard all.count > screen.rows else { return all.isEmpty ? [] : [all] }
        let per = max(1, screen.rows - 1)
        let count = (all.count + per - 1) / per
        return (0..<count).map { i in Array(all[(i * per)..<min(all.count, (i + 1) * per)]) + ["\(i + 1)/\(count)"] }
    }

    public mutating func turn(_ by: Int, screen: Screen) {
        let count = pages(screen: screen).count
        page = count == 0 ? 0 : min(max(0, page + by), count - 1)
    }

    public func card(listening: Bool, thinking: Bool, note: String, screen: Screen) -> Card {
        if thinking {
            let about = asked.isEmpty ? [] : TextLayout.wrap(asked, width: screen.columns, maxLines: screen.rows - 1)
            return Card(["Thinking..."] + about)
        }
        let shown = pages(screen: screen)
        if !shown.isEmpty { return Card(shown[min(page, shown.count - 1)]) }
        if !note.isEmpty { return Card(["Meeting assist"] + TextLayout.wrap(note, width: screen.columns, maxLines: screen.rows - 1)) }
        guard listening else { return Card(["Meeting assist"] + TextLayout.wrap("Select to start listening.", width: screen.columns, maxLines: screen.rows - 1)) }
        // show the end of what it's hearing, so the wearer can tell it is following
        let latest = [lines.last?.text ?? "", fragment, partial].filter { !$0.isEmpty }.joined(separator: " ")
        if latest.isEmpty { return Card(["Meeting assist"] + TextLayout.wrap("Listening. Select: ask for help now.", width: screen.columns, maxLines: screen.rows - 1)) }
        let wrapped = TextLayout.wrap(latest, width: screen.columns)
        return Card(["Listening"] + Array(wrapped.suffix(max(1, screen.rows - 1))))
    }
}
