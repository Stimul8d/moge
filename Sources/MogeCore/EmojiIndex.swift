import Foundation

public struct Emoji: Decodable, Equatable {
    public let emoji: String
    public let names: [String]
    public let title: String
    public let tones: [String]?

    public func character(tone: Int) -> String {
        guard let tones, (1...tones.count).contains(tone) else { return emoji }
        return tones[tone - 1]
    }
}

public struct Match: Equatable {
    public let emoji: Emoji
    public let name: String
}

public final class EmojiIndex {
    public let all: [Emoji]
    private let byName: [String: Emoji]

    public init(data: Data) throws {
        all = try JSONDecoder().decode([Emoji].self, from: data)
        var map: [String: Emoji] = [:]
        for e in all { for n in e.names where map[n] == nil { map[n] = e } }
        byName = map
    }

    public func exact(_ name: String) -> Match? {
        let key = name.lowercased()
        return byName[key].map { Match(emoji: $0, name: key) }
    }

    /// Best first: exact name, name prefix, word inside a name, word in the title.
    /// Within a group, the emoji used most comes first, then the shortest name.
    public func search(_ query: String, uses: [String: Int] = [:], limit: Int = 6) -> [Match] {
        let q = query.lowercased()
        guard !q.isEmpty else { return [] }
        var hits: [(match: Match, rank: Int, uses: Int, order: Int)] = []
        for (order, e) in all.enumerated() {
            var best: (name: String, rank: Int)?
            for n in e.names {
                guard let r = Self.rank(n, q) else { continue }
                if best == nil || (r, n.count) < (best!.rank, best!.name.count) { best = (n, r) }
            }
            if best == nil, q.count >= 3,
               e.title.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains(where: { $0.hasPrefix(q) }) {
                best = (e.names[0], 3)
            }
            if let best {
                hits.append((Match(emoji: e, name: best.name), best.rank, uses[e.names[0]] ?? 0, order))
            }
        }
        hits.sort {
            if $0.rank != $1.rank { return $0.rank < $1.rank }
            if $0.uses != $1.uses { return $0.uses > $1.uses }
            if $0.match.name.count != $1.match.name.count { return $0.match.name.count < $1.match.name.count }
            return $0.order < $1.order
        }
        return hits.prefix(limit).map(\.match)
    }

    private static func rank(_ name: String, _ q: String) -> Int? {
        if name == q { return 0 }
        if name.hasPrefix(q) { return 1 }
        if name.contains("_" + q) || name.contains("-" + q) { return 2 }
        return nil
    }
}
