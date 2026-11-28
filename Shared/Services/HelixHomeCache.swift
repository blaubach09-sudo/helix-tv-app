//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import CryptoKit
import Foundation
import JellyfinAPI

enum HelixHomeCache {

    private static let directory: URL? = {
        guard let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }

        let dir = base.appendingPathComponent("helix-home", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private static func fileURL(for key: String) -> URL? {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory?.appendingPathComponent(digest + ".json")
    }

    static func read<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let url = fileURL(for: key), let data = try? Data(contentsOf: url) else { return nil }

        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func write(_ value: some Encodable, key: String) {
        guard let url = fileURL(for: key), let data = try? JSONEncoder().encode(value) else { return }

        Task.detached(priority: .utility) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// A home-row view model that can paint from the on-disk copy before the network answers.
@MainActor
protocol HelixHomeCacheable: AnyObject {

    /// Turns on saving for this row and fills it from disk if a saved copy exists.
    /// Returns true when the row now has content to show.
    func seedFromHomeCache() -> Bool
}

/// Disk form of an ItemPatch (home rows hand back patches, which aren't Codable themselves).
struct HelixCachedItemPatch: Codable {

    let value: BaseItemDto
    let fields: [String]
    let userDataFields: [String]

    init(_ patch: ItemPatch) {
        self.value = patch.value
        self.fields = Array(patch.fields)
        self.userDataFields = Array(patch.userDataFields)
    }

    var patch: ItemPatch {
        ItemPatch(value: value, fields: Set(fields), userDataFields: Set(userDataFields))
    }
}

extension HelixHomeCache {

    static func writePage(_ page: [some Any], key: String) {
        if let patches = page as? [ItemPatch] {
            write(patches.map(HelixCachedItemPatch.init), key: key)
        } else if let encodable = page as? any Encodable {
            write(encodable, key: key)
        }
    }

    static func readPage<T>(_ type: [T].Type, key: String) -> [T]? {
        if T.self == ItemPatch.self {
            return read([HelixCachedItemPatch].self, key: key)?.map(\.patch) as? [T]
        }
        guard let decodableType = type as? any Decodable.Type else { return nil }

        return read(decodableType, key: key) as? [T]
    }
}
