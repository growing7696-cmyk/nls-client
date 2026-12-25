import Foundation

/// Roblox's own settings file. Roblox rewrites it on exit, so only edit it while Roblox is closed.
struct GlobalSettings {
    let file: URL

    enum Key: String {
        case framerateCap = "FramerateCap", quality = "SavedQualityLevel", sensitivity = "MouseSensitivity"
        case transparency = "PreferredTransparency", reducedMotion = "ReducedMotion", textSize = "PreferredTextSize"
    }

    private func node(_ key: Key, in document: XMLDocument) throws -> XMLNode? {
        try document.nodes(forXPath: "//Item[@class='UserGameSettings']/Properties/*[@name='\(key.rawValue)']").first
    }

    private func load() throws -> XMLDocument { try XMLDocument(contentsOf: file, options: .nodePreserveAll) }

    func values(_ keys: [Key]) throws -> [Key: String] {
        let document = try load()
        return try keys.reduce(into: [:]) { $0[$1] = try node($1, in: document)?.stringValue }
    }

    func set(_ key: Key, _ value: String) throws {
        let document = try load()
        guard let node = try node(key, in: document) else { throw CocoaError(.fileReadCorruptFile) }
        node.stringValue = value
        let locked = isLocked
        if locked { try setLocked(false) }
        defer { if locked { try? setLocked(true) } }
        try document.xmlData(options: .nodePreserveAll).write(to: file, options: .atomic)
    }

    var isLocked: Bool {
        (try? FileManager.default.attributesOfItem(atPath: file.path)[.immutable] as? Bool) ?? false
    }

    func setLocked(_ locked: Bool) throws {
        try FileManager.default.setAttributes([.immutable: locked], ofItemAtPath: file.path)
    }
}
