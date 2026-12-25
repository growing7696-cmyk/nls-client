import AppKit

enum Paths {
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static let robloxData = home.appending(path: "Library/Roblox")
    static let robloxLogs = home.appending(path: "Library/Logs/Roblox")
    static let globalSettings = robloxData.appending(path: "GlobalBasicSettings_13.xml")

    /// Overridable with `defaults write io.github.growing7696-cmyk.nls-client basePath …` or `-basePath …`.
    /// Shared with Fishstrap in Mac on purpose: a second folder would back up already modded Roblox files as originals.
    static let base = UserDefaults.standard.string(forKey: "basePath").map { URL(filePath: $0) }
        ?? home.appending(path: "Library/Application Support/Fishstrap")

    /// Overridable the same way with `robloxPath`, for installs outside the usual folders.
    static var robloxApp: URL? {
        if let path = UserDefaults.standard.string(forKey: "robloxPath") { return URL(filePath: path) }
        return [URL(filePath: "/Applications/Roblox.app"), home.appending(path: "Applications/Roblox.app")]
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }
}
