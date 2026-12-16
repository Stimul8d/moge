import Foundation
import MogeCore
import Security

enum Klipy {
    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private struct NotFound: Error {}

    // The Klipy rules do not let an app keep copies of GIFs, so nothing goes to the disk cache.
    private static let session = URLSession(configuration: .ephemeral)

    /// The build script adds this key. A copy built from the public source has none.
    static let builtInKey = Bundle.main.object(forInfoDictionaryKey: "MogeKlipyKey") as? String

    // Read once, because the keychain is too slow to ask on each key press.
    private(set) static var key: String? = builtInKey ?? readKey()

    static func search(_ words: String, key: String? = Klipy.key) async throws -> [Gif] {
        guard let key, key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else {
            throw Failure(errorDescription: "Klipy did not accept the key")
        }
        var url = URLComponents(string: "https://api.klipy.com/api/v1/\(key)/gifs/search")!
        url.queryItems = [
            .init(name: "q", value: words), .init(name: "per_page", value: "9"),
            .init(name: "content_filter", value: "medium"), .init(name: "format_filter", value: "gif"),
        ]
        do {
            return try Gif.parse(await download(url.url!))
        } catch is NotFound {
            // Klipy answers a bad key with 404.
            throw Failure(errorDescription: "Klipy did not accept the key")
        } catch is DecodingError {
            throw Failure(errorDescription: "Moge cannot read the answer from Klipy")
        }
    }

    static func download(_ url: URL) async throws -> Data {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: URLRequest(url: url, timeoutInterval: 15))
        } catch let error as URLError where error.code != .cancelled {
            throw Failure(errorDescription: "Cannot reach Klipy")
        }
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: return data
        case 404: throw NotFound()
        case 401, 403: throw Failure(errorDescription: "Klipy did not accept the key")
        case 429: throw Failure(errorDescription: "Klipy search limit reached, try again later")
        case let code: throw Failure(errorDescription: "Klipy error \(code)")
        }
    }

    // MARK: Files

    private static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("com.sofakaiju.moge/gifs")
    }

    static func file(for gif: Gif) async throws -> URL {
        let data = try await download(gif.full)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(gif.id.filter { $0.isLetter || $0.isNumber } + ".gif")
        try data.write(to: file, options: .atomic)
        DispatchQueue.main.asyncAfter(deadline: .now() + 120) { try? FileManager.default.removeItem(at: file) }
        return file
    }

    /// Removes what is left if Moge quit before a file's two minutes were over.
    static func removeOldFiles() { try? FileManager.default.removeItem(at: folder) }

    // MARK: Keychain

    private static let entry: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "com.sofakaiju.moge", kSecAttrAccount: "klipy",
    ]

    private static func readKey() -> String? {
        var result: CFTypeRef?
        let query = entry.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ new: String) throws {
        SecItemDelete(entry as CFDictionary)
        let status = SecItemAdd(entry.merging([kSecValueData: Data(new.utf8)]) { $1 } as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure(errorDescription: "Keychain error \(status)") }
        key = new
    }
}
