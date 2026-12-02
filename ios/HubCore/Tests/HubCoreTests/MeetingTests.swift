import XCTest
@testable import HubCore

final class MeetingTests: XCTestCase {
    func testSpotsQuestions() {
        XCTAssertTrue(MeetingAssist.isQuestion("What was the churn rate last quarter?"))
        XCTAssertTrue(MeetingAssist.isQuestion("how many seats does the pilot cover"))
        XCTAssertTrue(MeetingAssist.isQuestion("Колко струва това?"))
        XCTAssertFalse(MeetingAssist.isQuestion("We shipped the update on Tuesday."))
        XCTAssertFalse(MeetingAssist.isQuestion("what a day"))                       // too short to be sure
        XCTAssertFalse(MeetingAssist.isQuestion("Is that so."))
        XCTAssertFalse(MeetingAssist.isQuestion("the plan is to launch in spring"))
        XCTAssertFalse(MeetingAssist.isQuestion(""))
    }

    func testHearsPhrasesAndForgetsOldOnes() {
        var meeting = MeetingAssist()
        XCTAssertNil(meeting.hear("We closed the quarter ahead of plan", at: 0))
        XCTAssertEqual(meeting.hear("what is the  renewal rate this year", at: 10), "what is the renewal rate this year")
        XCTAssertEqual(meeting.lines.count, 2)
        _ = meeting.hear("Later remark", at: MeetingAssist.memory + 5)
        XCTAssertEqual(meeting.lines.map(\.text), ["what is the renewal rate this year", "Later remark"])
        XCTAssertNil(meeting.hear("   ", at: 20))
    }

    func testRunningTranscript() {
        var meeting = MeetingAssist()
        XCTAssertEqual(meeting.stream("Revenue grew nine percent. How does that ", at: 1), [])
        XCTAssertEqual(meeting.lines.map(\.text), ["Revenue grew nine percent."])
        XCTAssertEqual(meeting.stream("compare with last year? It was", at: 2), ["How does that compare with last year?"])
        XCTAssertTrue(meeting.transcript().hasSuffix("It was"))
        XCTAssertEqual(MeetingAssist.added(old: "", new: "abc"), "abc")
        XCTAssertEqual(MeetingAssist.added(old: "Hello there.", new: "Hello there. More"), " More")
        // the front of the transcript has dropped off since last time
        let old = String(repeating: "x", count: 50) + " and then the middle part of what was said before the cut happened in the buffer somewhere along the way here."
        let new = String(old.dropFirst(60)) + " New words."
        XCTAssertEqual(MeetingAssist.added(old: old, new: new), " New words.")
        XCTAssertEqual(MeetingAssist.added(old: "completely different", new: "nothing shared"), "")
    }

    func testTranscriptKeepsTheNewestWords() {
        var meeting = MeetingAssist()
        for i in 0..<100 { _ = meeting.hear("line number \(i) of the talk", at: Double(i)) }
        let said = meeting.transcript(maxWords: 30)
        XCTAssertTrue(said.hasSuffix("line number 99 of the talk"))
        XCTAssertFalse(said.contains("number 10 "))
        XCTAssertLessThanOrEqual(said.split(whereSeparator: { $0 == " " || $0 == "\n" }).count, 30)
    }

    func testRequestAndInstructions() {
        var meeting = MeetingAssist()
        _ = meeting.hear("our budget is fixed", at: 0)
        XCTAssertTrue(meeting.request(question: "can you do it for less").contains("Answer this question that was just asked: can you do it for less"))
        XCTAssertTrue(meeting.request(question: nil).contains("our budget is fixed"))
        XCTAssertTrue(MeetingAssist().request(question: nil).contains("(nothing heard yet)"))
        let system = MeetingAssist.system(prompt: "  ", notes: "I sell lab testing.", words: 25)
        XCTAssertTrue(system.hasPrefix(MeetingAssist.defaultPrompt))
        XCTAssertTrue(system.contains("I sell lab testing."))
        XCTAssertTrue(system.contains("at most 25 words"))
        XCTAssertTrue(MeetingAssist.system(prompt: "Be a sales coach.", notes: "", words: 40).hasPrefix("Be a sales coach."))
    }

    func testTidiesRepliesAndPages() {
        XCTAssertEqual(MeetingAssist.tidy("**Renewals:** about `92%`\n\n- up from 88%\n# Note"), "Renewals: about 92% up from 88% Note")
        let screen = Screen(size: .large)
        var meeting = MeetingAssist()
        XCTAssertEqual(meeting.card(listening: false, thinking: false, note: "", screen: screen).lines.first, "Meeting assist")
        meeting.show(Array(repeating: "A fairly long answer that needs several screens.", count: 12).joined(separator: " "), for: "why")
        let pages = meeting.pages(screen: screen)
        XCTAssertGreaterThan(pages.count, 1)
        for page in pages {
            XCTAssertLessThanOrEqual(page.count, screen.rows)
            for line in page { XCTAssertLessThanOrEqual(line.count, screen.columns) }
        }
        XCTAssertEqual(pages[0].last, "1/\(pages.count)")
        meeting.turn(1, screen: screen)
        XCTAssertEqual(meeting.card(listening: true, thinking: false, note: "", screen: screen).lines.last, "2/\(pages.count)")
        meeting.turn(99, screen: screen)
        XCTAssertEqual(meeting.page, pages.count - 1)
        meeting.turn(-99, screen: screen)
        XCTAssertEqual(meeting.page, 0)
        meeting.show("Short one.", for: "q")
        XCTAssertEqual(meeting.card(listening: true, thinking: false, note: "", screen: screen).lines, ["Short one."])
        XCTAssertEqual(meeting.card(listening: true, thinking: true, note: "", screen: screen).lines.first, "Thinking...")
        meeting.clearAnswer()
        XCTAssertEqual(meeting.card(listening: true, thinking: false, note: "", screen: screen).lines.first, "Meeting assist")
        _ = meeting.hear("we were talking about the renewal terms", at: 1)
        XCTAssertEqual(meeting.card(listening: true, thinking: false, note: "", screen: screen).lines.first, "Listening")
    }
}
