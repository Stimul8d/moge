/// Follows the keys a person types and spots a shortcode such as `:tada`, or `/gif` and some words.
public struct Shortcode {
    public enum Key {
        case text(String)
        case backspace
        /// Anything that moves the caret or changes the focus.
        case reset
    }

    public enum Change: Equatable {
        case none
        case query(String)
        /// The words after `/gif `.
        case gif(String)
        case ended
        /// The closing colon. The caller checks that the name exists.
        case closed(String)
    }

    /// One character is too eager: `:p` and `:D` are faces people type on purpose.
    public static let minimumLength = 2

    public static let gifCommand = "/gif"

    public private(set) var query: String?
    public private(set) var gifWords: String?
    /// The part of `/gif` typed so far.
    private var command: String?
    private var previous: Character?

    public init() {}

    public mutating func handle(_ key: Key) -> Change {
        switch key {
        case .reset:
            previous = nil
            return end()
        case .backspace:
            previous = nil
            if var words = gifWords {
                if words.isEmpty {
                    gifWords = nil
                    command = Self.gifCommand
                    return .ended
                }
                words.removeLast()
                gifWords = words
                return .gif(words)
            }
            if let typed = command { command = typed.count > 1 ? String(typed.dropLast()) : nil }
            guard var q = query else { return .none }
            guard !q.isEmpty else { return end() }
            q.removeLast()
            query = q
            return .query(q)
        case .text(let text):
            guard text.count == 1, let c = text.first else {
                previous = text.last
                return end()
            }
            defer { previous = c }
            if let words = gifWords {
                guard c != ":", !c.isNewline else { return end() }
                gifWords = words + String(c)
                return .gif(words + String(c))
            }
            if let q = query {
                if c == ":" {
                    query = nil
                    if q.isEmpty { return .ended }
                    return .closed(q)
                }
                if Self.isNameCharacter(c) {
                    query = q + String(c)
                    return .query(q + String(c))
                }
                return end()
            }
            if let typed = command {
                command = nil
                if c == " ", typed == Self.gifCommand {
                    gifWords = ""
                    return .gif("")
                }
                let longer = typed + c.lowercased()
                if Self.gifCommand.hasPrefix(longer) {
                    command = longer
                    return .none
                }
            }
            // A slash inside a word is a path, a date or a link.
            if c == "/", previous.map({ $0.isWhitespace }) ?? true {
                command = "/"
                return .none
            }
            // A colon straight after a letter or digit is a time, a URL or a label.
            if c == ":", !(previous.map { $0.isLetter || $0.isNumber || $0 == ":" } ?? false) {
                query = ""
                return .query("")
            }
            return .none
        }
    }

    private mutating func end() -> Change {
        command = nil
        guard query != nil || gifWords != nil else { return .none }
        query = nil
        gifWords = nil
        return .ended
    }

    private static func isNameCharacter(_ c: Character) -> Bool {
        c.isASCII && (c.isLetter || c.isNumber || c == "_" || c == "-" || c == "+")
    }
}
