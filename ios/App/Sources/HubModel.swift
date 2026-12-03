import Foundation
import SwiftUI
import UserNotifications
import HubCore

/// What can be on the glasses.
enum Program: String, CaseIterable, Identifiable {
    case dashboard, scores, news, mail, agenda, weather, trivia, facts, timer, reader, message
    case speed, metronome, tuner, picker, live, translate, feeds
    case word, blackjack, twenty, planes, tour
    case chords, drums, stocks, movie, lyrics, meeting
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dashboard: return "Dashboard"; case .scores: return "Scoreboard"; case .trivia: return "Trivia host"
        case .facts: return "Odd facts"; case .timer: return "Timer"; case .weather: return "Weather"
        case .agenda: return "Calendar"; case .reader: return "Reader"; case .message: return "Message"
        case .news: return "News"; case .mail: return "Mail"
        case .speed: return "Speed read"; case .metronome: return "Metronome"; case .tuner: return "Tuner"; case .picker: return "Dice & coin"
        case .live: return "Live text"
        case .translate: return "Live translate"
        case .feeds: return "Data feeds"
        case .word: return "Word game"; case .blackjack: return "Blackjack"; case .twenty: return "20 questions"
        case .planes: return "Planes overhead"; case .tour: return "Walking tour"
        case .chords: return "Guitar chords"; case .drums: return "Drum trainer"
        case .stocks: return "Stocks"
        case .movie: return "Movie captions"
        case .lyrics: return "Lyrics"
        case .meeting: return "Meeting assist"
        }
    }
    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"; case .scores: return "sportscourt"; case .trivia: return "questionmark.bubble"
        case .facts: return "lightbulb"; case .timer: return "timer"; case .weather: return "cloud.sun"
        case .agenda: return "calendar"; case .reader: return "text.alignleft"; case .message: return "text.bubble"
        case .news: return "newspaper"; case .mail: return "envelope"
        case .speed: return "bolt.horizontal"; case .metronome: return "metronome"; case .tuner: return "tuningfork"; case .picker: return "dice"
        case .live: return "captions.bubble"
        case .translate: return "translate"
        case .feeds: return "antenna.radiowaves.left.and.right"
        case .word: return "textformat.abc"; case .blackjack: return "suit.spade"; case .twenty: return "questionmark.circle"
        case .planes: return "airplane"; case .tour: return "figure.walk"
        case .chords: return "guitars"; case .drums: return "music.quarternote.3"
        case .stocks: return "chart.line.uptrend.xyaxis"
        case .movie: return "film"
        case .lyrics: return "music.mic"
        case .meeting: return "person.2.wave.2"
        }
    }
    var blurb: String {
        switch self {
        case .dashboard: return "Time, score, weather and your next event on one screen."
        case .scores: return "Live score, box score by period, or the whole league as a table."
        case .mail: return "Your Gmail inbox: scroll the list, click to read one."
        case .news: return "Headlines that turn by themselves, and full stories a page at a time."
        case .trivia: return "You read the question off your glasses; the answer follows."
        case .facts: return "A new surprising fact every few minutes."
        case .timer: return "A countdown you can see without looking down."
        case .weather: return "Now, the next 12 hours as a table, or the week ahead."
        case .agenda: return "Today's events, or the month as a grid."
        case .reader: return "Paste any text and read it a page at a time."
        case .message: return "Put a line of text on the glasses and leave it there."
        case .speed: return "The Reader's text a few words at a time, in one spot."
        case .metronome: return "Clicks from your phone; set the tempo with the crown."
        case .tuner: return "Play a note near your phone and see how far off it is."
        case .picker: return "Flip a coin, roll dice, or pick from your own list."
        case .live: return "Text sent by another app or a shortcut, such as live translation."
        case .translate: return "Listens through the phone and shows a running translation."
        case .feeds: return "Numbers from your own sources: Nightscout, Home Assistant, or any web address."
        case .word: return "Guess the daily word a letter at a time."
        case .blackjack: return "Turn to hit, look up to stand."
        case .twenty: return "Think of something and an AI tries to guess it."
        case .planes: return "The flight above you: where it's going, how high, which way to look."
        case .tour: return "What's around you, from Wikipedia, as you walk."
        case .chords: return "A chord chart that listens and moves on as you play."
        case .drums: return "Learn a groove a bar at a time; it hears your kit."
        case .stocks: return "The Dow, the S&P 500 and any stocks you follow."
        case .movie: return "A film's real subtitles, kept in step by listening to the dialogue."
        case .lyrics: return "The words to the song that's playing, line by line as they're sung."
        case .meeting: return "Listens to a meeting and shows an AI's short answers to the questions asked."
        }
    }
}

enum AlertStyle: String, CaseIterable, Identifiable {
    case auto, display, notification, both
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "Display when it's on, else notify"
        case .display: return "Display only"
        case .notification: return "Notifications only"
        case .both: return "Both"
        }
    }
}

enum ScoresView: String, CaseIterable, Identifiable {
    case auto, game, box, league
    var id: String { rawValue }
    var title: String {
        switch self { case .auto: return "Game, then box score"; case .game: return "Game"; case .box: return "Box score"; case .league: return "All games" }
    }
}
enum WeatherView: String, CaseIterable, Identifiable {
    case cycle, now, hours, week
    var id: String { rawValue }
    var title: String {
        switch self { case .cycle: return "Take turns"; case .now: return "Now"; case .hours: return "Next 12 hours"; case .week: return "Week" }
    }
}
enum AgendaView: String, CaseIterable, Identifiable {
    case cycle, list, month
    var id: String { rawValue }
    var title: String { switch self { case .cycle: return "Take turns"; case .list: return "Today's events"; case .month: return "Month" } }
}

/// The app's brain: settings, the data each app shows, and the once-a-second loop that decides what the
/// glasses should say right now.
@MainActor
final class HubModel: ObservableObject {
    /// The one model, shared with the Shortcuts actions (which can run without the app's window).
    static let shared = HubModel()

    let link = GlassesLink()
    let pc = PCLink()
    private let keepAwake = KeepAwake()
    private let buttons = VolumeButtons()
    let google = GoogleAuth()
    private let calendar = CalendarReader()
    private let defaults = UserDefaults.standard

    // MARK: Settings (saved)

    @Published var program: Program { didSet { defaults.set(program.rawValue, forKey: "program"); programChanged() } }
    @Published var textSize: TextSize { didSet { defaults.set(textSize.rawValue, forKey: "textSize") } }
    @Published var columnsSmall: Int { didSet { defaults.set(columnsSmall, forKey: "columnsSmall") } }
    @Published var columnsLarge: Int { didSet { defaults.set(columnsLarge, forKey: "columnsLarge") } }
    @Published var runWhenLocked: Bool { didSet { defaults.set(runWhenLocked, forKey: "runWhenLocked"); applyKeepAwake() } }
    @Published var refreshScreen: Bool { didSet { defaults.set(refreshScreen, forKey: "refreshScreen") } }
    @Published var alertStyle: AlertStyle { didSet { defaults.set(alertStyle.rawValue, forKey: "alertStyle") } }
    @Published var alertSeconds: Double { didSet { defaults.set(alertSeconds, forKey: "alertSeconds") } }

    @Published var glyphStyle: GlyphStyle { didSet { defaults.set(glyphStyle.rawValue, forKey: "glyphStyle") } }
    @Published var pageSeconds: Double { didSet { defaults.set(pageSeconds, forKey: "pageSeconds") } }
    @Published var volumePaging: Bool { didSet { defaults.set(volumePaging, forKey: "volumePaging"); applyKeepAwake() } }
    @Published var gmailClientID: String { didSet { defaults.set(gmailClientID, forKey: "gmailClientID") } }
    /// Mail needs the owner's own Google sign-in set-up, so it stays hidden unless switched on.
    @Published var showMail: Bool { didSet { defaults.set(showMail, forKey: "showMail") } }
    // Live text from other apps
    @Published private(set) var live = LiveText()
    @Published private(set) var liveReceivedAt: Date?
    private var livePage = 0
    private let api = LocalAPI()
    @Published private(set) var apiState = "Off."
    @Published var apiOn: Bool { didSet { defaults.set(apiOn, forKey: "apiOn"); applyAPI() } }
    @Published var apiPort: Int { didSet { defaults.set(apiPort, forKey: "apiPort"); applyAPI() } }
    /// Jump to Live text when text arrives while another app is showing.
    @Published var liveSwitches: Bool { didSet { defaults.set(liveSwitches, forKey: "liveSwitches") } }

    // Live translate
    struct TranslationJob { let id: Int; let text: String; let final: Bool }
    private let listener = SpeechListener()
    @Published var translateFrom: String { didSet { defaults.set(translateFrom, forKey: "translateFrom"); if translateOn { restartTranslate() } } }
    @Published var translateTo: String { didSet { defaults.set(translateTo, forKey: "translateTo"); if translateOn { restartTranslate() } } }
    @Published var translateShowsOriginal: Bool { didSet { defaults.set(translateShowsOriginal, forKey: "translateShowsOriginal") } }
    /// "device" translates on the iPhone; "soniox" streams to Soniox's service, which is faster.
    @Published var translateEngine: String { didSet { defaults.set(translateEngine, forKey: "translateEngine"); if translateOn { restartTranslate() } } }
    @Published var sonioxKey: String { didSet { Secrets.set("soniox", sonioxKey) } }
    @Published var translateSpeakers: Bool { didSet { defaults.set(translateSpeakers, forKey: "translateSpeakers") } }
    private let cloudTranslator = CloudTranslator()
    private var cloud = CloudCaption()
    @Published private(set) var translateOn = false
    @Published var translateNote = ""
    /// The languages the translator should be set up for; nil while Live translate is off.
    @Published private(set) var translationPair: (from: String, to: String)?
    private(set) var translationRun = 0
    private var finishedPhrases: [String] = []           // translated, oldest first
    private var phraseNow = ""                           // translation of the phrase being spoken
    private var heardNow = ""                            // the phrase being spoken, as heard
    private var finalJobs: [TranslationJob] = []
    private var partialJob: TranslationJob?
    private var jobCounter = 0
    private var partialAskedAt = Date.distantPast

    // Tools
    private let sound = ToolSound()
    @Published var metroBPM: Int { didSet { defaults.set(metroBPM, forKey: "metroBPM"); if metroOn { sound.startMetronome(bpm: metroBPM, beats: metroBeats); restartBeat() } } }
    @Published var metroBeats: Int { didSet { defaults.set(metroBeats, forKey: "metroBeats"); if metroOn { sound.startMetronome(bpm: metroBPM, beats: metroBeats); restartBeat() } } }
    /// Experiment: redraw the glasses on every beat. How well it keeps time depends on the Bluetooth link.
    @Published var metroVisual: Bool { didSet { defaults.set(metroVisual, forKey: "metroVisual"); restartBeat() } }
    /// How early each beat's screen is sent, to make up for the time it takes to reach the glasses.
    @Published var metroLeadMs: Int { didSet { defaults.set(metroLeadMs, forKey: "metroLeadMs"); restartBeat() } }
    @Published private(set) var metroBeat = 0
    private var beatTimer: Timer?
    @Published private(set) var metroOn = false
    @Published private(set) var tunerOn = false
    @Published private(set) var tunerReading: TunerReading?
    @Published private(set) var tunerNote = ""
    private var tunerHeardAt = Date.distantPast
    @Published var speedWPM: Int { didSet { defaults.set(speedWPM, forKey: "speedWPM"); speedAnchor() } }
    /// Words per screen once the speed is taken into account.
    var speedSize: Int { SpeedRead.size(wpm: speedWPM, chunk: speedChunk) }
    @Published var speedChunk: Int { didSet { defaults.set(speedChunk, forKey: "speedChunk"); speedAnchor() } }
    @Published private(set) var speedPlaying = false
    @Published private(set) var speedIndex = 0
    private var speedWords: (key: Int, words: [String]) = (0, [])
    private var speedShownAt = Date.distantPast
    @Published var pickerMode: PickerMode { didSet { defaults.set(pickerMode.rawValue, forKey: "pickerMode") } }
    @Published var pickerOptions: String { didSet { defaults.set(pickerOptions, forKey: "pickerOptions") } }
    @Published private(set) var pickerResult: PickerResult?
    private var pickerRolledAt = Date.distantPast

    /// The menu on the glasses: the dashboard, then groups of apps.
    struct MenuGroup: Identifiable { let title: String; let items: [Program]; var id: String { title } }
    var menuGroups: [MenuGroup] {
        [MenuGroup(title: "Info", items: [.scores, .news, .mail, .agenda, .weather, .stocks, .feeds].filter { $0 != .mail || showMail }),
         MenuGroup(title: "Reading", items: [.reader, .speed, .message, .movie, .live, .translate, .meeting]),
         MenuGroup(title: "Music", items: [.lyrics, .chords, .drums, .metronome, .tuner]),
         MenuGroup(title: "Tools", items: [.timer, .picker]),
         MenuGroup(title: "Nearby", items: [.tour, .planes]),
         MenuGroup(title: "Fun", items: [.word, .twenty, .trivia, .facts])]
    }
    @Published private(set) var menuGroup: Int?
    private var menuTitles: [String] {
        if let g = menuGroup, menuGroups.indices.contains(g) { return ["< Back"] + menuGroups[g].items.map(\.title) }
        return [Program.dashboard.title] + menuGroups.map { $0.title + " >" }
    }

    /// The apps on offer, on the phone and in the glasses' menu.
    var apps: [Program] { [.dashboard] + menuGroups.flatMap(\.items) }
    /// How many more times the apps menu shows its reminder of the controls. Each thing opened from
    /// the menu uses one up.
    @Published var menuHintsLeft: Int { didSet { defaults.set(menuHintsLeft, forKey: "menuHintsLeft") } }
    /// Trying the controls: the glasses show a checklist and each control ticks itself off.
    @Published private(set) var practicing = false
    @Published private(set) var practiced: [Bool] = [false, false, false, false]
    /// The Reader's timekeeping line, for using it as a teleprompter (a ReaderClock.Mode).
    @Published var readerClock: Int { didSet { defaults.set(readerClock, forKey: "readerClock"); pager = AutoPager() } }
    @Published var readerClockTop: Bool { didSet { defaults.set(readerClockTop, forKey: "readerClockTop") } }
    @Published var readerTargetMinutes: Int { didSet { defaults.set(readerTargetMinutes, forKey: "readerTargetMinutes") } }
    @Published private(set) var readerStarted = Date()
    func restartReaderTimer() { readerStarted = Date() }

    // MARK: Movie captions
    struct MovieEntry: Codable, Identifiable, Equatable { var id: String; var title: String; var detail: String }
    @Published var movieLibrary: [MovieEntry] { didSet { defaults.set(try? JSONEncoder().encode(movieLibrary), forKey: "movieLibrary") } }
    @Published var movieCurrent: String { didSet { defaults.set(movieCurrent, forKey: "movieCurrent"); loadMovie() } }
    /// The language of the subtitles to look for, and the language the film is spoken in.
    @Published var movieLanguage: String { didSet { defaults.set(movieLanguage, forKey: "movieLanguage") } }
    @Published var movieAudio: String { didSet { defaults.set(movieAudio, forKey: "movieAudio"); if movieOn { stopMovie() } } }
    @Published var movieHolds: Bool { didSet { defaults.set(movieHolds, forKey: "movieHolds"); movie.holdsWhenQuiet = movieHolds } }
    @Published var subtitleKey: String { didSet { Secrets.set("opensubtitles", subtitleKey.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    @Published private(set) var movieOn = false
    @Published private(set) var movieNote = ""
    @Published private(set) var movie = MovieTracker(cues: [])
    var movieTitle: String { movieLibrary.first { $0.id == movieCurrent }?.title ?? "" }
    var movieKey: String { let own = subtitleKey.trimmingCharacters(in: .whitespacesAndNewlines); return own.isEmpty ? SubtitleSearch.builtInKey : own }
    /// Whether the dialogue can be followed by ear: only when the captions are in the language being spoken.
    var movieCanListen: Bool { movieLanguage == movieAudio }

    // MARK: Meeting assist
    @Published var meetingPrompt: String { didSet { defaults.set(meetingPrompt, forKey: "meetingPrompt") } }
    /// Background the wearer gives the AI: who they are, what they sell, the people in the room.
    @Published var meetingNotes: String { didSet { defaults.set(meetingNotes, forKey: "meetingNotes") } }
    /// Answer questions as they're heard, without being asked.
    @Published var meetingAuto: Bool { didSet { defaults.set(meetingAuto, forKey: "meetingAuto") } }
    @Published var meetingWords: Int { didSet { defaults.set(meetingWords, forKey: "meetingWords") } }
    @Published var meetingLanguage: String { didSet { defaults.set(meetingLanguage, forKey: "meetingLanguage"); if meetingOn { stopMeeting() } } }
    /// What does the listening: "device" (the iPhone) or "soniox".
    @Published var meetingEars: String { didSet { defaults.set(meetingEars, forKey: "meetingEars"); if meetingOn { stopMeeting() } } }
    /// Whose AI answers: "openai" or "anthropic".
    @Published var meetingProvider: String { didSet { defaults.set(meetingProvider, forKey: "meetingProvider") } }
    @Published var openaiKey: String { didSet { Secrets.set("openai", openaiKey.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    @Published var openaiModel: String { didSet { defaults.set(openaiModel, forKey: "openaiModel") } }
    @Published private(set) var meetingOn = false
    @Published private(set) var meetingBusy = false
    @Published private(set) var meetingNote = ""
    @Published private(set) var meeting = MeetingAssist()
    private var meetingCloud = CloudCaption()
    private var meetingSeen = ""
    private var meetingAskedAt = Date.distantPast
    private var meetingRun = 0
    static let openaiDefault = "gpt-6-luna"

    // MARK: Lyrics
    struct LyricEntry: Codable, Identifiable, Equatable { var id: String; var title: String; var artist: String }
    @Published var lyricLibrary: [LyricEntry] { didSet { defaults.set(try? JSONEncoder().encode(lyricLibrary), forKey: "lyricLibrary") } }
    @Published var lyricCurrent: String { didSet { defaults.set(lyricCurrent, forKey: "lyricCurrent"); loadLyrics() } }
    @Published var lyricNext: Bool { didSet { defaults.set(lyricNext, forKey: "lyricNext") } }
    /// Fetch the lyrics for a song the phone hears when they aren't on the phone yet.
    @Published var lyricFetch: Bool { didSet { defaults.set(lyricFetch, forKey: "lyricFetch") } }
    @Published private(set) var lyricsOn = false
    @Published private(set) var lyricNote = ""
    @Published private(set) var lyrics = LyricsTracker(lines: [])
    private let songEar = SongEar()
    /// Songs looked for this session and not found, so they aren't asked for again every few seconds.
    private var lyricMisses = Set<String>()
    private var lyricFetching = ""
    var lyricTitle: String {
        guard let entry = lyricLibrary.first(where: { $0.id == lyricCurrent }) else { return "" }
        return entry.artist.isEmpty ? entry.title : entry.title + " - " + entry.artist
    }

    /// What each thing a ring or clicker can send does, by RemoteEvent name. Missing ones use the usual meaning.
    @Published var ringMap: [String: Int] { didSet { defaults.set(ringMap, forKey: "ringMap") } }
    @Published private(set) var ringLast = ""
    func ringAction(_ event: RemoteEvent) -> Int { ringMap[event.rawValue] ?? event.usual }
    /// What the same sideways swipe twice in a row does. 4 is nothing, which also stops single swipes waiting.
    func ringDouble(_ event: RemoteEvent) -> Int {
        guard event == .swipeLeft || event == .swipeRight else { return 4 }
        return ringMap[event.rawValue + "Double"] ?? (event == .swipeRight ? 1 : 5)
    }
    private var ringWaiting: (event: RemoteEvent, task: Task<Void, Never>)?
    /// Something arrived from a ring, clicker or keyboard while the remote pad was open.
    func ring(_ event: RemoteEvent) {
        let double = ringDouble(event)
        if let waiting = ringWaiting {
            waiting.task.cancel(); ringWaiting = nil
            if waiting.event == event, double != 4 { ringDo(event, double, twice: true); return }
            ringDo(waiting.event, ringAction(waiting.event), twice: false)      // a different button: the first one still counts
        }
        guard double != 4 else { ringDo(event, ringAction(event), twice: false); return }
        // hold a single swipe for a moment in case a second one follows
        let task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled, let self else { return }
            self.ringWaiting = nil
            self.ringDo(event, self.ringAction(event), twice: false)
        }
        ringWaiting = (event, task)
    }
    private func ringDo(_ event: RemoteEvent, _ action: Int, twice: Bool) {
        let names = [0: "next", 1: "select", 2: "apps menu", 3: "previous", 4: "nothing", 5: "dashboard"]
        let title = twice ? "Double " + event.title.lowercased() : event.title
        ringLast = title + " → " + (names[action] ?? "")
        link.record("Ring: \(title).")
        if link.isStandingBy { wakeDashboard(); return }
        guard link.isShowing else { return }
        gesture(action)
    }

    /// Where text sits across the glasses' screen: 0 at the left, 1 the block in the middle, 2 every line in the middle.
    @Published var centering: Int { didSet { defaults.set(centering, forKey: "centering") } }
    /// The apps pinned to the main screen, in the order they were pinned.
    @Published var favorites: [String] { didSet { defaults.set(favorites, forKey: "favorites") } }
    var favoriteApps: [Program] { favorites.compactMap { Program(rawValue: $0) }.filter { apps.contains($0) } }
    func isFavorite(_ program: Program) -> Bool { favorites.contains(program.rawValue) }
    func toggleFavorite(_ program: Program) {
        if let at = favorites.firstIndex(of: program.rawValue) { favorites.remove(at: at) } else { favorites.append(program.rawValue) }
    }

    // Stocks
    @Published var stockSymbols: [String] { didSet { defaults.set(stockSymbols, forKey: "stockSymbols"); stocksDue = .distantPast } }
    @Published var dashStocks: Bool { didSet { defaults.set(dashStocks, forKey: "dashStocks"); stocksDue = .distantPast } }
    @Published private(set) var stockQuotes: [String: StockQuote] = [:]
    @Published private(set) var stockNote = ""
    private var stocksDue = Date.distantPast, stockPage = 0
    /// Adds what was typed ("aapl, tsla" or "dow"). Returns the symbols it couldn't make sense of.
    func addStocks(_ typed: String) -> Bool {
        let found = Stocks.symbols(typed)
        for symbol in found where !stockSymbols.contains(symbol) { stockSymbols.append(symbol) }
        return !found.isEmpty
    }

    // Music trainers
    private let ear = MusicEar()
    @Published var chordSong: String { didSet { defaults.set(chordSong, forKey: "chordSong"); loadChords() } }
    @Published var chordText: String { didSet { defaults.set(chordText, forKey: "chordText"); if chordSong == "custom" { loadChords() } } }
    /// How the chord is drawn: 0 its name only, 1 with its six frets, 2 as six tab lines.
    @Published var chordShow: Int { didSet { defaults.set(chordShow, forKey: "chordShow") } }
    @Published private(set) var chordOn = false
    private var follower = ChordFollower(steps: [])
    var chordCount: Int { follower.steps.count }
    @Published var drumPattern: String { didSet { defaults.set(drumPattern, forKey: "drumPattern"); loadDrums() } }
    @Published var drumText: String { didSet { defaults.set(drumText, forKey: "drumText"); if drumPattern == "custom" { loadDrums() } } }
    @Published private(set) var drumOn = false
    @Published private(set) var drumKit = DrumKit.standard {
        didSet { if let data = try? JSONEncoder().encode(drumKit) { defaults.set(data, forKey: "drumKit") } }
    }
    @Published var drumSensitivity: Int { didSet { defaults.set(drumSensitivity, forKey: "drumSensitivity") } }
    @Published private(set) var drumHeard = ""
    /// While teaching the app the kit: what to hit next. Nil when not teaching.
    @Published private(set) var drumCalibration: String?
    private var calibrationStage = 0, calibrationHits = [DrumHit](), calibrationKit = DrumKit(voices: [:])
    private var trainer = DrumTrainer(pattern: DrumPattern.library[1])
    @Published private(set) var musicNote = ""

    // Games
    @Published private(set) var wordGame = WordGame(word: "GLASSES") {
        didSet { if let data = try? JSONEncoder().encode(wordGame) { defaults.set(data, forKey: "wordGame") } }
    }
    @Published private(set) var wordStreak = 0 { didSet { defaults.set(wordStreak, forKey: "wordStreak") } }
    private var wordWinDay = 0 { didSet { defaults.set(wordWinDay, forKey: "wordWinDay") } }
    private var wordDoneDay = 0 { didSet { defaults.set(wordDoneDay, forKey: "wordDoneDay") } }
    @Published private(set) var blackjack = Blackjack() { didSet { defaults.set(blackjack.chips, forKey: "blackjackChips") } }
    @Published var blackjackBet: Int { didSet { defaults.set(blackjackBet, forKey: "blackjackBet") } }
    @Published private(set) var twenty = TwentyQuestions()
    private var twentyRun = 0
    @Published var aiKey: String { didSet { Secrets.set("anthropic", aiKey.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    @Published var aiModel: String { didSet { defaults.set(aiModel, forKey: "aiModel") } }
    // What's around the wearer
    private let locator = Locator()
    @Published private(set) var planes: [Aircraft] = []
    @Published private(set) var planeRoutes: [String: PlaneRoute] = [:]
    private var planeIndex = 0, planeNote = "", planesDue = Date.distantPast, routesAsked = Set<String>()
    @Published private(set) var places: [NearbyPlace] = []
    private var placeIndex = 0, tourOpen = false, tourNote = "", tourDue = Date.distantPast
    private var tourAt: (latitude: Double, longitude: Double)?
    private var tourSeen = Set<Int>()
    @Published var tourAnnounce: Bool { didSet { defaults.set(tourAnnounce, forKey: "tourAnnounce") } }
    private var metricUnits: Bool { Locale.current.measurementSystem == .metric }
    /// Why the nearby apps have nothing to show, when it's about location.
    var nearbyProblem: String? {
        if locator.denied { return "Allow location for Glasses Hub in the iPhone's Settings." }
        return locator.latitude == nil ? "Finding where you are…" : nil
    }

    /// Values fetched from the wearer's own sources. Access tokens live in the Keychain, not here.
    @Published var feeds: [DataFeed] {
        didSet {
            if let data = try? JSONEncoder().encode(feeds) { defaults.set(data, forKey: "dataFeeds") }
            for old in oldValue where !feeds.contains(where: { $0.id == old.id }) {
                Secrets.set("feed." + old.id.uuidString, ""); feedReadings[old.id] = nil; feedNotes[old.id] = nil; feedDue[old.id] = nil
            }
        }
    }
    @Published private(set) var feedReadings: [UUID: FeedReading] = [:]
    @Published private(set) var feedNotes: [UUID: String] = [:]
    private var feedDue: [UUID: Date] = [:]
    @Published var setupSeen: Bool { didSet { defaults.set(setupSeen, forKey: "setupSeen") } }
    @Published var mailQuery: String { didSet { defaults.set(mailQuery, forKey: "mailQuery"); mailDue = .distantPast } }
    @Published var headPaging: Bool { didSet { defaults.set(headPaging, forKey: "lookUp") } }
    /// What a look up does when head navigation is on: false = next, true = select.
    @Published var headAction: Int { didSet { defaults.set(headAction, forKey: "headAction") } }   // 0 next, 1 select, 2 apps menu
    // What each iPhone volume button does: a press and, optionally, a hold. Same values, plus 3 previous, 4 nothing.
    @Published var volumeUpAction: Int { didSet { defaults.set(volumeUpAction, forKey: "volumeUpAction") } }
    @Published var volumeDownAction: Int { didSet { defaults.set(volumeDownAction, forKey: "volumeDownAction") } }
    @Published var volumeUpDouble: Int { didSet { defaults.set(volumeUpDouble, forKey: "volumeUpDouble"); applyDoubles() } }
    @Published var volumeDownDouble: Int { didSet { defaults.set(volumeDownDouble, forKey: "volumeDownDouble"); applyDoubles() } }
    private func applyDoubles() { buttons.detectDoubles = volumeUpDouble != 4 || volumeDownDouble != 4 }
    @Published var doubleClickAction: Int { didSet { defaults.set(doubleClickAction, forKey: "doubleClickAction") } }   // same values
    @Published var crownPaging: Bool { didSet { defaults.set(crownPaging, forKey: "crownPaging") } }
    /// Turning the crown back selects, like a click. The glasses report a crown click only now and
    /// then (one came through, then none for minutes), while every turn is reported, so the back turn
    /// is the dependable way to select. It needs a line of scroll room above each screen.
    @Published var crownBack: Bool { didSet { defaults.set(crownBack, forKey: "crownTwoWay") } }
    @Published var logEvents: Bool { didSet { defaults.set(logEvents, forKey: "logEvents"); link.logEvents = logEvents } }
    @Published var crownScroll: Bool { didSet { defaults.set(crownScroll, forKey: "crownScroll") } }
    /// Holding the crown (which makes the glasses leave the page) counts as select; the page reopens.
    @Published var holdSelects: Bool { didSet { defaults.set(holdSelects, forKey: "holdSelects") } }
    /// How to keep crown clicks coming (see GlassesLink.rearm).
    @Published var clickRearm: Int { didSet { defaults.set(clickRearm, forKey: "clickRearm2"); link.rearm = clickRearm } }
    /// Experiment for finding a click the glasses report every time. 0 = off.
    @Published var sizeTestFont: Int { didSet { defaults.set(sizeTestFont, forKey: "sizeTestFont"); link.sizeTestFont = sizeTestFont } }
    @Published var sizeTestRows: Int { didSet { defaults.set(sizeTestRows, forKey: "sizeTestRows"); link.sizeTestRows = sizeTestRows } }
    @Published var translationMode: Int { didSet { defaults.set(translationMode, forKey: "translationMode"); link.translationMode = translationMode } }
    @Published var scoresView: ScoresView { didSet { defaults.set(scoresView.rawValue, forKey: "scoresView") } }
    @Published var pinnedGame: String { didSet { defaults.set(pinnedGame, forKey: "pinnedGame"); repick() } }
    @Published var weatherView: WeatherView { didSet { defaults.set(weatherView.rawValue, forKey: "weatherView") } }
    @Published var agendaView: AgendaView { didSet { defaults.set(agendaView.rawValue, forKey: "agendaView") } }
    @Published var newsSources: Set<String> { didSet { defaults.set(Array(newsSources).sorted(), forKey: "newsSources"); newsDue = .distantPast } }
    @Published var customFeed: String { didSet { defaults.set(customFeed, forKey: "customFeed"); newsDue = .distantPast } }
    @Published var headlineSeconds: Double { didSet { defaults.set(headlineSeconds, forKey: "headlineSeconds") } }

    /// Pop-up mode: the display stays closed until something comes in, opens for it, then closes again.
    @Published var popUps: Bool { didSet { defaults.set(popUps, forKey: "popUps"); popFactDue = Date().addingTimeInterval(max(1, popFactMinutes) * 60); applyKeepAwake(); if popUps { pc.resume() } } }
    @Published var popFactMinutes: Double { didSet { defaults.set(popFactMinutes, forKey: "popFactMinutes"); popFactDue = Date().addingTimeInterval(max(1, popFactMinutes) * 60) } }

    @Published var leagues: Set<League> { didSet { defaults.set(leagues.map(\.rawValue).sorted(), forKey: "leagues"); scoresDue = .distantPast } }
    @Published var teams: String { didSet { defaults.set(teams, forKey: "teams"); lastGame = nil } }
    @Published var scoreAlerts: Bool { didSet { defaults.set(scoreAlerts, forKey: "scoreAlerts") } }

    @Published var triviaCount: Int { didSet { defaults.set(triviaCount, forKey: "triviaCount") } }
    @Published var triviaQuestionSeconds: Double { didSet { defaults.set(triviaQuestionSeconds, forKey: "triviaQuestionSeconds") } }
    @Published var triviaAnswerSeconds: Double { didSet { defaults.set(triviaAnswerSeconds, forKey: "triviaAnswerSeconds") } }
    @Published var triviaAuto: Bool { didSet { defaults.set(triviaAuto, forKey: "triviaAuto") } }

    @Published var factMinutes: Double { didSet { defaults.set(factMinutes, forKey: "factMinutes") } }
    @Published var factsOnThisDay: Bool { didSet { defaults.set(factsOnThisDay, forKey: "factsOnThisDay") } }

    @Published var city: String { didSet { defaults.set(city, forKey: "city") } }
    @Published var celsius: Bool { didSet { defaults.set(celsius, forKey: "celsius"); weatherDue = .distantPast } }

    @Published var dashScores: Bool { didSet { defaults.set(dashScores, forKey: "dashScores") } }
    /// The dashboard goes blank after a while and comes back when the wearer looks up (or uses the crown).
    @Published var dashSleep: Bool { didSet { defaults.set(dashSleep, forKey: "dashSleep"); wakeDashboard() } }
    @Published var dashSleepSeconds: Int { didSet { defaults.set(dashSleepSeconds, forKey: "dashSleepSeconds"); wakeDashboard() } }
    private var dashAwakeUntil = Date.distantFuture
    /// Experiment: while the dashboard is blank, close the page altogether so the glasses can show
    /// phone notifications.
    @Published var dashSleepCloses: Bool { didSet { defaults.set(dashSleepCloses, forKey: "dashSleepCloses"); wakeDashboard() } }
    /// Say which app a notification came from when the glasses blocked it.
    @Published var noticeBlocked: Bool { didSet { defaults.set(noticeBlocked, forKey: "noticeBlocked") } }
    private var dashAsleep: Bool { dashSleep && program == .dashboard && !menuOpen && Date() > dashAwakeUntil }
    private func wakeDashboard() { dashAwakeUntil = Date().addingTimeInterval(Double(max(5, dashSleepSeconds))) }
    @Published var dashWeather: Bool { didSet { defaults.set(dashWeather, forKey: "dashWeather") } }
    @Published var dashAgenda: Bool { didSet { defaults.set(dashAgenda, forKey: "dashAgenda") } }
    @Published var dashNews: Bool { didSet { defaults.set(dashNews, forKey: "dashNews") } }
    @Published var dashNote: String { didSet { defaults.set(dashNote, forKey: "dashNote") } }

    @Published var readerText: String { didSet { defaults.set(readerText, forKey: "readerText") } }
    @Published var messageText: String { didSet { defaults.set(messageText, forKey: "messageText") } }
    @Published var showPCNotes: Bool { didSet { defaults.set(showPCNotes, forKey: "showPCNotes") } }
    @Published var timerMinutes: Double { didSet { defaults.set(timerMinutes, forKey: "timerMinutes") } }

    // MARK: Live state

    @Published private(set) var preview = ""
    @Published private(set) var previewScrolls = false
    @Published private(set) var game: Game?
    @Published private(set) var scoresNote = ""
    @Published private(set) var weather: Weather?
    @Published private(set) var weatherNote = ""
    @Published private(set) var agenda: [AgendaItem] = []
    @Published private(set) var calendarAllowed = false
    @Published private(set) var fact: String?
    @Published private(set) var round: TriviaRound?
    @Published private(set) var triviaNote = ""
    @Published var timer: HubTimer
    /// Every game on the enabled leagues' boards, for the picker.
    @Published private(set) var games: [Game] = []
    @Published private(set) var pageIndex = 0
    @Published private(set) var pageCount = 1
    @Published private(set) var pagesPaused = false
    @Published private(set) var news: [NewsItem] = []
    @Published private(set) var newsIndex = 0
    @Published private(set) var newsNote = ""
    /// The on-glasses app menu is up.
    @Published private(set) var menuOpen = false
    @Published private(set) var menuIndex = 0
    /// The current list has been scrolled past its last item, to the "end of list" stop.
    @Published private(set) var listEnd = false
    @Published private(set) var mail: [MailMessage] = []
    @Published private(set) var mailIndex = 0
    @Published private(set) var mailOpen = false
    @Published private(set) var mailNote = ""
    @Published private(set) var mailSignedIn = false
    /// Events over the coming week, for stepping through one at a time.
    @Published private(set) var week: [AgendaItem] = []
    /// The story being read in full, if any.
    @Published private(set) var reading: NewsItem?
    @Published private(set) var readingNote = ""
    @Published private(set) var notificationsAllowed = false
    /// Why the display last stopped on its own, until the user dismisses it or starts again.
    @Published var endedNotice: String?

    private var overlays = OverlayQueue()
    private var ticker: Timer?
    private var inFront = true
    private var lastGame: Game?
    private var watched = [String: Game]()
    private var pager = AutoPager()
    private var popupOpen = false
    private var scrollingBlock = false
    private var sectionIndex = 0
    private var sectionKey = ""
    private var agendaStep = 0
    private var weatherStep: Int?
    private var mailDue = Date.distantPast
    private var popFactDue = Date.distantFuture
    /// Alerts queued for a pop-up that hasn't opened yet, kept so they can go out as notifications if it can't.
    private var unshown = [(title: String, body: String)]()
    private var nextGames = [String: (game: Game?, at: Date)]()
    private var newsDue = Date.distantPast
    private var headlineTurnedAt = Date()
    private var articles = [String: String]()
    private var wrapped: (key: String, lines: [String]) = ("", [])
    private var testCardsUntil = Date.distantPast
    private var scoresDue = Date.distantPast
    private var scoresAt = Date.distantPast
    private var weatherDue = Date.distantPast
    private var place: (name: String, latitude: Double, longitude: Double)?
    private var agendaDue = Date.distantPast
    private var factDue = Date.distantPast
    private var fetching = Set<String>()
    private var timerAnnounced = false

    init() {
        let d = UserDefaults.standard
        func bool(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) == nil ? fallback : d.bool(forKey: key) }
        func number(_ key: String, _ fallback: Double) -> Double { d.object(forKey: key) == nil ? fallback : d.double(forKey: key) }
        program = Program(rawValue: d.string(forKey: "program") ?? "") ?? .dashboard
        textSize = TextSize(rawValue: d.string(forKey: "textSize") ?? "") ?? .small
        columnsSmall = Int(number("columnsSmall", Double(TextSize.small.defaultColumns)))
        columnsLarge = Int(number("columnsLarge", Double(TextSize.large.defaultColumns)))
        runWhenLocked = bool("runWhenLocked", true)
        refreshScreen = bool("refreshScreen", true)
        alertStyle = AlertStyle(rawValue: d.string(forKey: "alertStyle") ?? "") ?? .auto
        alertSeconds = number("alertSeconds", 10)
        glyphStyle = GlyphStyle(rawValue: d.string(forKey: "glyphStyle") ?? "") ?? .symbols
        pageSeconds = number("pageSeconds", 12)
        crownScroll = bool("crownScroll", false)
        holdSelects = bool("holdSelects", false)
        translationMode = defaults.integer(forKey: "translationMode")
        sizeTestFont = defaults.object(forKey: "sizeTestFont") as? Int ?? -1
        sizeTestRows = defaults.integer(forKey: "sizeTestRows")
        clickRearm = defaults.object(forKey: "clickRearm2") as? Int ?? 0
        volumePaging = bool("volumePaging", true)
        logEvents = bool("logEvents", false)
        crownPaging = bool("crownPaging", true)
        crownBack = bool("crownTwoWay", true)
        headPaging = bool("lookUp", true)
        headAction = defaults.object(forKey: "headAction") as? Int ?? 1
        volumeUpAction = defaults.object(forKey: "volumeUpAction") as? Int ?? 0
        volumeDownAction = defaults.object(forKey: "volumeDownAction") as? Int ?? 1
        volumeUpDouble = defaults.object(forKey: "volumeUpDouble") as? Int ?? 4
        volumeDownDouble = defaults.object(forKey: "volumeDownDouble") as? Int ?? 4
        doubleClickAction = defaults.object(forKey: "doubleClickAction") as? Int ?? 2
        gmailClientID = d.string(forKey: "gmailClientID") ?? ""
        translateFrom = d.string(forKey: "translateFrom") ?? "es-ES"
        translateTo = d.string(forKey: "translateTo") ?? "en-US"
        translateShowsOriginal = d.bool(forKey: "translateShowsOriginal")
        translateEngine = d.string(forKey: "translateEngine") ?? "device"
        sonioxKey = Secrets.get("soniox")
        translateSpeakers = d.bool(forKey: "translateSpeakers")
        apiOn = d.bool(forKey: "apiOn")
        apiPort = d.object(forKey: "apiPort") as? Int ?? Int(LocalAPI.defaultPort)
        liveSwitches = d.object(forKey: "liveSwitches") as? Bool ?? true
        metroBPM = d.object(forKey: "metroBPM") as? Int ?? 100
        metroBeats = d.object(forKey: "metroBeats") as? Int ?? 4
        metroVisual = d.object(forKey: "metroVisual") as? Bool ?? true
        metroLeadMs = d.object(forKey: "metroLeadMs") as? Int ?? 100
        speedWPM = d.object(forKey: "speedWPM") as? Int ?? 200
        speedChunk = d.object(forKey: "speedChunk") as? Int ?? 2
        pickerMode = PickerMode(rawValue: d.string(forKey: "pickerMode") ?? "") ?? .coin
        pickerOptions = d.string(forKey: "pickerOptions") ?? "Pizza\nTacos\nSushi\nBurgers"
        showMail = d.object(forKey: "showMail") as? Bool ?? !(d.string(forKey: "gmailClientID") ?? "").isEmpty
        // Anyone who already has the display set up doesn't need the first-run guide.
        menuHintsLeft = d.object(forKey: "menuHintsLeft") as? Int ?? 8
        blackjackBet = d.object(forKey: "blackjackBet") as? Int ?? 10
        centering = d.integer(forKey: "centering")
        readerClock = d.integer(forKey: "readerClock")
        readerClockTop = d.object(forKey: "readerClockTop") as? Bool ?? true
        readerTargetMinutes = d.object(forKey: "readerTargetMinutes") as? Int ?? 10
        ringMap = (d.dictionary(forKey: "ringMap") as? [String: Int]) ?? [:]
        favorites = d.stringArray(forKey: "favorites") ?? ["dashboard", "scores", "news", "weather", "timer", "reader"]
        stockSymbols = d.stringArray(forKey: "stockSymbols") ?? Stocks.defaults
        movieLibrary = d.data(forKey: "movieLibrary").flatMap { try? JSONDecoder().decode([MovieEntry].self, from: $0) } ?? []
        movieCurrent = d.string(forKey: "movieCurrent") ?? ""
        movieLanguage = d.string(forKey: "movieLanguage") ?? "en"
        movieAudio = d.string(forKey: "movieAudio") ?? "en"
        movieHolds = d.object(forKey: "movieHolds") as? Bool ?? true
        lyricLibrary = d.data(forKey: "lyricLibrary").flatMap { try? JSONDecoder().decode([LyricEntry].self, from: $0) } ?? []
        lyricCurrent = d.string(forKey: "lyricCurrent") ?? ""
        lyricNext = d.object(forKey: "lyricNext") as? Bool ?? true
        lyricFetch = d.object(forKey: "lyricFetch") as? Bool ?? true
        meetingPrompt = d.string(forKey: "meetingPrompt") ?? MeetingAssist.defaultPrompt
        meetingNotes = d.string(forKey: "meetingNotes") ?? ""
        meetingAuto = d.object(forKey: "meetingAuto") as? Bool ?? true
        meetingWords = d.object(forKey: "meetingWords") as? Int ?? 40
        meetingLanguage = d.string(forKey: "meetingLanguage") ?? "en-US"
        meetingEars = d.string(forKey: "meetingEars") ?? "device"
        meetingProvider = d.string(forKey: "meetingProvider") ?? "openai"
        openaiKey = Secrets.get("openai")
        openaiModel = d.string(forKey: "openaiModel") ?? HubModel.openaiDefault
        subtitleKey = Secrets.get("opensubtitles")
        dashStocks = d.bool(forKey: "dashStocks")
        chordSong = d.string(forKey: "chordSong") ?? "grace"
        chordShow = d.object(forKey: "chordShow") as? Int ?? 1
        chordText = d.string(forKey: "chordText") ?? "[G]Put each chord in brackets [C]where it changes\n[D]One line of the song per [G]line"
        drumPattern = d.string(forKey: "drumPattern") ?? "Basic rock"
        drumText = d.string(forKey: "drumText") ?? "HH x-x-x-x-x-x-x-x-\nSD ----o-------o---\nBD o-------o-------"
        drumSensitivity = d.object(forKey: "drumSensitivity") as? Int ?? 5
        aiKey = Secrets.get("anthropic")
        aiModel = d.string(forKey: "aiModel") ?? "claude-haiku-5-5"
        tourAnnounce = d.bool(forKey: "tourAnnounce")
        feeds = (d.data(forKey: "dataFeeds").flatMap { try? JSONDecoder().decode([DataFeed].self, from: $0) }) ?? []
        setupSeen = d.object(forKey: "setupSeen") != nil ? d.bool(forKey: "setupSeen") : (d.object(forKey: "crownPaging") != nil || d.object(forKey: "lookUp") != nil)
        mailQuery = d.string(forKey: "mailQuery") ?? "in:inbox category:primary"
        scoresView = ScoresView(rawValue: d.string(forKey: "scoresView") ?? "") ?? .auto
        pinnedGame = d.string(forKey: "pinnedGame") ?? ""
        weatherView = WeatherView(rawValue: d.string(forKey: "weatherView") ?? "") ?? .cycle
        agendaView = AgendaView(rawValue: d.string(forKey: "agendaView") ?? "") ?? .cycle
        newsSources = Set(d.stringArray(forKey: "newsSources") ?? [NewsSource.builtIn[0].url, NewsSource.builtIn[1].url])
        customFeed = d.string(forKey: "customFeed") ?? ""
        headlineSeconds = number("headlineSeconds", 12)
        popUps = bool("popUps", false)
        popFactMinutes = number("popFactMinutes", 30)
        leagues = Set((d.stringArray(forKey: "leagues") ?? ["nfl"]).compactMap(League.init(rawValue:)))
        teams = d.string(forKey: "teams") ?? "KC"
        scoreAlerts = bool("scoreAlerts", true)
        triviaCount = Int(number("triviaCount", 10))
        triviaQuestionSeconds = number("triviaQuestionSeconds", 20)
        triviaAnswerSeconds = number("triviaAnswerSeconds", 8)
        triviaAuto = bool("triviaAuto", true)
        factMinutes = number("factMinutes", 5)
        factsOnThisDay = bool("factsOnThisDay", false)
        city = d.string(forKey: "city") ?? "Oklahoma City"
        celsius = bool("celsius", false)
        dashScores = bool("dashScores", true)
        dashSleep = bool("dashSleep", false)
        dashSleepSeconds = d.object(forKey: "dashSleepSeconds") as? Int ?? 20
        dashSleepCloses = bool("dashSleepCloses", false)
        noticeBlocked = bool("noticeBlocked", true)
        dashWeather = bool("dashWeather", true)
        dashAgenda = bool("dashAgenda", true)
        dashNews = bool("dashNews", false)
        dashNote = d.string(forKey: "dashNote") ?? ""
        readerText = d.string(forKey: "readerText") ?? ""
        messageText = d.string(forKey: "messageText") ?? ""
        showPCNotes = bool("showPCNotes", true)
        let minutes = number("timerMinutes", 10)
        timerMinutes = minutes
        timer = HubTimer(minutes: minutes)

        calendarAllowed = calendar.allowed
        link.logEvents = logEvents
        mailSignedIn = google.signedIn
        link.translationMode = translationMode
        link.sizeTestFont = sizeTestFont; link.sizeTestRows = sizeTestRows
        if let saved = defaults.data(forKey: "drumKit").flatMap({ try? JSONDecoder().decode(DrumKit.self, from: $0) }) { drumKit = saved }
        loadChords(); loadDrums(); loadMovie(); loadLyrics()
        songEar.onHeard = { [weak self] heard in self?.heardSong(heard) }
        songEar.onProblem = { [weak self] problem in self?.lyricsOn = false; self?.lyricNote = problem; self?.keepAwake.resume() }
        if !apps.contains(program) { program = .dashboard }          // an app that's no longer offered
        ear.onChroma = { [weak self] chroma, level in self?.heard(chroma: chroma, level: level) }
        ear.onHit = { [weak self] hit in self?.heard(hit: hit) }
        // saved games (these have defaults, so they load once everything else is set up)
        wordStreak = defaults.integer(forKey: "wordStreak"); wordWinDay = defaults.integer(forKey: "wordWinDay"); wordDoneDay = defaults.integer(forKey: "wordDoneDay")
        if let saved = defaults.data(forKey: "wordGame").flatMap({ try? JSONDecoder().decode(WordGame.self, from: $0) }) { wordGame = saved }
        else { let today = WordGame.day(Date()); wordGame = WordGame(word: WordGame.daily(day: today), day: today) }
        if let chips = defaults.object(forKey: "blackjackChips") as? Int { blackjack.chips = chips }
        link.rearm = clickRearm
        sound.onPitch = { [weak self] hz in self?.heard(hz) }
        cloudTranslator.onMessage = { [weak self] data in self?.cloudMessage(data) }
        cloudTranslator.onDropped = { [weak self] reason in
            if let self, self.meetingOn { self.stopMeeting(); self.meetingNote = reason; return }
            guard let self, self.translateOn else { return }
            self.translateOn = false; self.translateNote = reason
        }
        listener.onPartial = { [weak self] text in self?.heardPartial(text) }
        listener.onFinal = { [weak self] text in self?.heardFinal(text) }
        api.onState = { [weak self] state in Task { @MainActor in self?.apiState = state } }
        api.handler = { [weak self] request in await self?.answer(request) ?? (404, ["ok": false]) }
        applyAPI()
        link.onHoldExit = { [weak self] in
            guard let self, self.holdSelects else { return false }
            self.input(.select)
            return true
        }
        link.onDoubleClick = { [weak self] in
            if self?.practice(3) == true { return }
            guard let self, self.crownPaging, self.link.isShowing else { return }
            self.gesture(self.doubleClickAction)
        }
        link.onCrown = { [weak self] direction in
            if self?.practicing == true { if direction != 0 { _ = self?.practice(direction > 0 ? 0 : 1) }; return }
            guard let self, self.crownPaging, self.link.isShowing else { return }
            if direction == 0 { self.input(.select) }
            else if !self.scrollingBlock { self.input(direction > 0 ? .next : .previous) }   // in crown-scroll mode the crown just scrolls
        }
        link.onHeadRaise = { [weak self] in
            guard let self, self.link.isShowing else { return }
            if self.practice(2) { return }
            if self.dashAsleep { self.link.record("Look up: dashboard back on."); self.wakeDashboard(); return }
            guard self.headPaging else { return }
            self.link.record("Look up.")
            self.gesture(self.headAction)
        }
        link.onBlockedNotification = { [weak self] package in
            guard let self, self.noticeBlocked, package != Bundle.main.bundleIdentifier else { return }
            self.overlays.push(Card(["Notification", TextLayout.headline(AppNames.name(bundle: package), screen: self.screen)]), seconds: min(self.alertSeconds, 6))
        }
        locator.onMove = { [weak self] in self?.moved() }
        link.onStandbyRaise = { [weak self] in
            self?.link.record("Look up: bringing the page back.")
            self?.wakeDashboard()
        }
        buttons.onPress = { [weak self] direction in
            if self?.link.isStandingBy == true { self?.wakeDashboard(); return }
            guard let self, self.link.isShowing else { return }
            self.gesture(direction > 0 ? self.volumeUpAction : self.volumeDownAction)
        }
        buttons.onDouble = { [weak self] direction in
            if self?.link.isStandingBy == true { self?.wakeDashboard(); return }
            guard let self, self.link.isShowing else { return }
            self.link.record("Volume button double press.")
            self.gesture(direction > 0 ? self.volumeUpDouble : self.volumeDownDouble)
        }
        applyDoubles()
        popFactDue = Date().addingTimeInterval(max(1, popFactMinutes) * 60)
        applyKeepAwake()
        link.onEnded = { [weak self] reason in self?.displayEnded(reason) }
        pc.onNote = { [weak self] note in self?.received(note) }
        Notifier.shared.setUp()
        let made = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(made, forMode: .common)
        ticker = made
        pc.resume()
        Task { await refreshPermissions() }
    }

    var screen: Screen {
        Screen(rows: link.isShowing ? link.rows : textSize.rows,
               columns: textSize == .small ? columnsSmall : columnsLarge, wideColumns: textSize.wideColumns)
    }
    var followed: [String] {
        teams.uppercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    // MARK: Display controls

    func startDisplay() {
        wakeDashboard()
        endedNotice = nil
        link.start(size: textSize, refresh: refreshScreen, finishScrollingText: crownScroll)
        applyKeepAwake()
        tick()
    }

    func stopDisplay() {
        link.stop()
        overlays.clear(); unshown.removeAll(); popupOpen = false
        applyKeepAwake()
        if !inFront && !popUps { pc.pause() }
    }

    func scene(active: Bool) {
        inFront = active
        if active {
            pc.resume()
            Task { await refreshPermissions() }
        } else if !link.isRunning && !popUps {
            pc.pause()                      // nothing keeps the app awake without the display, so don't pretend
        }
        applyKeepAwake()
    }

    private func applyKeepAwake() {
        // Volume-button paging needs the audio session too, so it keeps the app awake while the display is on.
        keepAwake.set((runWhenLocked && (link.isRunning || popUps)) || (volumePaging && link.isRunning))
        buttons.set(volumePaging && link.isRunning)
    }

    private func displayEnded(_ reason: String) {
        overlays.clear()
        applyKeepAwake()
        endedNotice = reason
        if popupOpen {
            // A pop-up couldn't open (glasses away, or something else on their screen). Don't lose what
            // it was for: send it as ordinary notifications instead.
            popupOpen = false
            if notificationsAllowed { for item in unshown { Notifier.shared.post(title: item.title, body: item.body) } }
            unshown.removeAll()
            return
        }
        if !inFront && !popUps { pc.pause() }          // nothing keeps the app awake now; let the PC switch to Apple push
        if !inFront { Notifier.shared.post(title: "Glasses display stopped", body: reason) }
    }

    private func programChanged() {
        wakeDashboard()
        overlays.clear()
        stopTools()
        if program == .facts { factDue = .distantPast }
        if program == .agenda || program == .dashboard { agendaDue = .distantPast }
        pager = AutoPager(); pagesPaused = false
        listEnd = false; agendaStep = 0; weatherStep = nil; mailOpen = false
        tourOpen = false; planeIndex = 0; planesDue = .distantPast; stockPage = 0; stocksDue = .distantPast
        if program == .word { wordCheckDay() }
        if program == .reader { restartReaderTimer() }
        if program == .mail { mailDue = .distantPast }
    }

    // MARK: The loop

    private func tick() {
        let now = Date()
        let awake = inFront || link.isRunning || popUps
        if awake { refreshData(now: now) }
        if link.isRunning || popUps { keepAwake.resume() }
        if popUps, !link.isRunning, !overlays.isEmpty {
            popupOpen = true
            link.start(size: textSize, refresh: refreshScreen, finishScrollingText: crownScroll)
        }

        // Speed read moves on by the clock, and is the one app that sends screens faster than once a second.
        listener.tick()
        if movie.state == .running { let was = movie.state; movie.tick(now: now.timeIntervalSinceReferenceDate); if movie.state != was { link.record("Movie captions: the room went quiet, holding.") } }
        if lyrics.finished(at: now.timeIntervalSinceReferenceDate) { lyrics.reset() }       // the song is over: wait for the next
        if (program == .live || program == .translate || program == .chords || program == .drums || program == .movie || program == .lyrics || program == .meeting), !menuOpen { link.pace = 0.3 }       // captions should keep up with speech
        else if program == .metronome, metroOn, metroVisual, !menuOpen { link.pace = max(0.25, 60.0 / Double(max(1, metroBPM)) * 0.6) }
        else { link.pace = program == .speed && speedPlaying && !menuOpen ? SpeedRead.interval(wpm: speedWPM, chunk: speedSize) : 1.0 }
        if program == .speed, speedPlaying, !menuOpen {
            let words = speedText()
            let step = SpeedRead.interval(wpm: speedWPM, chunk: speedSize)
            if now.timeIntervalSince(speedShownAt) >= step {
                speedIndex = min(words.count, speedIndex + max(1, SpeedRead.chunk(words, at: speedIndex, size: speedSize, width: screen.columns).count))
                speedShownAt = now
                if speedIndex >= words.count { speedPlaying = false }
            }
        }

        // Trivia and the timer move on their own.
        if var playing = round {
            let before = playing
            playing.tick(now: now.timeIntervalSinceReferenceDate)
            if playing != before { round = playing }
        }
        if timer.isDone(now: now), !timerAnnounced {
            timerAnnounced = true
            alert(["TIME'S UP", timer.label], source: .timer)
        }
        if !timer.isDone(now: now) { timerAnnounced = false }

        // Blank dashboard, set to get out of the way: close the page so notifications can show, and
        // open it again as soon as anything wakes the dashboard or an alert comes in.
        if link.isStandingBy {
            if !overlays.isEmpty { wakeDashboard() }
            if !dashAsleep || !dashSleepCloses { link.comeBack() }
        } else if dashAsleep, dashSleepCloses, link.isShowing, overlays.isEmpty, !practicing, !popupOpen {
            link.stepAside()
        }

        var card: Card
        var statusLine: String?
        if popupOpen, !link.isShowing { card = currentCard(now: now) }        // still opening; the alert's clock hasn't started
        else if let alert = overlays.current(now: now.timeIntervalSinceReferenceDate) { card = alert; unshown.removeAll() }
        else if popupOpen {
            popupOpen = false                                                 // everything has been shown: close again
            link.stop(); applyKeepAwake()
            card = currentCard(now: now)
        } else {
            card = currentCard(now: now)
            // Anything taller than the screen is shown a page at a time. Reading stops on the last page;
            // everything else starts over.
            let readingText = !menuOpen && !listEnd && (program == .reader || (program == .news && reading != nil) || (program == .mail && mailOpen) || (program == .tour && tourOpen)
                                                        || (program == .agenda && agendaStep >= 2))
            if crownScroll && readingText {
                // Crown mode: send the text in one block for the glasses to scroll. A block can only be so
                // big, so long text goes up in sections, stepped with "next" like pages.
                var sections = [[String]](), current = [String](), bytes = 0
                for line in card.lines {
                    let cost = line.utf8.count + 1
                    if bytes + cost > 2200, !current.isEmpty { sections.append(current); current = []; bytes = 0 }
                    current.append(line); bytes += cost
                }
                if !current.isEmpty { sections.append(current) }
                let key = "\(card.lines.count)|\(card.lines.first ?? "")"
                if key != sectionKey { sectionKey = key; sectionIndex = 0 }
                sectionIndex = max(0, min(sections.count - 1, sectionIndex))
                var shown = sections.isEmpty ? card.lines : sections[sectionIndex]
                if sections.count > 1 { shown.append("(section \(sectionIndex + 1) of \(sections.count))") }
                card = Card(shown, scrolls: shown.count > screen.rows)
                if pageIndex != sectionIndex { pageIndex = sectionIndex }
                if pageCount != max(1, sections.count) { pageCount = max(1, sections.count) }
            } else {
                pager.paused = pagesPaused
                // the Reader's clock takes a row of its own, so the text pages one row shorter
                let timed = program == .reader && readingText && card.scrolls && screen.rows >= 3
                    ? ReaderClock.Mode(rawValue: readerClock) ?? .off : .off
                card = pager.page(of: card, rows: timed == .off ? screen.rows : screen.rows - 1, now: now.timeIntervalSinceReferenceDate, seconds: pageSeconds, loops: !readingText)
                if pageIndex != pager.index { pageIndex = pager.index }
                if pageCount != pager.count { pageCount = pager.count }
                if timed != .off {
                    statusLine = TextLayout.rightAligned(ReaderClock.line(mode: timed, now: now, started: readerStarted, targetMinutes: readerTargetMinutes,
                                                                          page: pager.index + 1, pages: pager.count), width: screen.columns)
                }
            }
        }
        if centering > 0, !card.scrolls {
            card.lines = TextLayout.centered(Array(card.lines.prefix(screen.rows - (statusLine == nil ? 0 : 1))), width: screen.columns, each: centering == 2)
        }
        if let statusLine {
            var body = Array(card.lines.prefix(screen.rows - 1))
            // keep the clock in its corner: short last pages are padded so it doesn't ride up
            if !readerClockTop { while body.count < screen.rows - 1 { body.append("\u{3000}") } }
            card.lines = readerClockTop ? [statusLine] + body : body + [statusLine]
        }
        let text = card.text(rows: screen.rows)
        if text != preview { preview = text }
        if card.scrolls != previewScrolls { previewScrolls = card.scrolls }
        scrollingBlock = card.scrolls
        if link.isRunning {
            // Each screen goes up with a line of scroll room above it; that is what lets the glasses'
            // reports tell a turn back (select) from a turn forward (next).
            let room = ((crownPaging && crownBack) || practicing) && !card.scrolls
            let sent = room
                ? TextLayout.withScrollRoom(card.lines, rows: screen.rows, marker: "\u{00B7}").joined(separator: "\n") : text
            link.show(sent, scrolls: card.scrolls)
            link.tick()
        }
    }

    // MARK: Crown and button navigation

    enum Input { case next, previous, select }

    /// One step of navigation, from the crown (turn = next, click = select), the volume buttons (up = next,
    /// down = select) or the two buttons on the Display tab.
    ///
    /// The scheme is the same everywhere: "next" moves to the next thing (page, headline, game, event,
    /// message); "select" opens what's showing if it can be opened, goes back if something is open, and
    /// otherwise brings up the menu of apps. Lists end in a stop that also leads to the menu.
    func input(_ what: Input) {
        link.record("Input \(what) on \(program.rawValue)" + (menuOpen ? ", menu open" : "") + (listEnd ? ", at list end" : ""))
        if dashAsleep { wakeDashboard(); return }           // the first touch only brings the dashboard back
        wakeDashboard()
        if !menuOpen, !listEnd, toolInput(what) { return }
        if what == .previous { goBack(); return }
        let next = what == .next
        if menuOpen {
            if next { menuIndex = (menuIndex + 1) % menuTitles.count } else { menuSelect() }
            return
        }
        if listEnd {
            listEnd = false
            if next { restartList() } else { openMenu() }
            return
        }
        let morePages = pageCount > 1 && pageIndex < pageCount - 1
        switch program {
        case .news:
            if reading != nil {
                if !next { stopReading() } else if morePages { pageStep(1) } else { stopReading(); advance(&newsIndex, count: news.count) }
            } else if next { advance(&newsIndex, count: news.count); headlineTurnedAt = Date() } else { readCurrent() }
        case .mail:
            if mailOpen {
                if !next { mailOpen = false } else if morePages { pageStep(1) } else { mailOpen = false; advance(&mailIndex, count: mail.count) }
            } else if next { advance(&mailIndex, count: mail.count) } else if !mail.isEmpty { mailOpen = true; pageRestart() } else { openMenu() }
        case .scores:
            if scoresView == .league {
                if !next { openMenu() } else if morePages { pageStep(1) } else { pageRestart() }
            } else if next {
                let list = Scoreboard.ordered(games, teams: followed)
                let at = list.firstIndex { $0.id == game?.id } ?? -1
                if at + 1 >= list.count { listEnd = true } else { pinnedGame = list[at + 1].id }
            } else { scoresView = scoresView == .box ? .game : .box }
        case .agenda:
            if !next { if agendaStep == 0 { openMenu() } else { agendaStep = 0 } }
            else if morePages { pageStep(1) }
            else if agendaStep >= 1 + week.count { listEnd = true }
            else { agendaStep += 1; pageRestart() }
        case .weather:
            if next { weatherStep = (weatherStep ?? 0) + 1 } else { openMenu() }
        case .trivia:
            if !next { openMenu() }
            else if round == nil || round?.phase == .done { startTrivia() }
            else if round?.phase == .question { triviaReveal() } else { triviaNext() }
        case .facts:
            if !next { openMenu() } else if morePages { pageStep(1) } else { nextFact() }
        case .reader:
            if !next { openMenu() } else if morePages { pageStep(1) } else { pageRestart() }
        case .timer:
            if !next { openMenu() } else if timer.isRunning { timerPause() } else { timerStart() }
        case .dashboard, .message:
            openMenu()
        case .speed, .metronome, .tuner, .picker:
            break                                   // handled in toolInput
        case .live:
            if !next { openMenu() }
            else if livePage < live.pageCount(screen: screen) - 1 { livePage += 1 } else { livePage = 0 }
        case .translate:
            if !next { toggleTranslate() }
        case .feeds:
            if !next { openMenu() } else { refreshFeeds() }
        case .stocks:
            if !next { openMenu() } else { stockPage += 1 }
        case .tour:
            if tourOpen {
                if !next { tourOpen = false } else if morePages { pageStep(1) } else { tourOpen = false; stepPlace(1) }
            } else if next { stepPlace(1) }
            else if places.indices.contains(placeIndex), !places[placeIndex].summary.isEmpty { tourOpen = true; pageRestart() }
            else { tourDue = .distantPast }
        case .word, .blackjack, .twenty, .planes, .chords, .drums, .movie, .lyrics, .meeting:
            break                                   // handled in toolInput
        }
    }

    /// Opens what the menu's arrow is on: a group, the way back, or an app.
    private func menuSelect() {
        if menuHintsLeft > 0 { menuHintsLeft -= 1 }
        if let g = menuGroup, menuGroups.indices.contains(g) {
            let items = menuGroups[g].items
            if menuIndex == 0 || items.isEmpty { menuGroup = nil; menuIndex = g + 1; return }
            menuOpen = false; menuGroup = nil
            program = items[min(menuIndex - 1, items.count - 1)]
        } else if menuIndex == 0 {
            menuOpen = false; program = .dashboard
        } else {
            menuGroup = min(menuIndex - 1, menuGroups.count - 1); menuIndex = 1
        }
    }

    /// The tools take all three inputs themselves. True when the input was used.
    private func toolInput(_ what: Input) -> Bool {
        switch program {
        case .metronome:
            switch what {
            case .next: metroBPM = min(Metronome.range.upperBound, metroBPM + 4)
            case .previous: metroBPM = max(Metronome.range.lowerBound, metroBPM - 4)
            case .select: toggleMetronome()
            }
        case .tuner:
            if what == .select { toggleTuner() }
        case .speed:
            let words = speedText()
            switch what {
            case .select:
                if speedIndex >= words.count { speedIndex = 0; speedPlaying = true } else { speedPlaying.toggle() }
            case .next: speedIndex = min(words.count, speedIndex + 12)
            case .previous: speedIndex = max(0, speedIndex - 12)
            }
            speedAnchor()
        case .movie:
            let at = Date().timeIntervalSinceReferenceDate
            switch what {
            case .next: movie.shift(0.5, now: at)
            case .previous: movie.shift(-0.5, now: at)
            case .select:
                if !movieOn, movieCanListen, movie.state == .waiting, !movie.isEmpty { toggleMovie() } else { movie.toggleHold(now: at) }
            }
        case .meeting:
            switch what {
            case .next: meeting.turn(1, screen: screen)
            case .previous: meeting.turn(-1, screen: screen)
            case .select: if meetingOn { askMeeting(nil) } else { toggleMeeting() }
            }
        case .lyrics:
            let at = Date().timeIntervalSinceReferenceDate
            switch what {
            case .next: lyrics.shift(0.5, now: at)
            case .previous: lyrics.shift(-0.5, now: at)
            case .select:
                if !lyricsOn, lyrics.state == .waiting { toggleLyrics() }          // first click: listen for the song
                else if !lyrics.isEmpty { lyrics.toggleHold(now: at) }
            }
        case .chords:
            switch what {
            case .next: follower.step(1)
            case .previous: follower.step(-1)
            case .select: toggleChords()
            }
        case .drums:
            let names = DrumPattern.library.map(\.name) + ["custom"]
            let at = names.firstIndex(of: drumPattern) ?? 0
            switch what {
            case .next: drumPattern = names[(at + 1) % names.count]
            case .previous: drumPattern = names[(at + names.count - 1) % names.count]
            case .select: toggleDrums()
            }
        case .word:
            wordCheckDay()
            switch what {
            case .next: wordGame.move(1)
            case .previous: wordGame.move(-1)
            case .select:
                if wordGame.over { wordGame = freshWord() }
                else {
                    wordGame.guess()
                    if wordGame.over, let day = wordGame.day {
                        wordDoneDay = day
                        if wordGame.solved { wordStreak = wordWinDay == day - 1 ? wordStreak + 1 : 1; wordWinDay = day } else { wordStreak = 0 }
                    }
                }
            }
        case .blackjack:
            var dice = SystemRandomNumberGenerator()
            switch what {
            case .next: blackjack.hit(using: &dice)
            case .previous: blackjack.double(using: &dice)
            case .select:
                if blackjack.playing { blackjack.stand(using: &dice) } else { blackjack.bet = blackjackBet; blackjack.deal(using: &dice) }
            }
        case .twenty:
            switch twenty.phase {
            case .asking, .guessing:
                let answer: TwentyQuestions.Answer = what == .next ? .yes : (what == .previous ? .no : .unsure)
                if twenty.phase == .guessing, answer == .unsure { break }
                if twenty.answer(answer) { askTwenty() }
            case .waiting: break
            case .failed: if what == .select { askTwenty() }
            case .intro, .aiWon, .playerWon: if what == .select { startTwenty() }
            }
        case .planes:
            switch what {
            case .next: if !planes.isEmpty { planeIndex = (planeIndex + 1) % planes.count }
            case .previous: if !planes.isEmpty { planeIndex = (planeIndex + planes.count - 1) % planes.count }
            case .select: planesDue = .distantPast
            }
        case .picker:
            let all = PickerMode.allCases
            let at = all.firstIndex(of: pickerMode) ?? 0
            switch what {
            case .next: pickerMode = all[(at + 1) % all.count]
            case .previous: pickerMode = all[(at + all.count - 1) % all.count]
            case .select: roll()
            }
        default:
            return false
        }
        return true
    }

    // MARK: Music trainers

    private func loadChords() {
        let chart = chordSong == "custom" ? chordText : (ChordChart.songs.first { $0.id == chordSong }?.chart ?? "")
        follower = ChordFollower(steps: ChordChart.parse(chart))
    }
    private var chordTitle: String { ChordChart.songs.first { $0.id == chordSong }?.title ?? "My chart" }
    func restartChords() { follower.restart() }
    func toggleChords() {
        if chordOn { ear.stop(); chordOn = false; keepAwake.resume(); return }
        musicNote = ""
        Task {
            let problem = await ear.start(.chords)
            self.chordOn = problem == nil; self.drumOn = false
            self.musicNote = problem ?? ""
        }
    }
    private func heard(chroma: [Double], level: Double) {
        guard chordOn, program == .chords, !menuOpen else { return }
        if follower.hear(chroma: chroma, level: level), link.isRunning { tick() }
    }

    private func loadDrums() {
        let pattern = drumPattern == "custom" ? DrumPattern.parse(name: "My pattern", drumText) : DrumPattern.library.first { $0.name == drumPattern }
        trainer = DrumTrainer(pattern: pattern ?? DrumPattern(name: "My pattern", bars: []))
    }
    func restartDrums() { trainer.restart() }
    func toggleDrums() {
        if drumOn { ear.stop(); drumOn = false; drumCalibration = nil; keepAwake.resume(); return }
        musicNote = ""
        Task {
            let problem = await ear.start(.drums)
            self.drumOn = problem == nil; self.chordOn = false
            self.musicNote = problem ?? ""
        }
    }
    private func heard(hit: DrumHit) {
        guard drumOn else { return }
        // sensitivity 5 is the ear's own threshold; each step either way moves the loudness a hit must reach
        let quiet = pow(1.6, Double(5 - drumSensitivity)) * 0.004
        guard hit.level >= quiet else { return }
        if drumCalibration != nil { calibrate(with: hit); return }
        let drums = drumKit.identify(hit)
        drumHeard = Drum.allCases.filter { drums.contains($0) }.map(\.name).joined(separator: " + ")
        guard program == .drums, !menuOpen else { return }
        _ = trainer.hit(drums, at: hit.time)
        if link.isRunning { tick() }
    }

    private static let calibrationOrder: [Drum] = [.kick, .snare, .hat, .tom]
    private func calibrationPrompt() -> String {
        let drum = HubModel.calibrationOrder[calibrationStage]
        return "Hit the \(drum.name) \(4 - calibrationHits.count) more time\(calibrationHits.count == 3 ? "" : "s"), about a second apart."
    }
    func startCalibration() {
        calibrationStage = 0; calibrationHits = []; calibrationKit = DrumKit(voices: [:])
        Task {
            if !self.drumOn {
                let problem = await self.ear.start(.drums)
                self.drumOn = problem == nil; self.chordOn = false; self.musicNote = problem ?? ""
            }
            if self.drumOn { self.drumCalibration = self.calibrationPrompt() }
        }
    }
    func cancelCalibration() { drumCalibration = nil }
    func skipCalibrationStage() { calibrationHits = []; nextCalibrationStage() }
    func forgetKit() { drumKit = DrumKit.standard }
    private func calibrate(with hit: DrumHit) {
        // hits less than a third of a second after the last are the same drum still ringing
        if let last = calibrationHits.last, hit.time - last.time < 0.3 { return }
        calibrationHits.append(hit)
        if calibrationHits.count >= 4 {
            if let voice = DrumKit.learn(calibrationHits) { calibrationKit.voices[HubModel.calibrationOrder[calibrationStage]] = voice }
            calibrationHits = []
            nextCalibrationStage()
        } else { drumCalibration = calibrationPrompt() }
    }
    private func nextCalibrationStage() {
        calibrationStage += 1
        if calibrationStage < HubModel.calibrationOrder.count { drumCalibration = calibrationPrompt(); return }
        drumCalibration = nil
        // a kit needs at least a kick and a snare to be worth using
        if calibrationKit.voices[.kick] != nil, calibrationKit.voices[.snare] != nil {
            calibrationKit.calibrated = true
            drumKit = calibrationKit
            musicNote = "Learned your kit."
        } else { musicNote = "Not enough to go on. Teach it at least the kick and the snare." }
    }

    // MARK: Games

    private func freshWord() -> WordGame {
        let today = WordGame.day(Date())
        if wordDoneDay != today { return WordGame(word: WordGame.daily(day: today), day: today) }
        var dice = SystemRandomNumberGenerator()
        return WordGame(word: WordGame.random(using: &dice, not: wordGame.word))
    }
    /// A daily word left over from an earlier day gives way to today's.
    private func wordCheckDay() {
        if let day = wordGame.day, day != WordGame.day(Date()) { wordGame = freshWord() }
    }
    func newWord() {
        var dice = SystemRandomNumberGenerator()
        wordGame = WordGame(word: WordGame.random(using: &dice, not: wordGame.word))
    }
    func resetChips() { blackjack = Blackjack() }

    func startTwenty() { twenty.start(); askTwenty() }
    private func askTwenty() {
        let key = aiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { twenty.phase = .failed("Add your AI key in the app, under Apps > 20 questions."); return }
        twenty.phase = .waiting
        twentyRun += 1
        let run = twentyRun, messages = twenty.messages()
        let model = aiModel.trimmingCharacters(in: .whitespaces).isEmpty ? "claude-haiku-5-5" : aiModel.trimmingCharacters(in: .whitespaces)
        Task {
            let answer = await AIClient.ask(key: key, model: model, system: TwentyQuestions.system, messages: messages)
            guard self.twentyRun == run, self.twenty.phase == .waiting else { return }
            if let text = answer.text { self.twenty.take(reply: text) }
            else { self.twenty.phase = .failed(answer.problem ?? "Couldn't reach the AI.") }
        }
    }

    // MARK: Nearby

    private func stepPlace(_ by: Int) {
        if !places.isEmpty { placeIndex = ((placeIndex + by) % places.count + places.count) % places.count }
        pageRestart()
    }

    /// The phone moved: measure the known places again and say so if one is now close.
    private func moved() {
        guard let latitude = locator.latitude, let longitude = locator.longitude, !places.isEmpty else { return }
        let shown = places.indices.contains(placeIndex) ? places[placeIndex].id : nil
        places = Tour.moved(places, latitude: latitude, longitude: longitude)
        if tourOpen, let shown, let at = places.firstIndex(where: { $0.id == shown }) { placeIndex = at }
        announcePlaces()
    }
    private func announcePlaces() {
        guard let near = places.first(where: { $0.distance < 250 && !tourSeen.contains($0.id) }) else { return }
        tourSeen.insert(near.id)
        if tourAnnounce, program != .tour { alert(["Nearby", near.title, Tour.whereLine(near, metric: metricUnits)], source: .tour) }
    }

    private func refreshNearby(now: Date) {
        let wantsPlanes = program == .planes && (link.isRunning || inFront)
        let wantsTour = (program == .tour && (link.isRunning || inFront)) || (tourAnnounce && (link.isRunning || popUps))
        locator.set(wantsPlanes || wantsTour)
        guard let latitude = locator.latitude, let longitude = locator.longitude else { return }
        if wantsPlanes, now >= planesDue, let url = Planes.url(latitude: latitude, longitude: longitude), fetching.insert("planes").inserted {
            planesDue = now.addingTimeInterval(12)
            Task {
                let answer = await FeedFetch.get(url, headers: [:])
                self.fetching.remove("planes")
                if let data = answer.data, let fresh = Planes.parse(data, latitude: latitude, longitude: longitude) {
                    let shown = self.planes.indices.contains(self.planeIndex) ? self.planes[self.planeIndex].id : nil
                    self.planes = fresh; self.planeNote = ""
                    self.planeIndex = fresh.firstIndex { $0.id == shown } ?? min(self.planeIndex, max(0, fresh.count - 1))
                } else if self.planes.isEmpty { self.planeNote = answer.problem ?? "Couldn't read the flight data." }
            }
        }
        if program == .planes, planes.indices.contains(planeIndex) {
            let callsign = planes[planeIndex].callsign
            if !callsign.isEmpty, let url = Planes.routeURL(callsign: callsign), routesAsked.insert(callsign).inserted {
                Task {
                    let answer = await FeedFetch.get(url, headers: [:])
                    if let data = answer.data, let route = Planes.route(data) { self.planeRoutes[callsign] = route }
                }
            }
        }
        if wantsTour {
            let far = tourAt.map { Geo.distance(latitude, longitude, $0.latitude, $0.longitude) > 300 } ?? true
            if far || now >= tourDue, let url = Tour.url(latitude: latitude, longitude: longitude), fetching.insert("tour").inserted {
                tourDue = now.addingTimeInterval(600); tourAt = (latitude, longitude)
                Task {
                    let answer = await FeedFetch.get(url, headers: ["User-Agent": "GlassesHub/2.0 (iPhone app; walking tour)"])
                    self.fetching.remove("tour")
                    if let data = answer.data, let fresh = Tour.parse(data, latitude: latitude, longitude: longitude) {
                        let shown = self.places.indices.contains(self.placeIndex) ? self.places[self.placeIndex].id : nil
                        self.places = fresh; self.tourNote = ""
                        if let at = fresh.firstIndex(where: { $0.id == shown }), self.tourOpen { self.placeIndex = at }
                        else { self.tourOpen = false; self.placeIndex = min(self.placeIndex, max(0, fresh.count - 1)) }
                        self.announcePlaces()
                    } else {
                        if self.places.isEmpty { self.tourNote = answer.problem ?? "Couldn't read Wikipedia's answer." }
                        self.tourDue = Date().addingTimeInterval(60); self.tourAt = nil
                    }
                }
            }
        }
    }

    // MARK: Movie captions

    private func loadMovie() {
        let cues = movieCurrent.isEmpty ? [] : SubtitleFile.parse(SubtitleShelf.read(movieCurrent + ".srt") ?? "")
        var fresh = MovieTracker(cues: cues)
        fresh.holdsWhenQuiet = movieHolds
        movie = fresh
    }

    /// Keeps a subtitle file and makes it the one showing. False when it isn't a subtitle file.
    func addMovie(title: String, detail: String, text: String) -> Bool {
        guard !SubtitleFile.parse(text).isEmpty else { return false }
        let id = UUID().uuidString
        guard SubtitleShelf.save(text, as: id + ".srt") else { return false }
        movieLibrary.insert(MovieEntry(id: id, title: title, detail: detail), at: 0)
        for old in movieLibrary.dropFirst(30) { SubtitleShelf.remove(old.id + ".srt") }      // the shelf holds thirty
        movieLibrary = Array(movieLibrary.prefix(30))
        movieCurrent = id
        return true
    }

    func removeMovies(at offsets: IndexSet) {
        for index in offsets where movieLibrary.indices.contains(index) {
            let entry = movieLibrary[index]
            SubtitleShelf.remove(entry.id + ".srt")
            if entry.id == movieCurrent { if movieOn { stopMovie() }; movieCurrent = "" }
        }
        movieLibrary.remove(atOffsets: offsets)
    }

    /// Back to waiting for the first line, as when a film is started over.
    func restartMovie() { movie.reset() }
    func nudgeMovie(_ seconds: Double) { movie.shift(seconds, now: Date().timeIntervalSinceReferenceDate) }
    func holdMovie() { movie.toggleHold(now: Date().timeIntervalSinceReferenceDate) }

    func toggleMovie() {
        if movieOn { stopMovie(); return }
        guard !movie.isEmpty else { movieNote = "Pick a movie or show first."; return }
        guard movieCanListen else { movieNote = ""; return }
        if translateOn { stopTranslate() }
        if meetingOn { stopMeeting() }
        movieNote = "Starting…"
        Task {
            if let problem = await listener.start(locale: SubtitleSearch.speech(movieAudio)) { self.movieNote = problem; return }
            self.movieOn = true
            self.movieNote = ""
        }
    }

    func stopMovie() {
        guard movieOn else { return }
        listener.stop()
        movieOn = false
        keepAwake.resume()
    }

    // MARK: Lyrics

    private func loadLyrics() {
        let text = lyricCurrent.isEmpty ? "" : (LyricsShelf.read(lyricCurrent + ".lrc") ?? "")
        lyrics = LyricsTracker(lines: LyricsFile.parse(text).lines)
    }

    /// Keeps a song's timed lyrics and makes it the one showing. False when the text has no timed lines.
    @discardableResult
    func addLyrics(title: String, artist: String, text: String) -> Bool {
        guard !LyricsFile.parse(text).lines.isEmpty else { return false }
        // the same song again replaces the copy already kept
        if let old = lyricLibrary.first(where: { SongName.same($0.title, title) && SongName.key($0.artist) == SongName.key(artist) }) {
            LyricsShelf.remove(old.id + ".lrc")
            lyricLibrary.removeAll { $0.id == old.id }
        }
        let id = UUID().uuidString
        guard LyricsShelf.save(text, as: id + ".lrc") else { return false }
        lyricLibrary.insert(LyricEntry(id: id, title: title, artist: artist), at: 0)
        for old in lyricLibrary.dropFirst(200) { LyricsShelf.remove(old.id + ".lrc") }       // the shelf holds two hundred
        lyricLibrary = Array(lyricLibrary.prefix(200))
        lyricCurrent = id
        return true
    }

    func removeLyrics(at offsets: IndexSet) {
        for index in offsets where lyricLibrary.indices.contains(index) {
            let entry = lyricLibrary[index]
            LyricsShelf.remove(entry.id + ".lrc")
            if entry.id == lyricCurrent { lyricCurrent = "" }
        }
        lyricLibrary.remove(atOffsets: offsets)
    }

    func restartLyrics() { lyrics.reset() }
    func nudgeLyrics(_ seconds: Double) { lyrics.shift(seconds, now: Date().timeIntervalSinceReferenceDate) }
    func holdLyrics() { lyrics.toggleHold(now: Date().timeIntervalSinceReferenceDate) }

    func toggleLyrics() {
        if lyricsOn { stopLyrics(); return }
        if translateOn { stopTranslate() }
        if movieOn { stopMovie() }
        if meetingOn { stopMeeting() }
        lyricNote = "Starting…"
        lyricMisses = []
        Task {
            if let problem = await songEar.start() { self.lyricNote = problem; return }
            self.lyricsOn = true
            self.lyricNote = ""
        }
    }

    func stopLyrics() {
        guard lyricsOn else { return }
        songEar.stop()
        lyricsOn = false
        keepAwake.resume()
    }

    /// The phone recognised the song that's playing and how far in it is.
    private func heardSong(_ heard: SongEar.Heard) {
        guard lyricsOn, !heard.title.isEmpty else { return }
        func place() -> Double { heard.offset + Date().timeIntervalSince(heard.at) }
        func follow() {
            let now = Date().timeIntervalSinceReferenceDate
            // leave a clock that is already right alone, and a pause the wearer asked for
            if lyrics.state == .held { return }
            if lyrics.state == .running, let here = lyrics.position(at: now), abs(here - place()) < 0.4 { return }
            lyrics.sync(to: place(), now: now)
            if program == .lyrics, link.isRunning { tick() }
        }
        let match = lyricLibrary.first { SongName.same($0.title, heard.title) && (heard.artist.isEmpty || $0.artist.isEmpty || SongName.same($0.artist, heard.artist)) }
            ?? lyricLibrary.first { SongName.same($0.title, heard.title) }
        if let match {
            if match.id != lyricCurrent { lyricCurrent = match.id; link.record("Lyrics: now playing \(heard.title).") }
            lyricNote = ""
            follow()
            return
        }
        let name = heard.artist.isEmpty ? heard.title : "\(heard.title) by \(heard.artist)"
        let key = SongName.key(heard.title) + "/" + SongName.key(heard.artist)
        guard lyricFetch else { lyricCurrent = ""; lyricNote = "Heard \(name). Its lyrics aren't on this iPhone."; return }
        if lyricMisses.contains(key) || lyricFetching == key { return }
        lyricFetching = key
        lyricCurrent = ""
        lyricNote = "Heard \(name). Finding the words…"
        Task {
            defer { if self.lyricFetching == key { self.lyricFetching = "" } }
            do {
                if let song = try await LyricsSearch.find(title: heard.title, artist: heard.artist),
                   self.addLyrics(title: heard.title, artist: heard.artist, text: song.synced) {
                    self.link.record("Lyrics: fetched \(heard.title).")
                    self.lyricNote = ""
                    if self.lyricsOn { follow() }
                } else {
                    self.lyricMisses.insert(key)
                    self.lyricNote = "No timed lyrics found for \(name)."
                }
            } catch { self.lyricNote = error.localizedDescription }
        }
    }

    // MARK: Meeting assist

    func toggleMeeting() {
        if meetingOn { stopMeeting(); return }
        if translateOn { stopTranslate() }
        if movieOn { stopMovie() }
        if lyricsOn { stopLyrics() }
        meetingNote = "Starting…"
        meeting.reset(); meetingCloud = CloudCaption(); meetingSeen = ""
        let language = TranslateLanguage.named(meetingLanguage)
        let soniox = meetingEars == "soniox"
        Task {
            var problem: String?
            if soniox {
                problem = await cloudTranslator.start(key: sonioxKey, from: language.cloud, to: nil, speakers: false)
            } else if language.cloudOnly {
                problem = "\(language.name) only works with Soniox. Choose Soniox under \"Listen with\"."
            } else {
                listener.punctuate = true
                problem = await listener.start(locale: meetingLanguage)
                if problem != nil { listener.punctuate = false }
            }
            if let problem { self.meetingNote = problem; return }
            self.meetingOn = true
            self.meetingNote = ""
        }
    }

    func stopMeeting() {
        guard meetingOn else { return }
        listener.stop(); listener.punctuate = false
        cloudTranslator.stop()
        meetingOn = false; meetingBusy = false
        meetingRun += 1                                     // an answer still on its way is dropped
        keepAwake.resume()
    }

    /// Clears the answer on show and goes back to listening.
    func clearMeetingAnswer() { meeting.clearAnswer(); meetingNote = "" }

    private func meetingCloudMessage(_ data: Data) {
        switch meetingCloud.take(data) {
        case .failed(let message): stopMeeting(); meetingNote = "Soniox: " + message; return
        case .finished: stopMeeting(); return
        case .updated, .none: break
        }
        let settled = meetingCloud.settled
        let added = MeetingAssist.added(old: meetingSeen, new: settled)
        meetingSeen = settled
        meeting.partial = meetingCloud.pending.trimmingCharacters(in: .whitespacesAndNewlines)
        let questions = meeting.stream(added, at: Date().timeIntervalSinceReferenceDate)
        if meetingAuto, let question = questions.last { askMeeting(question) }
    }

    /// Puts the recent conversation to the AI. With a question, it was spotted by itself; without, the
    /// wearer asked for help.
    func askMeeting(_ question: String?) {
        let byItself = question != nil
        if byItself, meetingBusy || Date().timeIntervalSince(meetingAskedAt) < 6 { return }      // not on every sentence
        let openai = meetingProvider == "openai"
        let key = (openai ? openaiKey : aiKey).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { meetingNote = "Add your \(openai ? "OpenAI" : "Anthropic") API key in the app, under Apps > Meeting assist."; return }
        guard meeting.hasHeard else { meetingNote = "Nothing heard yet."; return }
        let typed = (openai ? openaiModel : aiModel).trimmingCharacters(in: .whitespaces)
        let model = typed.isEmpty ? (openai ? HubModel.openaiDefault : "claude-haiku-5-5") : typed
        let system = MeetingAssist.system(prompt: meetingPrompt, notes: meetingNotes, words: meetingWords)
        let ask = meeting.request(question: question)
        // An answer being read stays up while a new one is fetched by itself; asking by hand clears it.
        if !byItself { meeting.clearAnswer() }
        if meeting.answer.isEmpty { meeting.show("", for: question ?? "") }
        meetingAskedAt = Date(); meetingBusy = true; meetingNote = ""
        meetingRun += 1
        let mine = meetingRun
        Task {
            let result = await AIClient.ask(provider: openai ? "openai" : "anthropic", key: key, model: model, system: system,
                                            messages: [["role": "user", "content": ask]], maxTokens: 300)
            guard mine == self.meetingRun else { return }                // stopped, or a newer question went out
            self.meetingBusy = false
            if let text = result.text {
                let tidy = MeetingAssist.tidy(text)
                if tidy.isEmpty || tidy == "-" || tidy == "\u{2014}" {
                    if !byItself { self.meetingNote = "Nothing to add right now." }
                } else {
                    self.meeting.show(text, for: question ?? "")
                    self.link.record("Meeting assist: answered\(byItself ? " a question it heard" : "").")
                }
            } else {
                self.meetingNote = result.problem ?? "The AI didn't answer."
            }
            if self.program == .meeting, self.link.isRunning { self.tick() }
        }
    }

    // MARK: Live translate

    func toggleTranslate() {
        if translateOn { stopTranslate(); return }
        guard translateFrom != translateTo else { translateNote = "Pick two different languages."; return }
        if meetingOn { stopMeeting() }
        if translateEngine == "soniox" {
            translateNote = "Connecting…"
            cloud = CloudCaption(labelSpeakers: translateSpeakers)
            let from = TranslateLanguage.named(translateFrom).cloud, to = TranslateLanguage.named(translateTo).cloud
            Task {
                if let problem = await cloudTranslator.start(key: sonioxKey, from: from, to: to, speakers: translateSpeakers) {
                    self.translateNote = problem; return
                }
                self.translateOn = true
                self.translateNote = ""
            }
            return
        }
        if let only = [translateFrom, translateTo].map({ TranslateLanguage.named($0) }).first(where: { $0.cloudOnly }) {
            translateNote = "\(only.name) only works with Soniox. Choose Soniox under \"Translate with\"."; return
        }
        guard #available(iOS 18.0, *) else { translateNote = "Translating on the iPhone needs iOS 18 or later."; return }
        translateNote = "Starting…"
        finishedPhrases.removeAll(); phraseNow = ""; heardNow = ""; finalJobs.removeAll(); partialJob = nil
        Task {
            if let problem = await listener.start(locale: translateFrom) { self.translateNote = problem; return }
            self.translationRun += 1
            self.translateOn = true
            self.translateNote = ""
            self.translationPair = (TranslateLanguage.named(self.translateFrom).translation, TranslateLanguage.named(self.translateTo).translation)
        }
    }

    func stopTranslate() {
        guard translateOn else { return }
        listener.stop()
        cloudTranslator.stop()
        translateOn = false
        translationRun += 1
        translationPair = nil
        finalJobs.removeAll(); partialJob = nil
        keepAwake.resume()
    }

    private func restartTranslate() { stopTranslate(); toggleTranslate() }

    private func cloudMessage(_ data: Data) {
        if meetingOn { meetingCloudMessage(data); return }
        guard translateOn, translateEngine == "soniox" else { return }
        switch cloud.take(data) {
        case .failed(let message):
            cloudTranslator.stop(); translateOn = false
            translateNote = "Soniox: " + message
        case .finished:
            cloudTranslator.stop(); translateOn = false
        case .updated, .none:
            break
        }
        if program == .translate, link.isRunning { tick() }
    }

    private func heardPartial(_ text: String) {
        if meetingOn { meeting.partial = text; return }
        if movieOn {
            if movie.hear(text, at: Date().timeIntervalSinceReferenceDate), program == .movie, link.isRunning { tick() }
            return
        }
        guard translateOn else { return }
        heardNow = text
        // translate the phrase as it grows, but not on every word
        if Date().timeIntervalSince(partialAskedAt) > 0.6 {
            partialAskedAt = Date(); jobCounter += 1
            partialJob = TranslationJob(id: jobCounter, text: text, final: false)
        }
    }

    private func heardFinal(_ text: String) {
        if meetingOn {
            if let question = meeting.hear(text, at: Date().timeIntervalSinceReferenceDate), meetingAuto { askMeeting(question) }
            return
        }
        guard translateOn else { return }
        heardNow = ""; partialJob = nil
        jobCounter += 1
        finalJobs.append(TranslationJob(id: jobCounter, text: text, final: true))
    }

    /// The next thing to translate: finished phrases in order, then the newest look at the current one.
    func nextTranslationJob() -> TranslationJob? {
        if !finalJobs.isEmpty { return finalJobs.removeFirst() }
        defer { partialJob = nil }
        return partialJob
    }

    func finishTranslation(_ job: TranslationJob, _ translated: String) {
        guard translateOn else { return }
        let line = translateShowsOriginal && job.final ? job.text + "\n> " + translated : translated
        if job.final {
            finishedPhrases.append(line); phraseNow = ""
            if finishedPhrases.count > 40 { finishedPhrases.removeFirst(finishedPhrases.count - 40) }
        } else if finalJobs.isEmpty {
            phraseNow = translated
        }
        if program == .translate, link.isRunning { tick() }
    }

    private func translateCard(screen: Screen) -> Card {
        let from = TranslateLanguage.named(translateFrom).name, to = TranslateLanguage.named(translateTo).name
        if !translateNote.isEmpty { return Card(["Live translate"] + TextLayout.wrap(translateNote, width: screen.columns)) }
        guard translateOn else { return Card(["Live translate", "\(from) > \(to)", "Look up to start listening"]) }
        if translateEngine == "soniox" {
            let lines = cloud.lines(screen: screen)
            return lines.isEmpty ? Card(["Live translate", "\(from) > \(to)", "Listening…"]) : Card(lines)
        }
        var text = finishedPhrases.joined(separator: "\n")
        if !phraseNow.isEmpty { text += (text.isEmpty ? "" : "\n") + phraseNow }
        let lines = TextLayout.wrap(text, width: screen.columns)
        guard !lines.isEmpty else { return Card(["Live translate", "\(from) > \(to)", "Listening…"]) }
        return Card(Array(lines.suffix(screen.rows)))
    }

    // MARK: Live text

    private func applyAPI() {
        if apiOn { api.start(port: UInt16(clamping: max(1024, apiPort))) } else { api.stop(); apiState = "Off." }
    }

    /// Text from outside the app: the local API, a Shortcuts action or a glasseshub:// link.
    /// `start` also turns the display on if it's off.
    func showLive(_ text: String, append: Bool, start: Bool = false) {
        live.show(text, append: append)
        liveReceivedAt = Date()
        livePage = 0
        if start, !link.isRunning { startDisplay() }
        if liveSwitches, program != .live { program = .live }
        if program == .live, link.isRunning { tick() }                 // don't wait for the next quarter second
    }
    func clearLive() { live.clear() }

    /// Opens a glasseshub:// link: glasseshub://show?text=Hello&append=1&start=1, glasseshub://clear
    func open(url: URL) {
        guard url.scheme?.lowercased() == "glasseshub" else { return }
        let fields = LocalRequest.fields(url.query(percentEncoded: true) ?? "")
        func truthy(_ key: String) -> Bool { ["1", "true", "yes"].contains((fields[key] ?? "").lowercased()) }
        switch (url.host() ?? "").lowercased() {
        case "show": if let text = fields["text"] { showLive(text, append: truthy("append"), start: truthy("start")) }
        case "clear": clearLive()
        case "start": if !link.isRunning { startDisplay() }
        case "stop": if link.isRunning { stopDisplay() }
        default: break
        }
    }

    private func answer(_ request: LocalRequest) -> (Int, [String: Any]) {
        let state: [String: Any] = ["ok": true, "display": link.isShowing ? "showing" : (link.isRunning ? "starting" : "off"), "app": program.rawValue]
        if request.method == "OPTIONS" { return (200, ["ok": true]) }      // a web page asking permission first
        switch request.path.lowercased() {
        case "/show", "/text":
            let (text, append) = request.textAndAppend
            guard let text else { return (400, ["ok": false, "error": "Send the text as ?text=..., as JSON {\"text\": \"...\"}, or as a plain body."]) }
            let start = ["1", "true", "yes"].contains((request.query["start"] ?? "").lowercased())
            showLive(text, append: append, start: start)
            return (200, state)
        case "/clear": clearLive(); return (200, state)
        case "/status", "/": return (200, state)
        default: return (404, ["ok": false, "error": "Unknown path. Use /show, /clear or /status."])
        }
    }

    // MARK: Tools

    func toggleMetronome() {
        if metroOn { sound.stopMetronome() } else { sound.startMetronome(bpm: metroBPM, beats: metroBeats) }
        metroOn = sound.metronomeOn
        restartBeat()
    }

    /// Lines the beat counter up with the clicks, which have just (re)started from beat one.
    private func restartBeat() {
        beatTimer?.invalidate(); beatTimer = nil
        metroBeat = 0
        guard metroOn, metroVisual else { return }
        let interval = 60.0 / Double(max(1, metroBPM))
        let first = Date().addingTimeInterval(max(0.01, interval - Double(metroLeadMs) / 1000))
        let made = Timer(fire: first, interval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.beat() }
        }
        RunLoop.main.add(made, forMode: .common)
        beatTimer = made
    }

    private func beat() {
        guard metroOn else { return }
        metroBeat = (metroBeat + 1) % max(1, metroBeats)
        tick()                                      // send this beat's screen now, not on the next quarter second
    }

    func toggleTuner() {
        if tunerOn {
            sound.stopListening(); tunerOn = false; tunerReading = nil
            keepAwake.resume()
            return
        }
        tunerNote = ""
        Task {
            let started = await sound.startListening()
            self.tunerOn = started
            self.tunerNote = started ? "" : "Allow the microphone for Glasses Hub in the iPhone's Settings."
        }
    }

    private func heard(_ hz: Double?) {
        if let hz, let reading = TunerReading(hz: hz) {
            tunerReading = reading; tunerHeardAt = Date()
        } else if Date().timeIntervalSince(tunerHeardAt) > 2 {
            tunerReading = nil
        }
    }

    private func speedText() -> [String] {
        let key = readerText.hashValue
        if speedWords.key != key { speedWords = (key, SpeedRead.words(of: readerText)) }
        return speedWords.words
    }
    private func speedAnchor() { speedShownAt = Date() }
    func toggleSpeedRead() { _ = toolInput(.select) }
    func restartSpeedRead() { speedIndex = 0; speedAnchor() }

    func roll() {
        pickerResult = Picker.roll(pickerMode, options: Picker.options(from: pickerOptions))
        pickerRolledAt = Date()
    }

    private func stopTools() {
        if metroOn { sound.stopMetronome(); metroOn = false; restartBeat() }
        if tunerOn { sound.stopListening(); tunerOn = false; tunerReading = nil }
        if (chordOn && program != .chords) || (drumOn && program != .drums) { ear.stop(); chordOn = false; drumOn = false; drumCalibration = nil }
        if translateOn, program != .translate { stopTranslate() }
        if movieOn, program != .movie { stopMovie() }
        if lyricsOn, program != .lyrics { stopLyrics() }
        if meetingOn, program != .meeting { stopMeeting() }
        speedPlaying = false
    }

    /// The crown turned backwards: the previous page, item or view. Never opens or closes anything.
    private func goBack() {
        if menuOpen { let n = menuTitles.count; menuIndex = (menuIndex + n - 1) % n; return }
        if listEnd { listEnd = false; return }                     // back from the end stop to the last item
        let earlierPage = pageCount > 1 && pageIndex > 0
        switch program {
        case .news:
            if reading != nil { if earlierPage { pageStep(-1) } }
            else if newsIndex > 0 { newsIndex -= 1; headlineTurnedAt = Date() }
        case .mail:
            if mailOpen { if earlierPage { pageStep(-1) } } else if mailIndex > 0 { mailIndex -= 1 }
        case .scores:
            if scoresView == .league { if earlierPage { pageStep(-1) } }
            else {
                let list = Scoreboard.ordered(games, teams: followed)
                if let at = list.firstIndex(where: { $0.id == game?.id }), at > 0 { pinnedGame = list[at - 1].id }
            }
        case .agenda:
            if earlierPage { pageStep(-1) } else if agendaStep > 0 { agendaStep -= 1; pageRestart() }
        case .weather:
            weatherStep = max(0, (weatherStep ?? 0) + 2)             // three views: two forward is one back
        case .stocks:
            stockPage -= 1
        case .tour:
            if tourOpen { if earlierPage { pageStep(-1) } } else { stepPlace(-1) }
        case .reader:
            if earlierPage { pageStep(-1) } else { restartReaderTimer() }       // back on the first page: zero the timer
        case .facts:
            if earlierPage { pageStep(-1) }
        case .live:
            if livePage > 0 { livePage -= 1 }
        case .trivia, .timer, .dashboard, .message, .speed, .metronome, .tuner, .picker, .translate, .feeds, .word, .blackjack, .twenty, .planes, .chords, .drums, .movie, .lyrics, .meeting:
            break
        }
    }

    private func advance(_ index: inout Int, count: Int) {
        if count == 0 || index >= count - 1 { listEnd = count > 0 } else { index += 1 }
        pageRestart()
    }
    private func restartList() {
        switch program {
        case .news: newsIndex = 0; headlineTurnedAt = Date()
        case .mail: mailIndex = 0
        case .scores: pinnedGame = ""
        case .agenda: agendaStep = 0
        default: break
        }
    }
    /// What a look up or a double click does: 0 next, 1 select, 2 the apps menu (again to close it).
    private func gesture(_ action: Int) {
        if action == 2 { wakeDashboard() }                  // the menu opens straight from a blank dashboard
        switch action {
        case 0: input(.next)
        case 1: input(.select)
        case 3: input(.previous)
        case 4: break
        case 5:
            wakeDashboard()
            if menuOpen { closeMenu() }
            program = .dashboard
        default:
            link.record("Apps menu " + (menuOpen ? "closed." : "opened."))
            if menuOpen { closeMenu() } else { openMenu() }
        }
    }

    /// A step sent from outside the app: a Shortcut, the Action button, Back Tap, Siri.
    func remote(_ action: Int) {
        if link.isStandingBy { wakeDashboard(); return }
        guard link.isShowing else { return }
        link.record("Shortcut action.")
        gesture(action)
    }
    func toggleDisplay() { if link.isRunning { stopDisplay() } else { startDisplay() } }

    /// The control on the glasses that's set to select, for the menu's reminder.
    private var selectControl: String? {
        if headPaging, headAction == 1 { return "Look up" }
        if crownPaging, doubleClickAction == 1 { return "Double click" }
        return nil
    }

    func startPractice() {
        practiced = [false, false, false, false]
        practicing = true
        if !link.isRunning { startDisplay() }
    }
    func stopPractice() { practicing = false }
    /// Ticks a control off while practising. True when the report was used up by the practice.
    private func practice(_ step: Int) -> Bool {
        guard practicing, link.isShowing, practiced.indices.contains(step) else { return false }
        practiced[step] = true
        link.record("Controls check: \(["turn forward", "turn back", "look up", "double click"][step]) works.")
        return true
    }

    private func openMenu() {
        // Always the top level, with the arrow on where the current app lives.
        menuGroup = nil
        menuIndex = (menuGroups.firstIndex { $0.items.contains(program) }).map { $0 + 1 } ?? 0
        menuOpen = true
    }
    func closeMenu() { menuOpen = false; menuGroup = nil; listEnd = false }

    func pageStep(_ by: Int) { sectionIndex += by; pager.step(by, now: Date().timeIntervalSinceReferenceDate) }
    func pageRestart() {
        sectionIndex = 0; pager.restart(now: Date().timeIntervalSinceReferenceDate); pagesPaused = false
        if program == .reader { restartReaderTimer() }
    }
    func togglePagesPaused() { pagesPaused.toggle() }

    private var glyphs: Glyphs { Glyphs(glyphStyle) }
    /// Which of `count` views is up, for programs that take turns.
    private func turn(_ count: Int, now: Date) -> Int { count < 2 ? 0 : Int(now.timeIntervalSinceReferenceDate / (pageSeconds == 0 ? 10 : max(4, pageSeconds))) % count }
    private func lines(of text: String) -> [String] {
        let key = "\(screen.columns)|\(text.utf8.count)|\(text.hashValue)"
        if wrapped.key != key { wrapped = (key, TextLayout.wrap(text, width: screen.columns)) }
        return wrapped.lines
    }

    /// The card for the chosen program, with nothing borrowing the screen.
    func currentCard(now: Date) -> Card {
        let screen = self.screen, glyphs = self.glyphs
        let rich = glyphStyle != .plain
        if now < testCardsUntil {
            let pages = Glyphs.testPages
            let shown = pages.count - 1 - Int(testCardsUntil.timeIntervalSince(now) / 12)
            return Card(pages[max(0, min(pages.count - 1, shown))])
        }
        if practicing { return AppMenu.practiceCard(done: practiced) }
        if dashAsleep { return Card(["\u{3000}"]) }
        if menuOpen {
            let title = menuGroup.flatMap { menuGroups.indices.contains($0) ? menuGroups[$0].title : nil } ?? "Apps"
            return AppMenu.card(title: title, titles: menuTitles, selected: min(menuIndex, menuTitles.count - 1), screen: screen, glyphs: glyphs,
                                hint: menuHintsLeft > 0 ? AppMenu.hint(select: selectControl, columns: screen.columns) : nil)
        }
        if listEnd {
            let what: String
            switch program { case .news: what = "headlines"; case .mail: what = "the inbox"; case .scores: what = "games"; case .agenda: what = "events"; default: what = "the list" }
            return AppMenu.endCard(of: what)
        }
        switch program {
        case .mail:
            guard mailSignedIn else { return Card(["Mail", "Connect Gmail in the app,", "under Apps > Mail."]) }
            guard !mail.isEmpty else { return Card(["Mail", mailNote.isEmpty ? "Checking your inbox…" : mailNote]) }
            let index = min(mailIndex, mail.count - 1)
            if mailOpen {
                let m = mail[index]
                return Card([TextLayout.fit("From " + m.from, width: screen.columns)] + TextLayout.wrap(m.subject, width: screen.columns) + [""]
                            + lines(of: m.body.isEmpty ? m.preview : m.body) + ["- end -"], scrolls: true)
            }
            return Mail.listCard(mail[index], index: index, count: mail.count, screen: screen, now: now, glyphs: glyphs)
        case .dashboard:
            var lines = [String]()
            func add(_ mark: String, _ text: String) { lines.append(rich ? mark + " " + TextLayout.fit(text, width: screen.columns - 3) : text) }
            if dashScores, let game { add(game.state == .live ? glyphs.live : glyphs.bullet, Scoreboard.summary(game, now: now)) }
            if dashWeather, let weather { add(glyphs.weather(weather.code), weather.summary) }
            if dashAgenda, let next = Agenda.summary(agenda, now: now) { add(glyphs.next, next) }
            if timer.isRunning {
                let left = timer.remaining(now: now)
                lines.append(rich ? glyphs.meter(left / max(1, timer.duration), cells: 6) + " " + HubTimer.clock(left) : "Timer \(HubTimer.clock(left))")
            }
            if dashStocks {
                for symbol in stockSymbols.prefix(2) { if let quote = stockQuotes[symbol] { add(glyphs.bullet, Stocks.line(symbol, quote: quote, arrows: rich)) } }
            }
            for feed in feeds where feed.onDashboard {
                if let reading = feedReadings[feed.id] { add(glyphs.bullet, FeedParser.line(feed, reading: reading, now: now, arrows: rich)) }
            }
            if dashNews, let top = news.first { add(glyphs.note, top.title) }
            if !dashNote.isEmpty { add(glyphs.star, dashNote) }
            return Dashboard.card(now: now, summaries: lines, screen: screen, rotate: pageSeconds == 0 ? 10 : max(4, pageSeconds))
        case .scores:
            if scoresView == .league {
                let list = Scoreboard.ordered(games, teams: followed)
                let title = leagues.count == 1 ? (leagues.first?.short ?? "Scores") : "Scores"
                let pages = Scoreboard.tablePages(list, title: title, screen: screen, now: now, glyphs: glyphs)
                return pages[turn(pages.count, now: now)]
            }
            guard let game else {
                return Card(["Scoreboard", scoresNote.isEmpty ? "Looking for games…" : scoresNote])
            }
            let stale = now.timeIntervalSince(scoresAt) > 120 && game.state == .live
            let main = Scoreboard.card(game, screen: screen, now: now, stale: stale, glyphs: glyphs)
            guard scoresView != .game, let box = Scoreboard.boxCard(game, screen: screen, glyphs: glyphs) else { return main }
            return scoresView == .box || turn(2, now: now) == 1 ? box : main
        case .news:
            if let reading {
                if let text = articles[reading.id] {
                    let body = text.isEmpty ? reading.summary : text
                    return Card(TextLayout.wrap(reading.title, width: screen.columns) + [""] + lines(of: body) + ["- end -"], scrolls: true)
                }
                return Card([reading.source, readingNote.isEmpty ? "Getting the story…" : readingNote])
            }
            guard !news.isEmpty else { return Card(["News", newsNote.isEmpty ? "Getting headlines…" : newsNote]) }
            let index = min(newsIndex, news.count - 1)
            return News.headlineCard(news[index], index: index, count: news.count, screen: screen, now: now, glyphs: glyphs)
        case .trivia:
            guard let round else { return Card(["Trivia host", triviaNote.isEmpty ? "Start a round on your phone." : triviaNote]) }
            return round.card(screen: screen, now: now.timeIntervalSinceReferenceDate)
        case .facts:
            guard let fact else { return Card(["Odd fact", "Finding one…"]) }
            return Card([(rich ? glyphs.note + " " : "") + "Odd fact"] + TextLayout.wrap(fact, width: screen.columns))
        case .timer:
            return timer.card(screen: screen, now: now, glyphs: glyphs)
        case .weather:
            guard let weather else { return Card(["Weather", weatherNote.isEmpty ? "Checking \(city)…" : weatherNote]) }
            var views = [Card]()
            if weatherView == .cycle || weatherView == .now { views.append(weather.card(screen: screen)) }
            if weatherView == .cycle || weatherView == .hours, let hours = weather.hoursCard(screen: screen, glyphs: glyphs) { views.append(hours) }
            if weatherView == .cycle || weatherView == .week, let week = weather.weekCard(screen: screen, glyphs: glyphs) { views.append(week) }
            if let step = weatherStep {           // stepping through by hand: every view, in order
                let all = [weather.card(screen: screen), weather.hoursCard(screen: screen, glyphs: glyphs), weather.weekCard(screen: screen, glyphs: glyphs)].compactMap { $0 }
                return all[step % all.count]
            }
            return views.isEmpty ? weather.card(screen: screen) : views[turn(views.count, now: now)]
        case .agenda:
            let busy = Set(agenda.map { Calendar.current.component(.day, from: $0.start) })
            let month = Agenda.monthCard(now: now, screen: screen, glyphs: glyphs, busyDays: busy)
            if agendaStep == 1 { return month }
            if agendaStep >= 2, week.indices.contains(agendaStep - 2) {
                return Agenda.detailCard(week[agendaStep - 2], index: agendaStep - 2, count: week.count, screen: screen, now: now, glyphs: glyphs)
            }
            if agendaView == .month { return month }
            if !calendarAllowed { return agendaView == .cycle ? month : Card(["Calendar", "Allow calendar access in the app."]) }
            let list = Agenda.listCard(agenda, screen: screen, now: now, glyphs: glyphs)
            // a long list pages by itself, so only take turns with the month when it fits one screen
            return agendaView == .cycle && list.lines.count <= screen.rows && turn(2, now: now) == 1 ? month : list
        case .reader:
            let body = lines(of: readerText)
            return body.isEmpty ? Card(["Reader", "Paste some text in the app."]) : Card(body, scrolls: true)
        case .message:
            let card = Reader.note(title: "", body: messageText, screen: screen)
            return card.isEmpty ? Card(["Message", "Type one in the app."]) : card
        case .live:
            return live.card(screen: screen, page: livePage)
        case .translate:
            return translateCard(screen: screen)
        case .stocks:
            return Stocks.card(stockSymbols, quotes: stockQuotes, note: stockNote, page: stockPage, arrows: rich, screen: screen)
        case .movie:
            let note = movieNote.isEmpty && !movieCanListen ? "Select to start at the first line. Turn the crown to move the captions earlier or later." : movieNote
            return movie.card(title: movieTitle, listening: movieOn, note: note, now: now.timeIntervalSinceReferenceDate, screen: screen)
        case .meeting:
            return meeting.card(listening: meetingOn, thinking: meetingBusy && meeting.answer.isEmpty, note: meetingNote, screen: screen)
        case .lyrics:
            return lyrics.card(title: lyricTitle, listening: lyricsOn, note: lyricNote, showNext: lyricNext, now: now.timeIntervalSinceReferenceDate, screen: screen)
        case .chords:
            if !musicNote.isEmpty, !chordOn { return Card(["Guitar chords"] + TextLayout.wrap(musicNote, width: screen.columns)) }
            return follower.card(title: chordTitle, listening: chordOn, style: ChordFollower.Style(rawValue: chordShow) ?? .frets, screen: screen)
        case .drums:
            return trainer.card(listening: drumOn, note: drumCalibration ?? "", arrows: rich, screen: screen)
        case .word:
            return wordGame.card(streak: wordStreak, screen: screen)
        case .blackjack:
            return blackjack.card(screen: screen)
        case .twenty:
            return twenty.card(screen: screen)
        case .planes:
            return Planes.card(planes, index: planeIndex, routes: planeRoutes, note: nearbyProblem ?? planeNote, metric: metricUnits, arrows: rich, screen: screen)
        case .tour:
            if tourOpen, places.indices.contains(placeIndex) {
                let place = places[placeIndex]
                return Card([TextLayout.fit(place.title, width: screen.columns)] + lines(of: place.summary) + ["- Wikipedia -"], scrolls: true)
            }
            return Tour.listCard(places, index: placeIndex, note: nearbyProblem ?? tourNote, metric: metricUnits, screen: screen)
        case .feeds:
            return FeedParser.card(feeds, readings: feedReadings, notes: feedNotes, now: now, screen: screen, arrows: rich,
                                   turn: turn(Int((Double(feeds.count) / Double(max(1, screen.rows - 1))).rounded(.up)), now: now))
        case .speed:
            return SpeedRead.card(words: speedText(), index: speedIndex, size: speedSize, playing: speedPlaying, wpm: speedWPM, screen: screen)
        case .metronome:
            return Metronome.card(bpm: metroBPM, beats: metroBeats, running: metroOn, beat: metroVisual ? metroBeat : nil, screen: screen)
        case .tuner:
            if !tunerNote.isEmpty { return Card(["Tuner"] + TextLayout.wrap(tunerNote, width: screen.columns)) }
            return Tuner.card(tunerReading, listening: tunerOn, screen: screen, glyphs: glyphs)
        case .picker:
            return Picker.card(mode: pickerMode, result: pickerResult, rolling: now.timeIntervalSince(pickerRolledAt) < 0.6, screen: screen)
        }
    }

    // MARK: Data

    func feedToken(_ id: UUID) -> String { Secrets.get("feed." + id.uuidString) }
    func setFeedToken(_ id: UUID, _ token: String) {
        Secrets.set("feed." + id.uuidString, token.trimmingCharacters(in: .whitespacesAndNewlines))
        feedDue[id] = nil
    }
    /// Ask every feed again now (a crown turn on the feeds screen, or "Check now" in the app).
    func refreshFeeds() { feedDue.removeAll(); refreshFeedData(now: Date(), all: true) }

    private func refreshFeedData(now: Date, all: Bool = false) {
        for feed in feeds {
            let wanted = all || program == .feeds || (program == .dashboard && feed.onDashboard)
            guard wanted, now >= (feedDue[feed.id] ?? .distantPast) else { continue }
            guard let request = feed.request(token: feedToken(feed.id)) else {
                if feedReadings[feed.id] == nil { feedNotes[feed.id] = "Not set up yet." }
                continue
            }
            guard fetching.insert("feed." + feed.id.uuidString).inserted else { continue }
            feedDue[feed.id] = now.addingTimeInterval(Double(max(1, feed.minutes)) * 60)
            Task {
                let answer = await FeedFetch.get(request.url, headers: request.headers)
                self.fetching.remove("feed." + feed.id.uuidString)
                guard let current = self.feeds.first(where: { $0.id == feed.id }) else { return }
                if let data = answer.data, let reading = FeedParser.read(current, data: data, now: Date()) {
                    self.feedReadings[feed.id] = reading; self.feedNotes[feed.id] = ""
                } else {
                    self.feedNotes[feed.id] = answer.problem ?? "The answer didn't have that value."
                    self.feedDue[feed.id] = Date().addingTimeInterval(60)          // try again sooner after a miss
                }
            }
        }
    }

    private func refreshStocks(now: Date) {
        let wanted = program == .stocks || (program == .dashboard && dashStocks)
        guard wanted, !stockSymbols.isEmpty, now >= stocksDue, fetching.insert("stocks").inserted else { return }
        stocksDue = now.addingTimeInterval(program == .stocks ? 60 : 300)
        let symbols = program == .stocks ? stockSymbols : Array(stockSymbols.prefix(2))
        Task {
            var problem = ""
            for symbol in symbols {
                guard let url = Stocks.url(symbol: symbol) else { continue }
                // the service only answers requests that look like they come from a browser
                let answer = await FeedFetch.get(url, headers: ["User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"])
                if let data = answer.data, let quote = Stocks.parse(data) { self.stockQuotes[symbol] = quote }
                else if answer.data != nil || answer.problem?.contains("Not found") == true { problem = "No price found for \(symbol)." }
                else { problem = "Couldn't reach the price service." }
            }
            self.stockNote = problem
            self.fetching.remove("stocks")
        }
    }

    private func refreshData(now: Date) {
        refreshFeedData(now: now)
        refreshStocks(now: now)
        refreshNearby(now: now)
        let wantsScores = !leagues.isEmpty && (program == .scores || (program == .dashboard && dashScores) || (scoreAlerts && (link.isRunning || popUps)))
        if wantsScores, now >= scoresDue, fetching.insert("scores").inserted {
            scoresDue = now.addingTimeInterval(15)            // floor; refined when the answer is in
            let wanted = League.allCases.filter { leagues.contains($0) }
            Task {
                let fresh = await Feeds.games(wanted)
                self.fetching.remove("scores")
                self.took(games: fresh, now: Date())
            }
        }
        let wantsWeather = program == .weather || (program == .dashboard && dashWeather)
        if wantsWeather, now >= weatherDue, fetching.insert("weather").inserted {
            weatherDue = now.addingTimeInterval(60)
            let name = city.trimmingCharacters(in: .whitespaces), metric = celsius
            Task {
                if self.place?.name.caseInsensitiveCompare(name) != .orderedSame {
                    if let found = await Feeds.place(name) { self.place = (name, found.latitude, found.longitude) }
                    else { self.weatherNote = name.isEmpty ? "Enter a city in the app." : "Couldn't find \(name)."; self.weather = nil }
                }
                if let place = self.place, place.name.caseInsensitiveCompare(name) == .orderedSame {
                    if let fresh = await Feeds.weather(place: name, latitude: place.latitude, longitude: place.longitude, celsius: metric) {
                        self.weather = fresh; self.weatherNote = ""
                        self.weatherDue = Date().addingTimeInterval(20 * 60)
                    } else if self.weather == nil { self.weatherNote = "Couldn't reach the weather service." }
                }
                self.fetching.remove("weather")
            }
        }
        let wantsAgenda = program == .agenda || (program == .dashboard && dashAgenda)
        if wantsAgenda, now >= agendaDue {
            agendaDue = now.addingTimeInterval(120)
            calendarAllowed = calendar.allowed
            let fresh = calendar.today(now: now)
            if fresh != agenda { agenda = fresh }
            let ahead = calendar.upcoming(days: 7, now: now)
            if ahead != week { week = ahead }
        }
        let wantsNews = program == .news || (program == .dashboard && dashNews)
        if wantsNews, now >= newsDue, fetching.insert("news").inserted {
            newsDue = now.addingTimeInterval(10 * 60)
            var sources = NewsSource.builtIn.filter { newsSources.contains($0.url) }
            let custom = customFeed.trimmingCharacters(in: .whitespacesAndNewlines)
            if custom.lowercased().hasPrefix("http") { sources.append(NewsSource(name: URL(string: custom)?.host?.replacingOccurrences(of: "www.", with: "") ?? "My feed", url: custom)) }
            Task {
                var lists = [[NewsItem]]()
                for source in sources { lists.append(await Feeds.news(source)) }
                let fresh = News.merged(lists)
                self.fetching.remove("news")
                if fresh.isEmpty {
                    if self.news.isEmpty { self.newsNote = sources.isEmpty ? "Pick a news source in the app." : "Couldn't reach the news feeds."; self.newsDue = Date().addingTimeInterval(60) }
                } else {
                    let current = self.news.indices.contains(self.newsIndex) ? self.news[self.newsIndex].id : nil
                    self.news = fresh; self.newsNote = ""
                    self.newsIndex = current.flatMap { id in fresh.firstIndex { $0.id == id } } ?? 0
                }
            }
        }
        if program == .mail, mailSignedIn, now >= mailDue, fetching.insert("mail").inserted {
            mailDue = now.addingTimeInterval(5 * 60)
            let query = mailQuery
            let known = Dictionary(mail.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            Task {
                defer { self.fetching.remove("mail") }
                guard let token = await self.google.accessToken() else {
                    self.mailSignedIn = self.google.signedIn
                    self.mailNote = self.mailSignedIn ? "Couldn't reach Google." : "Gmail needs you to sign in again."
                    self.mailDue = Date().addingTimeInterval(60)
                    return
                }
                guard let fresh = await Feeds.mail(token: token, query: query, known: known) else {
                    if self.mail.isEmpty { self.mailNote = "Couldn't get your mail from Google." }
                    self.mailDue = Date().addingTimeInterval(60)
                    return
                }
                let current = self.mail.indices.contains(self.mailIndex) ? self.mail[self.mailIndex].id : nil
                self.mail = fresh
                self.mailNote = fresh.isEmpty ? "No messages match." : ""
                self.mailIndex = current.flatMap { id in fresh.firstIndex { $0.id == id } } ?? 0
            }
        }
        if program == .news, reading == nil, !menuOpen, !listEnd, headlineSeconds > 0, news.count > 1, now.timeIntervalSince(headlineTurnedAt) >= headlineSeconds {
            newsIndex = (newsIndex + 1) % news.count; headlineTurnedAt = now
        }
        if popUps, popFactMinutes > 0, now >= popFactDue, !(link.isRunning && !popupOpen), fetching.insert("popfact").inserted {
            popFactDue = now.addingTimeInterval(popFactMinutes * 60)
            let day = factsOnThisDay
            Task {
                if let fresh = await Feeds.fact(onThisDay: day) {
                    let head = (self.glyphStyle != .plain ? self.glyphs.note + " " : "") + "Odd fact"
                    self.overlays.push(Card([head] + TextLayout.wrap(fresh, width: self.screen.columns, maxLines: self.screen.rows - 1)), seconds: max(self.alertSeconds, 15))
                    self.unshown.append(("Odd fact", fresh))
                }
                self.fetching.remove("popfact")
            }
        }
        if program == .facts, now >= factDue, fetching.insert("fact").inserted {
            factDue = now.addingTimeInterval(max(1, factMinutes) * 60)
            let day = factsOnThisDay
            Task {
                if let fresh = await Feeds.fact(onThisDay: day) { self.fact = fresh }
                else if self.fact == nil { self.fact = "Couldn't reach the fact service. Will try again." ; self.factDue = Date().addingTimeInterval(30) }
                self.fetching.remove("fact")
            }
        }
    }

    private func took(games fresh: [Game]?, now: Date) {
        guard let fresh else {
            if game == nil { scoresNote = "Couldn't reach the scores feed." }
            scoresDue = now.addingTimeInterval(30)
            return
        }
        scoresAt = now
        var all = fresh
        // A followed team with no game on today's boards: ask its own page for its next one.
        for team in followed where !fresh.contains(where: { $0.has(team) }) {
            for league in League.allCases where leagues.contains(league) {
                let key = "\(league.rawValue)/\(team)"
                if let cached = nextGames[key], now.timeIntervalSince(cached.at) < 30 * 60 {
                    if let next = cached.game, !all.contains(where: { $0.id == next.id }) { all.append(next) }
                } else if fetching.insert(key).inserted {
                    Task {
                        let next = await Feeds.nextGame(team: team, league: league)
                        self.fetching.remove(key)
                        self.nextGames[key] = (next, Date())
                        if next != nil { self.scoresDue = .distantPast }
                    }
                }
            }
        }
        if all != games { games = all }
        repick(now: now)
        scoresDue = now.addingTimeInterval(Scoreboard.pollInterval(game, now: now))
    }

    /// Choose the game to show (the pinned one if it's still listed) and raise alerts for what changed in it.
    private func repick(now: Date = Date()) {
        let picked = games.first { $0.id == pinnedGame } ?? Scoreboard.pick(games, teams: followed, now: now)
        scoresNote = picked == nil ? "No games on the schedule." : ""
        if let picked, scoreAlerts, let before = lastGame, before.id == picked.id {
            for lines in Scoreboard.alerts(old: before, new: picked) { alert(lines, source: .scores) }
        }
        // other followed teams' games still get their alerts while a different game is on screen
        if scoreAlerts {
            for other in games where other.id != picked?.id && followed.contains(where: { other.has($0) }) {
                if let before = watched[other.id] { for lines in Scoreboard.alerts(old: before, new: other) { alert(lines, source: .scores) } }
            }
        }
        watched = Dictionary(games.filter { g in followed.contains { g.has($0) } }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        lastGame = picked
        if picked != game { game = picked }
    }

    func nextFact() { factDue = .distantPast }

    // MARK: Alerts

    /// Something worth interrupting for. Goes to the display, a notification, or both, per the setting.
    /// An alert from the program already on screen isn't shown over itself.
    /// True when an alert can go to the display: it's on, or pop-up mode will open it.
    private var reachable: Bool { link.isShowing || link.isStandingBy || popUps }

    private func alert(_ lines: [String], source: Program?) {
        let onDisplay = reachable && alertStyle != .notification
        let asNotification = alertStyle == .notification || alertStyle == .both || (alertStyle == .auto && !reachable)
        let body = lines.dropFirst().joined(separator: ". ")
        if onDisplay, !link.isShowing || popupOpen || source == nil || source != program || source == .scores {
            var fitted = [String]()
            if let first = lines.first { fitted.append(TextLayout.headline(first, screen: screen)) }
            for line in lines.dropFirst() { fitted += TextLayout.wrap(line, width: screen.columns) }
            overlays.push(Card(Array(fitted.prefix(screen.rows))), seconds: alertSeconds)
            if !link.isShowing { unshown.append((lines.first ?? "", body)) }
        }
        if asNotification, notificationsAllowed { Notifier.shared.post(title: lines.first ?? "", body: body) }
    }

    private func received(_ note: PCNote) {
        guard showPCNotes else { return }
        if reachable, alertStyle != .notification {
            overlays.push(Reader.note(title: note.title, body: note.body, screen: screen), seconds: max(alertSeconds, 12))
            if !link.isShowing { unshown.append((note.title, note.body)) }
        }
        if notificationsAllowed, alertStyle == .notification || alertStyle == .both || !reachable {
            Notifier.shared.post(title: note.title, body: note.body)
        }
    }

    /// Put a one-off card on the glasses for a few seconds (the "Send" box).
    func flash(_ text: String) {
        let card = Reader.note(title: "", body: text, screen: screen)
        if reachable { overlays.push(card, seconds: max(alertSeconds, 12)); if !link.isShowing { unshown.append(("Glasses Hub", text)) } }
        else if notificationsAllowed { Notifier.shared.post(title: "Glasses Hub", body: text) }
    }

    func showTestCard() {
        let wide = screen.wideColumns
        overlays.push(Card(["Display test, \(screen.rows) lines",
                            TextLayout.wide(String("ABCDEFGHIJKLMNOPQRSTUVWXYZ".prefix(wide))),
                            String("1234567890123456789012345678901234567890123456789012345678901234567890".prefix(screen.columns)),
                            "The line above should end at \(screen.columns).",
                            Grid.row([("KC", 4, false), ("7", 2, true)]) + " < columns", Grid.row([("BUF", 4, false), ("24", 2, true)]) + " < line up?",
                            "Line 7 (small text only)"].prefix(screen.rows).map { $0 }), seconds: 30)
    }

    /// Put every symbol the app can use on the glasses, three pages for 12 seconds each.
    func showSymbolTest() {
        overlays.clear()
        testCardsUntil = Date().addingTimeInterval(36)
    }

    // MARK: News

    func newsStep(_ by: Int) {
        guard !news.isEmpty else { return }
        reading = nil
        newsIndex = (newsIndex + by + news.count) % news.count
        headlineTurnedAt = Date()
    }

    /// Open a story in full. The feed's own text shows at once; the article page replaces it if it loads.
    func read(_ item: NewsItem) {
        if let index = news.firstIndex(where: { $0.id == item.id }) { newsIndex = index }
        reading = item; readingNote = ""
        if program != .news { program = .news }
        pageRestart()
        guard articles[item.id] == nil, let link = item.link else {
            if articles[item.id] == nil { articles[item.id] = "" }
            return
        }
        Task {
            let text = await Feeds.article(link)
            // keep whichever is longer: some sites put the whole story in the feed and little on the page
            self.articles[item.id] = text.count > item.summary.count ? text : ""
            if text.isEmpty, item.summary.isEmpty { self.readingNote = "Couldn't get this story's text." }
        }
    }
    /// Save text as a .txt file in this app's folder (visible in the Files app under "Glasses Hub"), ready
    /// to import into the RayNeo app's teleprompter. Returns the file, or nil if it couldn't be written.
    func saveForTeleprompter(title: String, text: String) -> URL? {
        guard let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " -"))
        var name = String(String.UnicodeScalarView(TextLayout.clean(title).unicodeScalars.filter { allowed.contains($0) })).trimmingCharacters(in: .whitespaces)
        if name.isEmpty { name = "Reading" }
        let url = folder.appendingPathComponent(String(name.prefix(50)) + ".txt")
        do { try Data(text.utf8).write(to: url, options: .atomic) } catch { return nil }
        // keep the folder from filling up: only the 15 newest files stay
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let dated = files.filter { $0.pathExtension == "txt" }.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
        for (old, _) in dated.sorted(by: { $0.1 > $1.1 }).dropFirst(15) { try? FileManager.default.removeItem(at: old) }
        return url
    }

    /// The full text of the story being read, for the teleprompter button.
    var readingText: String {
        guard let reading else { return "" }
        let body = articles[reading.id] ?? ""
        return reading.title + "\n\n" + (body.isEmpty ? reading.summary : body)
    }

    // MARK: Mail

    func mailSignIn() async {
        mailNote = "Opening Google's sign-in…"
        if let problem = await google.signIn(clientID: gmailClientID) { mailNote = problem }
        else { mailNote = ""; mailDue = .distantPast }
        mailSignedIn = google.signedIn
    }
    func mailSignOut() { google.signOut(); mailSignedIn = false; mail = []; mailNote = "" }
    func refreshMail() { mailDue = .distantPast }
    func openMail(_ message: MailMessage) {
        if let index = mail.firstIndex(where: { $0.id == message.id }) { mailIndex = index }
        if program != .mail { program = .mail }
        menuOpen = false; listEnd = false; mailOpen = true
        pageRestart()
    }

    func readCurrent() { if news.indices.contains(newsIndex) { read(news[newsIndex]) } }
    func stopReading() { reading = nil; headlineTurnedAt = Date() }
    func refreshNews() { newsDue = .distantPast }

    // MARK: Trivia

    func startTrivia() {
        guard fetching.insert("trivia").inserted else { return }
        triviaNote = "Getting questions…"; round = nil
        let count = triviaCount
        Task {
            let questions = await Feeds.trivia(count: count)
            self.fetching.remove("trivia")
            guard !questions.isEmpty else { self.triviaNote = "Couldn't get questions. Try again in a moment."; return }
            self.triviaNote = ""
            self.round = TriviaRound(questions: questions, now: Date().timeIntervalSinceReferenceDate,
                                     questionSeconds: self.triviaQuestionSeconds, answerSeconds: self.triviaAnswerSeconds,
                                     autoAdvance: self.triviaAuto)
            if self.program != .trivia { self.program = .trivia }
        }
    }
    func triviaReveal() { round?.reveal(now: Date().timeIntervalSinceReferenceDate) }
    func triviaNext() { round?.next(now: Date().timeIntervalSinceReferenceDate) }
    func triviaStop() { round = nil; triviaNote = "" }

    // MARK: Timer and reader

    func timerStart() {
        let untouched = !timer.isRunning && timer.pausedRemaining == timer.duration
        if timer.isDone(now: Date()) || (untouched && timer.duration != timerMinutes * 60) {
            timer = HubTimer(minutes: timerMinutes)
        }
        timer.start(now: Date())
    }
    func timerPause() { timer.pause(now: Date()) }
    func timerReset() { timer = HubTimer(minutes: timerMinutes) }

    // MARK: Permissions

    func refreshPermissions() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsAllowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        calendarAllowed = calendar.allowed
    }
    func askNotifications() async {
        _ = await Notifier.shared.askPermission()
        await refreshPermissions()
    }
    func askCalendar() async {
        _ = await calendar.askPermission()
        calendarAllowed = calendar.allowed
        agendaDue = .distantPast
    }
}
