import XCTest
@testable import SwitcherCore

final class DetectorTests: XCTestCase {
    static let detector: Detector = {
        let dir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/SwitcherCore/Resources")
        return try! Detector(resourceDirectory: dir)
    }()

    // Клавиши ЙЦУКЕН ↔ QWERTY (только буквенные позиции, для тестов).
    static let en = Array("qwertyuiop[]asdfghjkl;'zxcvbnm,.`")
    static let ru = Array("йцукенгшщзхъфывапролджэячсмитьбюё")
    static func convert(_ s: String, from lang: Lang) -> String {
        let (a, b) = lang == .en ? (en, ru) : (ru, en)
        return String(s.map { ch -> Character in
            let lower = Character(ch.lowercased())
            guard let i = a.firstIndex(of: lower) else { return ch }
            return ch.isUppercase ? Character(b[i].uppercased()) : b[i]
        })
    }
    func fix(_ s: String, _ lang: Lang) -> String? {
        let c = Self.convert(s, from: lang)
        return Self.detector.analyze(typed: Array(s), converted: Array(c), from: lang)?.output
    }

    func testModelsLoaded() {
        XCTAssertGreaterThan(Self.detector.models[.ru]!.wordCount, 40_000)
        XCTAssertGreaterThan(Self.detector.models[.en]!.wordCount, 40_000)
    }

    func testWrongLayoutIsFixed() {
        XCTAssertEqual(fix("ghbdtn", .en), "привет")
        XCTAssertEqual(fix("Ghbdtn", .en), "Привет")
        XCTAssertEqual(fix("rfr", .en), "как")
        XCTAssertEqual(fix("ltkf", .en), "дела")
        XCTAssertEqual(fix("ntcn", .en), "тест")
        XCTAssertEqual(fix("ns", .en), "ты")
        XCTAssertEqual(fix("руддщ", .ru), "hello")
        XCTAssertEqual(fix("цщкдв", .ru), "world")
        XCTAssertEqual(fix("ьфс", .ru), "mac")
    }

    func testCorrectWordsAreKept() {
        for w in ["привет", "руку", "клуб", "шея", "вуз", "дела", "ок"] { XCTAssertNil(fix(w, .ru), w) }
        for w in ["hello", "here", "her", "the", "ok", "github", "code"] { XCTAssertNil(fix(w, .en), w) }
    }

    func testTrailingPunctuation() {
        XCTAssertEqual(fix("ghbdtn,", .en), "привет,")   // запятая — пунктуация в EN
        XCTAssertEqual(fix("руддщб", .ru), "hello,")     // «б» — это запятая в EN
    }

    func testSingleLettersAreNeverAuto() {
        XCTAssertNil(fix("b", .en))
        XCTAssertNil(fix("z", .en))
    }

    func testExceptions() {
        let d = Self.detector
        d.exceptions.insert("ntcn")
        defer { d.exceptions.remove("ntcn") }
        XCTAssertNil(fix("ntcn", .en))
    }
}
