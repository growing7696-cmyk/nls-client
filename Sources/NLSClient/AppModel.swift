import AppKit
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published private(set) var current: Activity?
    @Published private(set) var history: [Activity] = []
    @Published private(set) var gameNames: [Int: String] = [:]
    @Published private(set) var location: String?
    @Published private(set) var flags: [String: String] = [:]
    @Published private(set) var robloxRunning = false
    /// Off by default like on Windows: it sends the server's IP to rovalra.com.
    @AppStorage("showServerLocation") var showServerLocation = false { didSet { updateLocation() } }

    /// Off by default: it edits Roblox's asset cache, which carries a risk for the account.
    @AppStorage("replacesRivalsSky") var replacesRivalsSky = false

    private let watcher = ActivityWatcher()
    private var fastFlags: FastFlags?
    let modsFolder = Paths.base.appending(path: "Modifications")

    private init() {
        attempt("FastFlag 파일을 읽지 못했습니다") {
            try FileManager.default.createDirectory(at: modsFolder, withIntermediateDirectories: true)
            fastFlags = try FastFlags(modsFolder: modsFolder)
            flags = fastFlags!.values
        }
        watcher.start(isRobloxRunning: { !Self.robloxProcesses().isEmpty }) { [weak self] current, history in
            MainActor.assumeIsolated { self?.activityChanged(current, history) }
        }
        robloxRunning = !Self.robloxProcesses().isEmpty
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.robloxRunning = !Self.robloxProcesses().isEmpty }
            }
        }
    }

    nonisolated static func robloxProcesses(suffix: String = "") -> [NSRunningApplication] {
        guard let app = Paths.robloxApp, let id = Bundle(url: app)?.bundleIdentifier else { return [] }
        return NSRunningApplication.runningApplications(withBundleIdentifier: id + suffix)
    }

    // MARK: Launching

    func launch(_ url: URL? = nil) async {
        guard let app = Paths.robloxApp else {
            alert("Roblox를 찾을 수 없습니다", "roblox.com에서 Roblox를 먼저 설치하세요.")
            return
        }
        // a link has to reach the running client; mods can only be applied while it is closed
        if url == nil, !Self.robloxProcesses().isEmpty {
            guard confirm("Roblox를 다시 시작할까요?", "변경 사항은 Roblox가 꺼져 있을 때만 적용됩니다. 진행 중인 게임은 종료됩니다.", button: "다시 시작"),
                  await quitRoblox() else { return }
        }
        if Self.robloxProcesses().isEmpty {
            do {
                try ModManager(robloxApp: app, base: Paths.base, replacesRivalsSky: replacesRivalsSky).apply()
            } catch {
                let hint = error is AliasError ? "" : "\n\n시스템 설정 > 개인정보 보호 및 보안 > 앱 관리에서 NLS Client를 허용했는지 확인하세요."
                guard confirm("모드를 적용하지 못했습니다", error.localizedDescription + hint, button: "그대로 실행") else { return }
            }
        } else if url == nil {
            return alert("모드를 적용하지 못했습니다", "Roblox가 다시 켜졌습니다. Roblox를 완전히 종료한 뒤 다시 시도하세요.")
        }
        do {
            let configuration = NSWorkspace.OpenConfiguration()
            if let url {
                try await NSWorkspace.shared.open([url], withApplicationAt: app, configuration: configuration)
            } else {
                try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
            }
        } catch {
            alert("Roblox를 실행하지 못했습니다", error.localizedDescription)
        }
    }

    @discardableResult
    func quitRoblox() async -> Bool {
        // Roblox's menu bar helper starts Roblox again as soon as it quits, so it has to go first
        let helpers = Self.robloxProcesses(suffix: ".MenuBar")
        helpers.forEach { $0.terminate() }
        for _ in 0..<10 where helpers.contains(where: { !$0.isTerminated }) { try? await Task.sleep(for: .milliseconds(200)) }
        helpers.filter { !$0.isTerminated }.forEach { $0.forceTerminate() }

        Self.robloxProcesses().forEach { $0.terminate() }
        for _ in 0..<50 {
            if Self.robloxProcesses().isEmpty { return true }
            try? await Task.sleep(for: .milliseconds(200))
        }
        alert("Roblox가 종료되지 않았습니다", "Roblox를 직접 종료한 뒤 다시 시도하세요.")
        return false
    }

    // MARK: Links

    var handlesLinks: Bool {
        NSWorkspace.shared.urlForApplication(toOpen: URL(string: "roblox-player:")!)?.standardizedFileURL == Bundle.main.bundleURL.standardizedFileURL
    }

    func setHandlesLinks(_ enabled: Bool) async {
        guard let app = enabled ? Bundle.main.bundleURL : Paths.robloxApp else { return }
        do {
            for scheme in ["roblox-player", "roblox"] {
                try await NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: scheme)
            }
        } catch {
            alert("링크 설정을 바꾸지 못했습니다", error.localizedDescription)
        }
        objectWillChange.send()
    }

    // MARK: FastFlags and mods

    func updateFlags(_ changes: [String: String?]) {
        attempt("FastFlag를 저장하지 못했습니다") {
            fastFlags = try FastFlags(modsFolder: modsFolder) // reread, so edits made outside the app are kept and an unreadable file is never overwritten
            try fastFlags?.update(changes)
            flags = fastFlags?.values ?? [:]
        }
    }

    func attempt(_ title: String, _ action: () throws -> Void) {
        do { try action() } catch { alert(title, error.localizedDescription) }
        objectWillChange.send()
    }

    // MARK: Activity

    func name(of activity: Activity) -> String {
        activity.universeId.flatMap { gameNames[$0] } ?? "Place \(activity.placeId)"
    }

    private func activityChanged(_ current: Activity?, _ history: [Activity]) {
        let serverChanged = current?.address != self.current?.address
        (self.current, self.history) = (current, history)
        if serverChanged { updateLocation() }

        let unknown = Set((history + [current].compactMap { $0 }).compactMap(\.universeId)).subtracting(gameNames.keys)
        guard !unknown.isEmpty else { return }
        Task {
            struct Response: Decodable { struct Game: Decodable { let id: Int; let name: String }; let data: [Game] }
            let ids = unknown.prefix(50).map(String.init).joined(separator: ",")
            if let response: Response = await fetch("https://games.roblox.com/v1/games?universeIds=\(ids)") {
                for game in response.data { gameNames[game.id] = game.name }
            }
        }
    }

    private func updateLocation() {
        location = nil
        guard showServerLocation, let address = current?.address, !address.hasPrefix("10.") else { return }
        Task {
            struct Response: Decodable {
                struct Location: Decodable { let city, region, country_name: String? }
                let location: Location?
            }
            let response: Response? = await fetch("https://apis.rovalra.com/v1/geolocation?ip=\(address)")
            guard current?.address == address, showServerLocation else { return }
            var parts: [String] = []
            for part in [response?.location?.city, response?.location?.region, response?.location?.country_name] {
                if let part, !parts.contains(part) { parts.append(part) }
            }
            location = parts.isEmpty ? "위치를 알 수 없음" : parts.joined(separator: ", ")
        }
    }

    private func fetch<T: Decodable>(_ url: String) async -> T? {
        guard let (data, _) = try? await URLSession.shared.data(from: URL(string: url)!) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    // MARK: Dialogs

    func alert(_ title: String, _ text: String) { _ = dialog(title, text, buttons: ["확인"]) }
    func confirm(_ title: String, _ text: String, button: String) -> Bool { dialog(title, text, buttons: [button, "취소"]) }

    private func dialog(_ title: String, _ text: String, buttons: [String]) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        buttons.forEach { alert.addButton(withTitle: $0) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }
}
