import SwiftUI
import UniformTypeIdentifiers
import HubCore

/// The Lyrics app's page: what's loaded, listening for the song, finding lyrics, and the files kept on the phone.
struct LyricsSettings: View {
    @EnvironmentObject private var model: HubModel
    @State private var importing = false
    @State private var problem = ""

    var body: some View {
        Section {
            if model.lyrics.isEmpty {
                Text("No song loaded. Tap Listen while music is playing, or find a song below.").foregroundStyle(.secondary)
            } else {
                LabeledContent("Song", value: model.lyricTitle)
                TimelineView(.periodic(from: .now, by: 1)) { moment in
                    LabeledContent("Lyrics", value: status(at: moment.date))
                }
            }
            Button(model.lyricsOn ? "Stop listening" : "Listen for the song") {
                if !model.lyricsOn { model.program = .lyrics }
                model.toggleLyrics()
            }
            if !model.lyrics.isEmpty {
                Button(model.lyrics.state == .running ? "Pause the lyrics" : (model.lyrics.state == .held ? "Carry on" : "Start at the first line")) {
                    model.program = .lyrics; model.holdLyrics()
                }
                if model.lyrics.state != .waiting {
                    HStack {
                        Text("Timing")
                        Spacer()
                        Button("Earlier") { model.nudgeLyrics(0.5) }.buttonStyle(.bordered)
                        Button("Later") { model.nudgeLyrics(-0.5) }.buttonStyle(.bordered)
                    }
                    Button("Start over") { model.restartLyrics() }
                }
            }
            if !model.lyricNote.isEmpty { Text(model.lyricNote).font(.footnote).foregroundStyle(.secondary) }
        } footer: {
            Text("Play the music out loud and tap Listen. The phone names the song and how far in it is, and the words follow along; it checks again every so often, so it keeps up when the song changes. It can't hear music playing in headphones: for that, load the song and tap Start at the first line as the singing starts. On the glasses: click to listen, pause or carry on; turn the crown to move the words earlier or later.")
        }
        Section {
            NavigationLink { LyricsSearchPage() } label: { Label("Find a song", systemImage: "magnifyingglass") }
            Button { importing = true } label: { Label("Import a lyrics file", systemImage: "square.and.arrow.down") }
            if !problem.isEmpty { Text(problem).font(.footnote).foregroundStyle(.secondary) }
        } footer: {
            Text("Importing takes a timed lyrics file (.lrc) from Files, iCloud Drive or another app.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: LyricsSettings.types) { result in
            guard case .success(let url) = result else { return }
            let allowed = url.startAccessingSecurityScopedResource()
            defer { if allowed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { problem = "Couldn't open that file."; return }
            let text = SubtitleFile.decode(data)
            let file = LyricsFile.parse(text)
            let name = file.title.isEmpty ? url.deletingPathExtension().lastPathComponent : file.title
            problem = model.addLyrics(title: name, artist: file.artist, text: text) ? "" : "That file has no timed lines. A lyrics file needs times like [01:23.45] at the start of each line."
        }
        if !model.lyricLibrary.isEmpty {
            Section("On this iPhone") {
                ForEach(model.lyricLibrary) { entry in
                    Button { model.lyricCurrent = entry.id } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.title).foregroundStyle(.primary)
                                if !entry.artist.isEmpty { Text(entry.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                            }
                            Spacer()
                            if entry.id == model.lyricCurrent { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                    }
                }
                .onDelete { model.removeLyrics(at: $0) }
            }
        }
        Section {
            Toggle("Show the next line too", isOn: $model.lyricNext)
            Toggle("Look up songs it hears", isOn: $model.lyricFetch)
        } footer: {
            Text("With \"Look up songs it hears\" on, a song that isn't on this iPhone yet is fetched by itself. Off, it only follows songs you've already added.\n\nSongs are recognised by Apple's ShazamKit: the phone sends Apple a fingerprint of what it hears, not a recording. Lyrics come from LRCLIB (lrclib.net), a free database kept by volunteers, so some songs are missing or timed a little off.")
        }
    }

    private static let types: [UTType] = [UTType(filenameExtension: "lrc"), UTType.plainText, UTType.text].compactMap { $0 }

    private func status(at date: Date) -> String {
        let now = date.timeIntervalSinceReferenceDate
        switch model.lyrics.state {
        case .waiting: return model.lyricsOn ? "Listening…" : "Not started"
        case .held: return "Paused at " + MovieTracker.clock(model.lyrics.position(at: now) ?? 0)
        case .running: return MovieTracker.clock(model.lyrics.position(at: now) ?? 0)
        }
    }
}

/// Search LRCLIB by song or artist and keep a song's timed lyrics.
struct LyricsSearchPage: View {
    @EnvironmentObject private var model: HubModel
    @State private var typed = ""
    @State private var results = [LyricsSearch.Song]()
    @State private var busy = false
    @State private var note = ""
    @State private var added: Int?

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Song, or song and artist", text: $typed).autocorrectionDisabled().submitLabel(.search).onSubmit(search)
                    if busy { ProgressView() } else { Button("Search", action: search).disabled(typed.trimmingCharacters(in: .whitespaces).count < 2) }
                }
                if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            if !results.isEmpty {
                Section {
                    ForEach(results) { song in
                        Button { add(song) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(song.title).foregroundStyle(.primary)
                                    Text([song.artist, song.album, song.duration > 0 ? MovieTracker.clock(song.duration) : ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if added == song.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                            }
                        }
                    }
                } footer: {
                    Text("Tap a song to keep its lyrics on this iPhone. Only songs with timed lyrics are listed. Pick the one whose length matches your recording.")
                }
            }
        }
        .navigationTitle("Find lyrics")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func search() {
        let query = typed.trimmingCharacters(in: .whitespaces)
        guard query.count >= 2, !busy else { return }
        busy = true; note = ""; added = nil
        Task {
            do {
                let found = try await LyricsSearch.search(query)
                results = found
                note = found.isEmpty ? "No timed lyrics found by that name." : ""
            } catch { results = []; note = error.localizedDescription }
            busy = false
        }
    }

    private func add(_ song: LyricsSearch.Song) {
        if model.addLyrics(title: song.title, artist: song.artist, text: song.synced) { added = song.id; note = "" }
        else { note = "That song's lyrics couldn't be read. Try another." }
    }
}
