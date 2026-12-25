import Foundation

enum Cleaner {
    static let folders = [
        Paths.robloxLogs,
        Paths.robloxData.appending(path: "rbx-storage"),
        FileManager.default.temporaryDirectory.appending(path: "Roblox"),
    ]

    static func files(in folders: [URL] = folders, olderThan days: Int) -> [URL] {
        let limit = Date().addingTimeInterval(-Double(days) * 86400)
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey]
        return folders.flatMap { folder -> [URL] in
            let all = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys))?.allObjects as? [URL] ?? []
            return all.filter {
                guard let values = try? $0.resourceValues(forKeys: keys), values.isRegularFile == true,
                      let modified = values.contentModificationDate else { return false }
                return modified < limit
            }
        }
    }
}
