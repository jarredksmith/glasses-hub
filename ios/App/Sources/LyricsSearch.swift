import Foundation
import AVFoundation
import ShazamKit
import HubCore

/// Finds timed lyrics on LRCLIB (lrclib.net), a free database kept by volunteers. No key needed.
enum LyricsSearch {
    struct Song: Identifiable, Hashable {
        let id: Int
        let title: String
        let artist: String
        let album: String
        let duration: Double
        /// The timed lyrics, as the text of an .lrc file.
        let synced: String
    }
    struct Problem: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private static func ask(_ query: [String: String]) async throws -> [Song] {
        var parts = URLComponents(string: "https://lrclib.net/api/search")
        parts?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = parts?.url else { return [] }
        var request = URLRequest(url: url, timeoutInterval: 20)
        // the service asks each app to say who it is
        request.setValue("GlassesHub/2.0 (https://github.com/jarredksmith/glasses-hub)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { throw Problem(message: "Couldn't reach the lyrics service. Check the connection.") }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 429 { throw Problem(message: "The lyrics service is busy. Try again in a minute.") }
        guard (200..<300).contains(status), let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw Problem(message: "The lyrics service didn't answer properly (\(status)).")
        }
        var out = [Song]()
        for item in list {
            // only songs that come with timings are any use here
            guard let synced = item["syncedLyrics"] as? String, !synced.isEmpty,
                  let id = (item["id"] as? Int) ?? (item["id"] as? Double).map({ Int($0) }) else { continue }
            out.append(Song(id: id, title: (item["trackName"] as? String) ?? (item["name"] as? String) ?? "Song",
                            artist: item["artistName"] as? String ?? "", album: item["albumName"] as? String ?? "",
                            duration: (item["duration"] as? Double) ?? Double(item["duration"] as? Int ?? 0), synced: synced))
        }
        return out
    }

    /// Songs with timed lyrics that match what was typed.
    static func search(_ typed: String) async throws -> [Song] { try await ask(["q": typed]) }

    /// The timed lyrics for a song the phone heard, if the database has them.
    static func find(title: String, artist: String) async throws -> Song? {
        var query = ["track_name": title]
        if !artist.isEmpty { query["artist_name"] = artist }
        var found = try await ask(query)
        if found.isEmpty {
            // names with "(feat. …)" or "- Remastered" rarely match exactly: try the plain words
            let plain = title.components(separatedBy: " (").first?.components(separatedBy: " - ").first ?? title
            found = try await ask(["q": (plain + " " + artist).trimmingCharacters(in: .whitespaces)])
        }
        return found.first { SongName.same($0.title, title) && (artist.isEmpty || SongName.same($0.artist, artist)) }
            ?? found.first { SongName.same($0.title, title) }
    }
}

/// Names the song that is playing and says how far into it the music is, using Apple's ShazamKit.
/// The phone sends Apple a fingerprint of what it hears, not the sound itself.
/// Needs the ShazamKit app service switched on for the app's identifier in the Apple developer account;
/// without it every match fails with a "missing entitlements" error.
@MainActor
final class SongEar {
    struct Heard {
        let title: String
        let artist: String
        /// Seconds into the recording at the moment of `at`.
        let offset: Double
        let at: Date
    }
    var onHeard: ((Heard) -> Void)?
    /// Something went wrong and listening has stopped.
    var onProblem: ((String) -> Void)?
    private var task: Task<Void, Never>?
    private var session: SHManagedSession?
    var isOn: Bool { task != nil }

    /// Starts listening. Returns what went wrong, or nil.
    func start() async -> String? {
        guard task == nil else { return nil }
        let allowed = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { done.resume(returning: $0) }
        }
        guard allowed else { return "Allow the microphone for Glasses Hub in Settings to hear the song." }
        let session = SHManagedSession()
        self.session = session
        task = Task { [weak self] in
            while !Task.isCancelled {
                let result = await session.result()
                if Task.isCancelled { return }
                var wait = 3.0
                switch result {
                case .match(let match):
                    if let item = match.mediaItems.first {
                        self?.onHeard?(Heard(title: item.title ?? "", artist: item.artist ?? "", offset: item.predictedCurrentMatchOffset, at: Date()))
                        wait = 20                        // check again now and then: the song may change or be skipped
                    }
                case .noMatch:
                    break
                case .error(let error, _):
                    self?.task = nil; self?.session = nil
                    self?.onProblem?("Couldn't recognise songs: \(error.localizedDescription)")
                    return
                }
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
        }
        return nil
    }

    func stop() {
        task?.cancel(); task = nil
        session?.cancel(); session = nil
    }
}

/// Lyrics files kept on the phone.
enum LyricsShelf {
    private static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }
    static func save(_ text: String, as name: String) -> Bool {
        (try? text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)) != nil
    }
    static func read(_ name: String) -> String? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return SubtitleFile.decode(data)
    }
    static func remove(_ name: String) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
}
