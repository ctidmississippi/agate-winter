import Foundation

/// Last-good copies of feeds, kept in the caches folder so spotty connections still show something.
enum DiskCache {
    private static func url(_ key: String) -> URL? {
        let safe = key.map { $0.isLetter || $0.isNumber || $0 == "-" ? String($0) : "_" }.joined()
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("agate-\(safe).json")
    }

    static func save(_ data: Data, key: String) {
        guard let u = url(key) else { return }
        try? data.write(to: u, options: .atomic)
    }

    /// The saved bytes and when they were saved.
    static func load(key: String) -> (data: Data, saved: Date)? {
        guard let u = url(key), let data = try? Data(contentsOf: u) else { return nil }
        let saved = (try? FileManager.default.attributesOfItem(atPath: u.path)[.modificationDate] as? Date) ?? nil
        return (data, saved ?? Date())
    }
}
