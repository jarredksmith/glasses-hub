import Foundation

/// One line of a song and the moment it is sung, in seconds from the start of the recording.
public struct LyricLine: Equatable, Sendable {
    public var time: Double
    public var text: String
    public init(time: Double, text: String) { self.time = time; self.text = text }
}

/// A timed lyrics file (.lrc): lines such as `[01:02.50]words`, with a few optional tags about the song.
public struct LyricsFile: Equatable, Sendable {
    public var title = ""
    public var artist = ""
    public var lines = [LyricLine]()

    /// Reads "mm:ss", "mm:ss.xx" or "hh:mm:ss.xx". Nil when it isn't a time.
    static func seconds(_ stamp: String) -> Double? {
        let parts = stamp.replacingOccurrences(of: ",", with: ".").split(separator: ":", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count) else { return nil }
        var total = 0.0
        for (i, part) in parts.enumerated() {
            let last = i == parts.count - 1
            guard !part.isEmpty, part.allSatisfy({ $0.isNumber || (last && $0 == ".") }), let value = Double(part) else { return nil }
            total = total * 60 + value
        }
        return total
    }

    /// Takes the word-by-word timings some files carry (`<00:12.30>`) out of a line.
    static func plain(_ text: String) -> String {
        var out = "", skipping = false, held = ""
        for ch in text {
            if skipping {
                held.append(ch)
                if ch == ">" {
                    if seconds(String(held.dropFirst().dropLast())) == nil { out += held }   // not a timing: keep it
                    skipping = false; held = ""
                }
            } else if ch == "<" { skipping = true; held = "<" }
            else { out.append(ch) }
        }
        out += held
        return out.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    public static func parse(_ text: String) -> LyricsFile {
        var file = LyricsFile()
        var offset = 0.0
        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n") {
            var rest = Substring(raw.trimmingCharacters(in: .whitespaces))
            var times = [Double]()
            while rest.hasPrefix("["), let close = rest.firstIndex(of: "]") {
                let tag = String(rest[rest.index(after: rest.startIndex)..<close])
                if let time = seconds(tag) { times.append(time) }
                else if times.isEmpty, let colon = tag.firstIndex(of: ":") {
                    let name = tag[..<colon].lowercased(), value = tag[tag.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    switch name {
                    case "ti": file.title = value
                    case "ar": file.artist = value
                    case "offset": offset = (Double(value) ?? 0) / 1000        // milliseconds; a plus shows the words sooner
                    default: break
                    }
                } else { break }
                rest = rest[rest.index(after: close)...]
                rest = rest.drop(while: { $0 == " " })
            }
            guard !times.isEmpty else { continue }
            let words = plain(String(rest))
            for time in times { file.lines.append(LyricLine(time: time, text: words)) }
        }
        if offset != 0 { for i in file.lines.indices { file.lines[i].time = max(0, file.lines[i].time - offset) } }
        file.lines.sort { $0.time < $1.time }
        return file
    }
}

/// Follows a song by the clock, from a known place in it: where the phone heard it to be, or a start by hand.
public struct LyricsTracker: Sendable {
    public enum State: Equatable, Sendable { case waiting, running, held }

    public let lines: [LyricLine]
    public private(set) var state: State = .waiting
    /// The trip to the glasses takes a moment; lines are shown this much early.
    public var lead = 0.6
    private var songAt = 0.0
    private var clockAt = 0.0

    public init(lines: [LyricLine]) { self.lines = lines }

    public var isEmpty: Bool { lines.isEmpty }
    /// The last line's time plus a little for it to be sung; the file doesn't say how long the song is.
    public var length: Double { (lines.last?.time ?? 0) + 8 }

    public func position(at now: Double) -> Double? {
        switch state {
        case .waiting: return nil
        case .held: return songAt
        case .running: return songAt + (now - clockAt)
        }
    }

    private mutating func set(_ song: Double, now: Double) { songAt = max(0, song); clockAt = now }

    /// The song is at this place right now.
    public mutating func sync(to song: Double, now: Double) { set(song, now: now); state = .running }

    /// Select on the glasses: starts at the first line, pauses, or carries on.
    public mutating func toggleHold(now: Double) {
        switch state {
        case .waiting: sync(to: max(0, (lines.first?.time ?? 0) - lead), now: now)
        case .running: set(position(at: now) ?? 0, now: now); state = .held
        case .held: clockAt = now; state = .running
        }
    }

    public mutating func shift(_ seconds: Double, now: Double) {
        guard let here = position(at: now) else { return }
        set(here + seconds, now: now)
    }

    public mutating func reset() { state = .waiting; songAt = 0 }

    /// True once the song has run past its last line.
    public func finished(at now: Double) -> Bool {
        guard state == .running, let here = position(at: now) else { return false }
        return here > length
    }

    /// Which line is being sung: its place in `lines`, or nil before the first.
    public func index(at now: Double) -> Int? {
        guard state != .waiting, let here = position(at: now) else { return nil }
        let t = here + lead
        var low = 0, high = lines.count
        while low < high {
            let mid = (low + high) / 2
            if lines[mid].time <= t { low = mid + 1 } else { high = mid }
        }
        return low > 0 ? low - 1 : nil
    }

    public func card(title: String, listening: Bool, note: String, showNext: Bool, now: Double, screen: Screen) -> Card {
        let name = TextLayout.fit(title.isEmpty ? "Lyrics" : title, width: screen.columns)
        if isEmpty {
            let what = !note.isEmpty ? note : (listening ? "Listening for a song..." : "Select to listen for the song that's playing.")
            return Card(["Lyrics"] + TextLayout.wrap(what, width: screen.columns, maxLines: screen.rows - 1))
        }
        switch state {
        case .waiting:
            let what = !note.isEmpty ? note : (listening ? "Listening for the song. Select: start at the first line."
                                                         : "Select to listen for the song.")
            return Card([name] + TextLayout.wrap(what, width: screen.columns, maxLines: screen.rows - 1))
        case .held:
            return Card([name, "Paused at " + MovieTracker.clock(position(at: now) ?? 0), "Select: carry on."])
        case .running:
            guard let at = index(at: now) else { return Card([name, "..."]) }
            // a line with no words is a gap in the singing (the glasses' font has no music note to show)
            var shown = lines[at].text.isEmpty ? ["..."] : TextLayout.wrap(lines[at].text, width: screen.columns)
            if shown.isEmpty { shown = ["..."] }
            shown = Array(shown.prefix(screen.rows))
            // the line after, when there's room for all of it under a gap
            if showNext, at + 1 < lines.count, !lines[at + 1].text.isEmpty {
                let next = TextLayout.wrap(lines[at + 1].text, width: screen.columns)
                if shown.count + 1 + next.count <= screen.rows { shown += [""] + next }
            }
            return Card(shown)
        }
    }
}

/// Telling whether two names for a song are the same song, whatever the brackets and punctuation.
public enum SongName {
    /// "Song Title (Remastered 2011)" and "song title" come out alike.
    public static func key(_ text: String) -> String {
        var out = "", depth = 0
        for ch in text.lowercased() {
            if ch == "(" || ch == "[" { depth += 1 }
            else if ch == ")" || ch == "]" { depth = max(0, depth - 1) }
            else if depth == 0 { out.append(ch) }
        }
        if let dash = out.range(of: " - ") { out = String(out[..<dash.lowerBound]) }        // " - Live", " - 2011 Remaster"
        let folded = out.folding(options: .diacriticInsensitive, locale: nil)
        return String(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }

    public static func same(_ a: String, _ b: String) -> Bool {
        let x = key(a), y = key(b)
        return !x.isEmpty && x == y
    }
}
