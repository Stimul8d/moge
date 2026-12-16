import Foundation

public struct Gif: Equatable, Identifiable {
    public let id: String
    public let title: String
    public let thumb: URL
    public let full: URL
    /// Width divided by height.
    public let ratio: Double

    public init(id: String, title: String, thumb: URL, full: URL, ratio: Double) {
        (self.id, self.title, self.thumb, self.full, self.ratio) = (id, title, thumb, full, ratio)
    }

    /// Reads a Klipy search answer. A GIF comes in four sizes, and any of them can be missing.
    public static func parse(_ data: Data) throws -> [Gif] {
        struct Answer: Decodable { let data: Page }
        struct Page: Decodable { let data: [Item] }
        struct Item: Decodable { let slug: String; let title: String?; let file: [String: Formats]? }
        struct Formats: Decodable { let gif: File? }
        struct File: Decodable { let url: URL; let width: Double?; let height: Double? }

        return try JSONDecoder().decode(Answer.self, from: data).data.data.compactMap { item in
            func first(_ sizes: [String]) -> File? { sizes.lazy.compactMap { item.file?[$0]?.gif }.first }
            guard let thumb = first(["sm", "xs", "md", "hd"]), let full = first(["md", "sm", "hd", "xs"]) else { return nil }
            let w = thumb.width ?? 1, h = thumb.height ?? 1
            return Gif(id: item.slug, title: item.title ?? "", thumb: thumb.url, full: full.url, ratio: w > 0 && h > 0 ? w / h : 1)
        }
    }
}
