import Foundation

/// FastFlags live in the Modifications folder, so ModManager applies them like any other mod.
struct FastFlags {
    let file: URL
    private(set) var values: [String: String] = [:]

    init(modsFolder: URL) throws {
        file = modsFolder.appending(path: "ClientSettings/ClientAppSettings.json")
        if FileManager.default.fileExists(atPath: file.path) {
            values = try Self.parse(Data(contentsOf: file))
        }
    }

    static func parse(_ data: Data) throws -> [String: String] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        return try object.mapValues { value in
            if let text = value as? String { return text }
            guard let number = value as? NSNumber else { throw CocoaError(.propertyListReadCorrupt) }
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue ? "True" : "False" }
            return number.stringValue
        }
    }

    mutating func update(_ changes: [String: String?]) throws {
        var new = values
        for (key, value) in changes { new[key] = value }
        if new.isEmpty {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        } else {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: new, options: [.prettyPrinted, .sortedKeys]).write(to: file, options: .atomic)
        }
        values = new
    }

    static let msaa = "FIntDebugForceMSAASamples"
    static let quality = "DFIntDebugFRMQualityLevelOverride"
    static let meshLevel = "DFIntCSGLevelOfDetailSwitchingDistanceStatic" // not a real flag, only stores the chosen level

    static func meshChanges(level: Int?) -> [String: String?] {
        var changes: [String: String?] = [meshLevel: level.map(String.init)]
        for (i, suffix) in ["", "L12", "L23", "L34"].enumerated() {
            // updateValue keeps nil as "delete this flag"; a subscript would drop the key instead
            changes.updateValue(level.map { String((max($0 - i, 0) + 1) * 250) }, forKey: "DFIntCSGLevelOfDetailSwitchingDistance" + suffix)
        }
        return changes
    }
}
