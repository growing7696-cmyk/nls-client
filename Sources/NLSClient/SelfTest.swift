import Foundation
import ImageIO

/// `swift run NLSClient --self-test`: works on temporary files only. XCTest needs a full Xcode install, this doesn't.
func selfTest() throws {
    let fm = FileManager.default
    let temp = fm.temporaryDirectory.appending(path: "fishstrap-test-\(UUID().uuidString)")
    defer { try? fm.removeItem(at: temp) }

    func write(_ text: String, _ url: URL) throws {
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }
    func read(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    // mods: replace, add, swap, keep Roblox updates, restore
    let mods = ModManager(robloxApp: temp.appending(path: "Roblox.app"), base: temp.appending(path: "base"), replacesRivalsSky: true, assetCache: temp.appending(path: "cache"))
    let sound = "content/sounds/a.mp3", added = "ExtraContent/new.txt", family = "content/fonts/families/Arimo.json"
    let soundMod = mods.modsFolder.appending(path: sound), addedMod = mods.modsFolder.appending(path: added)
    let fontMod = mods.modsFolder.appending(path: ModManager.customFont)
    let originalFamily = #"{"name":"Arimo","faces":[{"weight":400,"assetId":"rbxasset://fonts/Arimo.ttf"}]}"#
    try write("original", mods.target(sound)!)
    try write(originalFamily, mods.target(family)!)
    try write("mod1", soundMod)
    try write("new", addedMod)
    try write("font", fontMod)
    try write("evil", mods.modsFolder.appending(path: "MacOS/RobloxPlayer"))
    try mods.apply()
    precondition(read(mods.target(sound)!) == "mod1" && read(mods.target(added)!) == "new")
    precondition(read(mods.target(family)!)!.contains("CustomFont.ttf"))
    precondition(mods.target("MacOS/RobloxPlayer") == nil)
    precondition(!fm.fileExists(atPath: mods.robloxApp.appending(path: "Contents/MacOS/RobloxPlayer").path))

    try write("mod2", soundMod)
    try mods.apply()
    precondition(read(mods.target(sound)!) == "mod2")

    let alias = mods.modsFolder.appending(path: "content/sounds/alias.mp3")
    try URL.writeBookmarkData(soundMod.bookmarkData(options: .suitableForBookmarkFile), to: alias)
    do { try mods.apply(); preconditionFailure("alias was applied") } catch is AliasError {}
    try fm.removeItem(at: alias)

    try write("updated original", mods.target(sound)!) // Roblox update while modded
    try mods.apply()
    precondition(read(mods.target(sound)!) == "mod2")

    for file in [soundMod, addedMod, fontMod] { try fm.removeItem(at: file) }
    try mods.apply()
    precondition(read(mods.target(sound)!) == "updated original")
    precondition(read(mods.target(family)!) == originalFamily)
    precondition(!fm.fileExists(atPath: mods.target(added)!.path))

    // a sky also replaces the cached RIVALS one, stays stable when applied twice, and is restored
    precondition(ModManager.xxh32([], seed: 0) == 0x02CC_5D05 && ModManager.xxh32(Array("Nobody inspects the spammish repetition".utf8), seed: 0) == 0xE229_3B2F)
    let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!
    let sum = withUnsafeBytes(of: ModManager.xxh32(Array("old".utf8)).littleEndian) { Data($0) }
    let entry = Data("RBXH".utf8) + Data(count: 21) + Data([3, 0, 0, 0]) + sum + Data(count: 4) + Data("old".utf8)
    let cached = mods.target("rbx-storage/a5/a564ec8aeef3614e788d02f0090089d8")!
    let sky = mods.modsFolder.appending(path: "PlatformContent/pc/textures/sky/sky512_ft.tex")
    try write("", sky)
    try png.write(to: sky)
    try write("", cached)
    try entry.write(to: cached)
    for _ in 0..<2 {
        try mods.apply()
        let body = try Data(contentsOf: cached).dropFirst(37)
        precondition(body.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    }
    try fm.removeItem(at: sky)
    try mods.apply()
    let restored = try Data(contentsOf: cached)
    precondition(restored == entry)

    // a photo becomes six skies that share their colours where they meet, and a detailed one still fits RIVALS' cache
    let noise = CGContext(data: nil, width: 600, height: 300, bitsPerComponent: 8, bytesPerRow: 2400, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let bytes = noise.data!.assumingMemoryBound(to: UInt8.self)
    for i in 0..<720_000 { bytes[i] = UInt8.random(in: 0...255) }
    let photo = temp.appending(path: "photo.png"), destination = CGImageDestinationCreateWithURL(photo as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, noise.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
    let skies = SkyMaker.textures(from: photo)!
    precondition(skies.count == 6 && skies.values.allSatisfy { $0.count == 699_192 })
    let front = skies["sky512_ft.tex"]!, lastBlock = 128 + (256 * 256 - 1) * 8
    precondition(front[128..<136] == skies["sky512_up.tex"]![128..<136] && front[lastBlock..<lastBlock + 8] == skies["sky512_dn.tex"]![128..<136])
    for row in 0..<256 { // left and right edges
        let left = 128 + row * 256 * 8, right = left + 255 * 8
        precondition(front[left..<left + 8] == front[right..<right + 8])
    }
    precondition(SkyMaker.textures(from: temp.appending(path: "cache/a5/a564ec8aeef3614e788d02f0090089d8")) == nil)
    let oldBody = [UInt8](repeating: 7, count: 700_000)
    let bigEntry = Data("RBXH".utf8) + Data(count: 21) + withUnsafeBytes(of: UInt32(oldBody.count).littleEndian) { Data($0) }
        + withUnsafeBytes(of: ModManager.xxh32(oldBody).littleEndian) { Data($0) } + Data(count: 4) + Data(oldBody)
    precondition(ModManager.cacheEntry(bigEntry, image: skies["sky512_ft.tex"]!)?.count == bigEntry.count)

    // flags
    let parsed = try FastFlags.parse(Data(#"{"a":true,"b":5,"c":"x"}"#.utf8))
    precondition(parsed == ["a": "True", "b": "5", "c": "x"])
    precondition((try? FastFlags.parse(Data(#"{"a":[1]}"#.utf8))) == nil)
    var flags = try FastFlags(modsFolder: mods.modsFolder)
    try flags.update(FastFlags.meshChanges(level: 3))
    precondition(flags.values["DFIntCSGLevelOfDetailSwitchingDistance"] == "1000" && flags.values["DFIntCSGLevelOfDetailSwitchingDistanceL34"] == "250")
    let reloaded = try FastFlags(modsFolder: mods.modsFolder)
    precondition(reloaded.values == flags.values)
    try flags.update(FastFlags.meshChanges(level: nil))
    precondition(flags.values.isEmpty && !fm.fileExists(atPath: flags.file.path))

    // global settings, including a locked file
    let settings = GlobalSettings(file: temp.appending(path: "gbs.xml"))
    try write(#"<roblox><Item class="UserGameSettings"><Properties><int name="FramerateCap">60</int><bool name="Other">true</bool></Properties></Item></roblox>"#, settings.file)
    try settings.setLocked(true)
    try settings.set(.framerateCap, "240")
    precondition(settings.isLocked && read(settings.file)!.contains(#"name="Other">true"#))
    let saved = try settings.values([.framerateCap])
    precondition(saved == [.framerateCap: "240"])
    try settings.setLocked(false)

    // activity, lines as logged by Roblox 0.750 on macOS
    let job = "bf6b654f-48f7-44b1-bcb9-00d3a8d9794f"
    func log(_ parser: inout ActivityParser, _ messages: [String]) {
        for message in messages { parser.read("2026-12-24T15:38:57.473Z,9213.473633,6e273000,6 " + message) }
    }
    let join = [
        "[FLog::Output] ! Joining game '\(job)' place 1818 at 10.205.15.140",
        "[FLog::GameJoinLoadTime] Report game_join_loadtime: sid:x, referral_page:DeepLink, placeid:1818, userid:1, universeid:42, ",
        "[FLog::Network] UDMUX Address = 128.116.55.33, Port = 65112 | RCC Server Address = 10.205.15.140, Port = 65112",
        "[FLog::Network] serverId: 128.116.55.33|65112",
    ]
    var parser = ActivityParser()
    log(&parser, join)
    precondition(parser.inGame && parser.current?.address == "128.116.55.33" && parser.current?.universeId == 42)
    log(&parser, [#"[FLog::UgcExperienceController] UgcExperienceController: doTeleport: joinScriptUrl JoinTypeId"%3a4%2c"#,
                  "[FLog::Network] Time to disconnect replication data: 0.05"])
    precondition(!parser.inGame && parser.history.first?.jobId == job && parser.history[0].isPublic)
    log(&parser, join)
    precondition(parser.current?.isPublic == false) // reserved server
    log(&parser, ["[FLog::Network] Time to disconnect replication data: 0.05", join[0], "[FLog::SingleSurfaceApp] leaveUGCGameInternal"])
    precondition(parser.current == nil && parser.history.count == 2)

    // cleaner
    let old = temp.appending(path: "logs/old.log")
    try write("", old)
    try write("", temp.appending(path: "logs/new.log"))
    try fm.setAttributes([.modificationDate: Date().addingTimeInterval(-10 * 86400)], ofItemAtPath: old.path)
    precondition(Cleaner.files(in: [temp.appending(path: "logs")], olderThan: 7).map(\.lastPathComponent) == ["old.log"])

    print("self-test passed")
}
