import XCTest
@testable import HubCore

final class LyricsTests: XCTestCase {
    // made-up words, in the shape of a real file
    private let sample = """
    [ti:Paper Boats]
    [ar:The Test Band]
    [length:03:10]
    [00:12.50]First line of the test song
    [00:17.00] Second line, a little longer than the first one
    [00:21.25]
    [00:30.00][01:30.00]A chorus line that comes round twice
    [00:35.10]<00:35.10>Word <00:35.60>by <00:36.00>word
    not a timed line
    """

    func testReadsTimesTagsAndRepeats() {
        let file = LyricsFile.parse(sample)
        XCTAssertEqual(file.title, "Paper Boats")
        XCTAssertEqual(file.artist, "The Test Band")
        XCTAssertEqual(file.lines.count, 6)
        XCTAssertEqual(file.lines[0], LyricLine(time: 12.5, text: "First line of the test song"))
        XCTAssertEqual(file.lines[1].text, "Second line, a little longer than the first one")
        XCTAssertEqual(file.lines[2].text, "")
        XCTAssertEqual(file.lines[3].time, 30)
        XCTAssertEqual(file.lines[4].text, "Word by word")
        XCTAssertEqual(file.lines[5], LyricLine(time: 90, text: "A chorus line that comes round twice"))
    }

    func testOffsetAndOddInput() {
        let file = LyricsFile.parse("[offset:+500]\r\n[00:10.00]Early\r\n[00:00.20]Start")
        XCTAssertEqual(file.lines.map(\.time), [0, 9.5])
        XCTAssertTrue(LyricsFile.parse("just some words\nwith no times").lines.isEmpty)
        XCTAssertTrue(LyricsFile.parse("").lines.isEmpty)
        XCTAssertEqual(LyricsFile.parse("[1:02:03.5]Long").lines.first?.time, 3723.5)
        XCTAssertEqual(LyricsFile.parse("[00:05]a < b and c > d").lines.first?.text, "a < b and c > d")
        XCTAssertEqual(LyricsFile.parse("[00:05,50]Comma").lines.first?.time, 5.5)
    }

    func testFollowsTheClock() {
        var song = LyricsTracker(lines: LyricsFile.parse(sample).lines)
        song.lead = 0.5
        XCTAssertNil(song.index(at: 0))
        song.sync(to: 16, now: 100)                      // heard 16 s into the song
        XCTAssertEqual(song.index(at: 100), 0)
        XCTAssertEqual(song.index(at: 100.6), 1)         // 16.6 + 0.5 lead reaches the 17 s line
        XCTAssertEqual(song.index(at: 114), 3)
        song.shift(-20, now: 114)
        XCTAssertEqual(song.position(at: 114) ?? 0, 10, accuracy: 0.001)
        XCTAssertNil(song.index(at: 114))                // before the first line
        song.toggleHold(now: 120)
        XCTAssertEqual(song.state, .held)
        XCTAssertEqual(song.position(at: 500) ?? 0, 16, accuracy: 0.001)
        song.toggleHold(now: 500)
        XCTAssertEqual(song.position(at: 501) ?? 0, 17, accuracy: 0.001)
        XCTAssertFalse(song.finished(at: 501))
        XCTAssertTrue(song.finished(at: 600))
        song.reset()
        XCTAssertEqual(song.state, .waiting)
    }

    func testStartByHandBeginsJustBeforeTheFirstLine() {
        var song = LyricsTracker(lines: LyricsFile.parse(sample).lines)
        song.toggleHold(now: 50)
        XCTAssertEqual(song.state, .running)
        XCTAssertEqual(song.index(at: 50.01), 0)
    }

    func testCards() {
        let screen = Screen(size: .large)
        var song = LyricsTracker(lines: LyricsFile.parse(sample).lines)
        XCTAssertEqual(LyricsTracker(lines: []).card(title: "", listening: false, note: "", showNext: true, now: 0, screen: screen).lines.first, "Lyrics")
        XCTAssertEqual(song.card(title: "Paper Boats", listening: false, note: "", showNext: true, now: 0, screen: screen).lines.first, "Paper Boats")
        song.sync(to: 12.5, now: 0)
        let first = song.card(title: "Paper Boats", listening: true, note: "", showNext: false, now: 0, screen: screen)
        XCTAssertEqual(first.lines.joined(separator: " "), "First line of the test song")
        XCTAssertLessThanOrEqual(song.card(title: "", listening: true, note: "", showNext: true, now: 0, screen: screen).lines.count, screen.rows)
        // an empty line in the file is a gap in the singing
        XCTAssertEqual(song.card(title: "", listening: true, note: "", showNext: true, now: 9, screen: screen).lines.first, "...")
        for line in song.card(title: "", listening: true, note: "", showNext: true, now: 5, screen: screen).lines {
            XCTAssertLessThanOrEqual(line.count, screen.columns)
        }
    }

    func testSongNames() {
        XCTAssertTrue(SongName.same("Paper Boats (Remastered 2011)", "paper boats"))
        XCTAssertTrue(SongName.same("Paper Boats - Live", "Paper Boats"))
        XCTAssertTrue(SongName.same("Café Déjà", "Cafe Deja"))
        XCTAssertFalse(SongName.same("Paper Boats", "Paper Planes"))
        XCTAssertFalse(SongName.same("", ""))
    }
}
