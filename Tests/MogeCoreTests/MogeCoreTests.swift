import XCTest
@testable import MogeCore

final class MogeCoreTests: XCTestCase {
    static let index: EmojiIndex = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try! EmojiIndex(data: Data(contentsOf: root.appendingPathComponent("Resources/emoji.json")))
    }()
    var index: EmojiIndex { Self.index }

    func type(_ s: String, into code: inout Shortcode) -> Shortcode.Change {
        var last = Shortcode.Change.none
        for c in s { last = code.handle(.text(String(c))) }
        return last
    }

    func testSlackNames() {
        XCTAssertEqual(index.exact("tada")?.emoji.emoji, "🎉")
        XCTAssertEqual(index.exact("+1")?.emoji.emoji, "👍")
        XCTAssertEqual(index.exact("thumbsup")?.emoji.emoji, "👍")
        XCTAssertEqual(index.exact("TADA")?.emoji.emoji, "🎉")
        XCTAssertNil(index.exact("nope_not_one"))
    }

    func testSearchOrder() {
        XCTAssertEqual(index.search("tad").first?.emoji.emoji, "🎉")
        XCTAssertEqual(index.search("fire").first?.emoji.emoji, "🔥")
        XCTAssertEqual(index.search("heart").first?.emoji.emoji, "❤️")
        XCTAssertLessThanOrEqual(index.search("sm").count, 6)
    }

    func testUseMovesAnEmojiUp() {
        let plain = index.search("smi")
        let last = plain.last!
        XCTAssertEqual(index.search("smi", uses: [last.emoji.names[0]: 5]).first, last)
    }

    func testSkinTone() {
        let thumb = index.exact("+1")!.emoji
        XCTAssertEqual(thumb.character(tone: 0), "👍")
        XCTAssertEqual(thumb.character(tone: 3), "👍🏽")
        XCTAssertEqual(index.exact("tada")!.emoji.character(tone: 3), "🎉")
    }

    func testEveryEmojiFitsInOneKeyEvent() {
        for e in index.all { for t in 0...5 { XCTAssertLessThanOrEqual(e.character(tone: t).utf16.count, 20, e.names[0]) } }
    }

    func testTyping() {
        var code = Shortcode()
        XCTAssertEqual(type("well done :tad", into: &code), .query("tad"))
        XCTAssertEqual(type("a:", into: &code), .closed("tada"))
        XCTAssertNil(code.query)
    }

    func testTimesAndLinksDoNotStart() {
        for s in ["10:30", "https://a", "note:this", "a::b"] {
            var code = Shortcode()
            _ = type(s, into: &code)
            XCTAssertNil(code.query, s)
        }
    }

    func testBackspaceAndCancel() {
        var code = Shortcode()
        _ = type(":ta", into: &code)
        XCTAssertEqual(code.handle(.backspace), .query("t"))
        XCTAssertEqual(code.handle(.backspace), .query(""))
        XCTAssertEqual(code.handle(.backspace), .ended)
        _ = type(":ta", into: &code)
        XCTAssertEqual(code.handle(.text(" ")), .ended)
        _ = type(":ta", into: &code)
        XCTAssertEqual(code.handle(.reset), .ended)
    }

    func testGifWords() {
        var code = Shortcode()
        XCTAssertEqual(type("lol /gif", into: &code), .none)
        XCTAssertEqual(type(" face palm", into: &code), .gif("face palm"))
        XCTAssertNil(code.query)
        for _ in 0..<9 { _ = code.handle(.backspace) }
        XCTAssertEqual(code.gifWords, "")
        XCTAssertEqual(code.handle(.backspace), .ended)
        XCTAssertEqual(code.handle(.backspace), .none)
        XCTAssertEqual(type("f cat", into: &code), .gif("cat"))
        XCTAssertEqual(code.handle(.reset), .ended)
        XCTAssertNil(code.gifWords)
        XCTAssertEqual(type("/Gif cat", into: &code), .gif("cat"))
        for s in ["/gift cat", "and/gif cat", "https://gif cat", ":gif cat", "/ gif cat"] {
            var code = Shortcode()
            _ = type(s, into: &code)
            XCTAssertNil(code.gifWords, s)
        }
    }

    func testKlipyAnswer() throws {
        let json = #"{"result":true,"data":{"data":[{"id":1,"slug":"a-1","title":"Cat","file":{"md":{"gif":{"url":"https://x.test/md.gif","width":498,"height":249}},"sm":{"gif":{"url":"https://x.test/sm.gif","width":220,"height":110},"mp4":{"url":"https://x.test/sm.mp4"}}},"type":"gif"},{"id":2,"slug":"b-2","file":{"hd":{"gif":{"url":"https://x.test/hd.gif","width":10,"height":10}}}},{"id":3,"slug":"c-3","file":{"md":{"mp4":{"url":"https://x.test/c.mp4"}}}}],"current_page":1,"per_page":9,"has_next":false}}"#
        let gifs = try Gif.parse(Data(json.utf8))
        XCTAssertEqual(gifs.map(\.id), ["a-1", "b-2"])
        XCTAssertEqual(gifs[0].ratio, 2)
        XCTAssertEqual(gifs[0].thumb.lastPathComponent, "sm.gif")
        XCTAssertEqual(gifs[0].full.lastPathComponent, "md.gif")
        XCTAssertEqual(gifs[1].full.lastPathComponent, "hd.gif")
    }
}
