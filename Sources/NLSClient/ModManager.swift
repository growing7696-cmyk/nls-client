import CryptoKit
import Foundation
import ImageIO

/// Copies the Modifications folder into Roblox.app. macOS Roblox ships as one bundle rather than
/// packages that can be fetched again, so every replaced file is backed up first.
struct ModManager {
    let robloxApp: URL
    let base: URL
    var replacesRivalsSky = false
    var assetCache = FileManager.default.temporaryDirectory.appending(path: "Roblox/rbx-storage")

    var modsFolder: URL { base.appending(path: "Modifications") }
    private var backups: URL { base.appending(path: "Backups") }
    private var manifestFile: URL { base.appending(path: "ModManifest.json") }
    private var fm: FileManager { .default }

    static let customFont = "content/fonts/CustomFont.ttf"

    /// Only asset folders are writable, so a mod can never replace Roblox's executables.
    private static let roots = [
        "content": "Contents/Resources/content",
        "ExtraContent": "Contents/Resources/ExtraContent",
        "PlatformContent": "Contents/Resources/PlatformContent",
        "ClientSettings": "Contents/MacOS/ClientSettings",
    ]

    private static let cacheRoot = "rbx-storage"

    /// RIVALS downloads its own sky instead of using sky512_*, so its cached copies are replaced too.
    /// Faces were matched by comparing their seams with Roblox's default sky.
    /// shortcut: only this one sky is known, and new IDs are needed whenever the game changes it.
    private static let rivalsSky = [
        "ft": "a564ec8aeef3614e788d02f0090089d8", "bk": "9244e00ff9fd6cee0bb40a262bb35d31",
        "lf": "a50f6563c50ca4d5dcb255ee5cfab097", "rt": "6c94b9385e52d221f0538aadaceead2d",
        "up": "78cb2e93aee0cdbd79b15a866bc93a54", "dn": "7328622d2d509b95dd4dd2c721d1ca8b",
    ]

    func target(_ relative: String) -> URL? {
        let parts = relative.split(separator: "/", maxSplits: 1)
        if parts.count == 2, parts[0] == Self.cacheRoot { return assetCache.appending(path: String(parts[1])) }
        guard parts.count == 2, let root = Self.roots[String(parts[0])] else { return nil }
        return robloxApp.appending(path: root).appending(path: String(parts[1]))
    }

    func apply() throws {
        // path -> hashes of every version we have written there; anything else on disk is Roblox's own file
        var manifest: [String: Set<String>] = [:]
        if let data = try readIfExists(manifestFile) {
            manifest = try JSONDecoder().decode([String: Set<String>].self, from: data)
        }
        let wanted = try wantedFiles(manifest)

        for (path, data) in wanted {
            guard let target = target(path) else { continue }
            let current = try readIfExists(target)
            if current == data { continue }

            if current.map({ manifest[path]?.contains(hash($0)) != true }) ?? true {
                try replace(backups.appending(path: path), with: current)
                manifest[path] = []
            }
            // recorded before writing, so a crash in between never makes us back up our own file
            manifest[path, default: []].insert(hash(data))
            try save(manifest)
            try replace(target, with: data)
        }

        for (path, hashes) in manifest where wanted[path] == nil {
            // if Roblox has updated the file since, its new version stays
            if let target = target(path), let current = try readIfExists(target), hashes.contains(hash(current)) {
                try replace(target, with: readIfExists(backups.appending(path: path)))
            }
            manifest[path] = nil
            try save(manifest)
            try replace(backups.appending(path: path), with: nil)
        }
    }

    private func wantedFiles(_ manifest: [String: Set<String>]) throws -> [String: Data] {
        var files: [String: Data] = [:]
        for root in Self.roots.keys {
            let folder = modsFolder.appending(path: root)
            guard let paths = fm.enumerator(atPath: folder.path) else { continue }
            for case let sub as String in paths where paths.fileAttributes?[.type] as? FileAttributeType == .typeRegular {
                let path = "\(root)/\(sub)"
                if sub.hasSuffix(".lock") || sub.hasSuffix(".DS_Store") { continue }
                if path.hasSuffix(".mesh"), ["heads", "compositing", "meshes"].contains(where: { path.hasPrefix("content/avatar/\($0)") }) { continue }
                let file = folder.appending(path: sub)
                // Finder makes these when a drag doesn't copy; applying one would replace the asset with a shortcut
                if try file.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile == true { throw AliasError(path: path) }
                files[path] = try Data(contentsOf: file)
            }
        }

        for (face, id) in Self.rivalsSky where replacesRivalsSky {
            let path = "\(Self.cacheRoot)/\(id.prefix(2))/\(id)"
            guard let texture = files["PlatformContent/pc/textures/sky/sky512_\(face).tex"],
                  let original = try original(path, manifest), let entry = Self.cacheEntry(original, image: texture) else { continue }
            files[path] = entry
        }

        // a custom font works by pointing every font family at it
        if files[Self.customFont] != nil, let families = target("content/fonts/families") {
            for name in try fm.contentsOfDirectory(atPath: families.path) where name.hasSuffix(".json") {
                let path = "content/fonts/families/\(name)"
                guard files[path] == nil, let original = try original(path, manifest),
                      var family = try JSONSerialization.jsonObject(with: original) as? [String: Any],
                      let faces = family["faces"] as? [[String: Any]] else { continue }
                family["faces"] = faces.map { $0.merging(["assetId": "rbxasset://fonts/CustomFont.ttf"]) { $1 } }
                files[path] = try JSONSerialization.data(withJSONObject: family, options: [.prettyPrinted, .sortedKeys])
            }
        }
        return files
    }

    /// Roblox's own version of a file, even while ours is in place.
    private func original(_ path: String, _ manifest: [String: Set<String>]) throws -> Data? {
        guard let target = target(path), let current = try readIfExists(target) else { return nil }
        return try manifest[path]?.contains(hash(current)) == true ? readIfExists(backups.appending(path: path)) : current
    }

    /// Swaps the image in a cached response: a 37 byte "RBXH" header with the body's size at byte 25 and its XXH32 at byte 29, then the body.
    static func cacheEntry(_ original: Data, image: Data) -> Data? {
        let header = [UInt8](original.prefix(37)), body = [UInt8](original.dropFirst(37))
        func bytes(_ value: UInt32) -> [UInt8] { withUnsafeBytes(of: value.littleEndian) { Array($0) } }
        // also makes sure Roblox still uses this format
        guard header.count == 37, header.starts(with: Array("RBXH".utf8)),
              Array(header[25..<33]) == bytes(UInt32(body.count)) + bytes(xxh32(body)),
              let source = CGImageSourceCreateWithData(image as CFData, nil),
              let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil), var png = opaquePNG(decoded, size: decoded.width) else { return nil }
        // rbx-storage.db also records the size, so a detailed photo is scaled down until it fits
        for size in stride(from: decoded.width - 64, through: 256, by: -64) where png.count > body.count {
            guard let smaller = opaquePNG(decoded, size: size) else { return nil }
            png = smaller
        }
        var new = [UInt8](png)
        // zeros after a PNG are ignored, so padding makes up the rest
        new += [UInt8](repeating: 0, count: max(0, body.count - new.count))
        return Data(header[..<25] + bytes(UInt32(new.count)) + bytes(xxh32(new)) + header[33...] + new)
    }

    /// Skies are square and have no transparency; leaving it out keeps the PNG small.
    private static func opaquePNG(_ image: CGImage, size: Int) -> Data? {
        let png = NSMutableData()
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        guard let opaque = context.makeImage(), let destination = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, opaque, nil)
        return CGImageDestinationFinalize(destination) ? png as Data : nil
    }

    /// Standard XXH32 with the seed Roblox uses for its cache.
    static func xxh32(_ data: [UInt8], seed: UInt32 = 0x00C4_E564) -> UInt32 {
        let p1: UInt32 = 2654435761, p2: UInt32 = 2246822519, p3: UInt32 = 3266489917, p4: UInt32 = 668265263, p5: UInt32 = 374761393
        func rotate(_ x: UInt32, _ n: UInt32) -> UInt32 { x << n | x >> (32 - n) }
        return data.withUnsafeBytes { raw in
            func word(_ i: Int) -> UInt32 { UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: i, as: UInt32.self)) }
            var i = 0, h = seed &+ p5
            if raw.count >= 16 {
                var a = seed &+ p1 &+ p2, b = seed &+ p2, c = seed, d = seed &- p1
                while i + 16 <= raw.count {
                    a = rotate(a &+ word(i) &* p2, 13) &* p1
                    b = rotate(b &+ word(i + 4) &* p2, 13) &* p1
                    c = rotate(c &+ word(i + 8) &* p2, 13) &* p1
                    d = rotate(d &+ word(i + 12) &* p2, 13) &* p1
                    i += 16
                }
                h = rotate(a, 1) &+ rotate(b, 7) &+ rotate(c, 12) &+ rotate(d, 18)
            }
            h = h &+ UInt32(raw.count)
            while i + 4 <= raw.count { h = rotate(h &+ word(i) &* p3, 17) &* p4; i += 4 }
            while i < raw.count { h = rotate(h &+ UInt32(raw[i]) &* p5, 11) &* p1; i += 1 }
            h = (h ^ h >> 15) &* p2
            h = (h ^ h >> 13) &* p3
            return h ^ h >> 16
        }
    }

    private func save(_ manifest: [String: Set<String>]) throws {
        try replace(manifestFile, with: JSONEncoder().encode(manifest))
    }

    private func readIfExists(_ url: URL) throws -> Data? {
        fm.fileExists(atPath: url.path) ? try Data(contentsOf: url) : nil
    }

    /// Writes `data`, or deletes the file when it is nil.
    private func replace(_ url: URL, with data: Data?) throws {
        if let data {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } else if fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }
    }

    private func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

struct AliasError: LocalizedError {
    let path: String
    var errorDescription: String? { "\(path) 파일은 가상본(바로가기)입니다. 모드 폴더에서 지우고 원본 파일을 복사해 넣으세요." }
}

/// Bundled mods, taken from the Windows app. Mod path -> resource.
struct ModPreset {
    let files: [String: String]

    static let avatarBackground = ModPreset(files: ["ExtraContent/places/Mobile.rbxl": "OldAvatarBackground.rbxl"])
    static let characterSounds = ModPreset(files: [
        "content/sounds/action_footsteps_plastic.mp3": "Sounds/OldWalk.mp3",
        "content/sounds/action_jump.mp3": "Sounds/OldJump.mp3",
        "content/sounds/action_get_up.mp3": "Sounds/OldGetUp.mp3",
        "content/sounds/action_jump_land.mp3": "Sounds/Empty.mp3",
        "content/sounds/action_swim.mp3": "Sounds/Empty.mp3",
        "content/sounds/impact_water.mp3": "Sounds/Empty.mp3",
    ])
    static func cursor(_ year: String) -> ModPreset {
        ModPreset(files: Dictionary(uniqueKeysWithValues: ["ArrowCursor.png", "ArrowFarCursor.png"].map {
            ("content/textures/Cursors/KeyboardMouse/\($0)", "Cursor/From\(year)/\($0)")
        }))
    }

    private func resource(_ name: String) -> URL { Bundle.main.resourceURL!.appending(path: "Mods/\(name)") }

    func isEnabled(in folder: URL) -> Bool {
        files.allSatisfy { FileManager.default.contentsEqual(atPath: folder.appending(path: $0.key).path, andPath: resource($0.value).path) }
    }

    func setEnabled(_ enabled: Bool, in folder: URL) throws {
        for (path, name) in files {
            let file = folder.appending(path: path)
            if enabled {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(contentsOf: resource(name)).write(to: file, options: .atomic)
            } else if FileManager.default.contentsEqual(atPath: file.path, andPath: resource(name).path) {
                try FileManager.default.removeItem(at: file)
            }
        }
    }
}
