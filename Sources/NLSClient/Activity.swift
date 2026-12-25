import Foundation

struct Activity: Identifiable, Equatable {
    var id: String { jobId + "\(joined?.timeIntervalSince1970 ?? 0)" }
    var placeId: Int
    var jobId: String
    var address: String
    var universeId: Int?
    /// Private and reserved servers can't be rejoined or shared by server ID.
    var isPublic = true
    var joined: Date?
    var left: Date?

    var rejoinURL: URL { URL(string: "roblox://experiences/start?placeId=\(placeId)&gameInstanceId=\(jobId)")! }
    var inviteURL: URL { URL(string: "https://www.fishstrap.app/v1/joingame?placeId=\(placeId)&gameInstanceId=\(jobId)")! }
}

/// Port of ActivityWatcher.ReadLogEntry; Roblox logs the same entries on macOS.
struct ActivityParser {
    private(set) var current: Activity?
    private(set) var history: [Activity] = [] // newest first
    private var reservedTeleport = false

    var inGame: Bool { current?.joined != nil }

    mutating func read(_ line: String) {
        guard let space = line.firstIndex(of: " ") else { return }
        let message = line[line.index(after: space)...]
        guard message.hasPrefix("[FLog::") else { return }

        if message.hasPrefix("[FLog::SingleSurfaceApp] leaveUGCGameInternal") {
            if !inGame { current = nil } // cancelled or failed join
        } else if current == nil {
            if message.hasPrefix("[FLog::Output] ! Joining game"),
               let match = message.firstMatch(of: #/! Joining game '([0-9a-f\-]{36})' place ([0-9]+) at ([0-9.]+)/#),
               let place = Int(match.2) {
                current = Activity(placeId: place, jobId: String(match.1), address: String(match.3), isPublic: !reservedTeleport)
                reservedTeleport = false
            }
        } else if !inGame {
            if message.hasPrefix("[FLog::GameJoinLoadTime] Report game_join_loadtime:") {
                current?.universeId = message.firstMatch(of: #/universeid:([0-9]+)/#).flatMap { Int($0.1) }
                if let referral = message.firstMatch(of: #/referral_page:([^,]+)/#)?.1.lowercased(),
                   referral.contains("requestprivategame") || referral.contains("gamedetailpagejshybridevent") {
                    current?.isPublic = false
                }
            } else if message.hasPrefix("[FLog::Network] UDMUX Address = ") {
                if let match = message.firstMatch(of: #/UDMUX Address = ([0-9.]+), Port = [0-9]+ \| RCC Server Address = ([0-9.]+)/#),
                   String(match.2) == current?.address {
                    current?.address = String(match.1)
                }
            } else if message.hasPrefix("[FLog::Network] serverId:"),
                      let match = message.firstMatch(of: #/serverId: ([0-9.]+)\|/#), String(match.1) == current?.address {
                current?.joined = Self.date(line)
            }
        } else if message.hasPrefix("[FLog::Network] Time to disconnect replication data:") {
            leave(at: Self.date(line))
        } else if message.hasPrefix("[FLog::UgcExperienceController] UgcExperienceController: doTeleport: joinScriptUrl") {
            // 4 = NewGamePrivateGame, 6 = SpecificPrivateGame
            let type = message.firstMatch(of: #/JoinTypeId"%3a(\d+)%2c/#)?.1
            reservedTeleport = type == "4" || type == "6"
        }
    }

    /// Also called when Roblox is gone without logging a disconnect.
    mutating func leave(at date: Date) {
        if var activity = current, inGame {
            activity.left = date
            history.insert(activity, at: 0)
        }
        current = nil
    }

    private static let dates: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static func date(_ line: String) -> Date {
        dates.date(from: String(line.prefix { $0 != "," })) ?? Date()
    }
}

/// Follows the newest Roblox player log.
final class ActivityWatcher {
    private let queue = DispatchQueue(label: "activity-watcher")
    private var timer: DispatchSourceTimer?
    private var parser = ActivityParser()
    private var file: URL?
    private var offset: UInt64 = 0
    private var pending = Data()

    func start(isRobloxRunning: @escaping () -> Bool, onChange: @escaping (Activity?, [Activity]) -> Void) {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1)
        timer.setEventHandler { [self] in
            let before = (parser.current, parser.history)
            poll(running: isRobloxRunning())
            if before != (parser.current, parser.history) {
                let (current, history) = (parser.inGame ? parser.current : nil, parser.history)
                DispatchQueue.main.async { onChange(current, history) }
            }
        }
        timer.resume()
        self.timer = timer
    }

    private func poll(running: Bool) {
        let logs = (try? FileManager.default.contentsOfDirectory(at: Paths.robloxLogs, includingPropertiesForKeys: [.creationDateKey])) ?? []
        let newest = logs
            .filter { $0.lastPathComponent.contains("_Player_") && !$0.lastPathComponent.contains("CrashHandler") }
            .max { created($0) < created($1) }
        if let newest, newest.lastPathComponent != file?.lastPathComponent {
            parser.leave(at: Date())
            (file, offset, pending) = (newest, 0, Data())
        }
        if let file, let handle = try? FileHandle(forReadingFrom: file) {
            defer { try? handle.close() }
            try? handle.seek(toOffset: offset)
            let data = (try? handle.readToEnd()) ?? Data()
            offset += UInt64(data.count)
            pending += data
            if let end = pending.lastIndex(of: 0x0A) { // keep a half-written last line for the next poll
                String(decoding: pending[..<end], as: UTF8.self).split(whereSeparator: \.isNewline).forEach { parser.read(String($0)) }
                pending = Data(pending[(end + 1)...])
            }
        }
        if !running { parser.leave(at: Date()) }
    }

    private func created(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
    }
}
