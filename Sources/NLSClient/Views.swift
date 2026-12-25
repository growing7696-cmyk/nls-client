import SwiftUI
import UniformTypeIdentifiers

/// In SDK 27 `@State` is a macro whose plugin only ships with Xcode; the alias keeps command line tools builds working.
typealias ViewState<Value> = SwiftUI.State<Value>

private enum Tab: String, CaseIterable {
    case home = "실행", mods = "모드", flags = "FastFlags", settings = "Roblox 설정", cleaner = "정리"

    var symbol: String {
        switch self {
        case .home: return "play"
        case .mods: return "cube"
        case .flags: return "flag"
        case .settings: return "slider.horizontal.3"
        case .cleaner: return "trash"
        }
    }
}

struct MainView: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var tab = Tab.home

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(Color.line).frame(width: 1)
            Group {
                switch tab {
                case .home: HomeView()
                case .mods: ModsView()
                case .flags: FastFlagsView()
                case .settings: GlobalSettingsView()
                case .cleaner: CleanerView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 740, minHeight: 500)
        .foregroundStyle(.white)
        .background(Color.black.ignoresSafeArea())
        .buttonStyle(LineButton())
        .toggleStyle(LineToggle())
        .tint(.white)
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("NLS").font(.system(size: 30, weight: .black)).padding(.leading, 12).padding(.bottom, 16)
            ForEach(Tab.allCases, id: \.self) { item in
                Button { tab = item } label: {
                    Label(item.rawValue, systemImage: item.symbol)
                        .font(.system(size: 13, weight: tab == item ? .semibold : .regular))
                        .foregroundStyle(tab == item ? .black : .white)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                        .background(tab == item ? Color.white : .black)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
            Spacer()
            HStack(spacing: 8) {
                Rectangle().fill(model.robloxRunning ? .white : .black).frame(width: 8, height: 8).overlay(Rectangle().stroke(.white))
                Text(model.current.map(model.name) ?? (model.robloxRunning ? "Roblox 켜짐" : "Roblox 꺼짐")).lineLimit(1)
            }
            .font(.system(size: 11))
            .foregroundStyle(Color.dim)
            .padding(12)
        }
        .padding(12)
        .frame(width: 184)
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let game = model.current {
            Text(model.name(of: game))
            if let location = model.location { Text(location) }
            if game.isPublic { Button("초대 링크 복사") { copyInvite(game) } }
            Divider()
        }
        Button("Roblox 실행") { Task { await model.launch() } }
        Button("NLS Client 열기") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Button("NLS Client 종료") { NSApp.terminate(nil) }
    }
}

private func copyInvite(_ game: Activity) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(game.inviteURL.absoluteString, forType: .string)
}

private struct HomeView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero
                Panel(title: "현재 서버") {
                    Row(title: model.current.map(model.name) ?? "게임 중이 아닙니다", detail: model.current.flatMap { $0.isPublic ? model.location : "비공개 서버" }) {
                        if let game = model.current, game.isPublic { Button("초대 링크 복사") { copyInvite(game) } }
                    }
                    Row(title: "서버 위치 표시", detail: "서버 IP를 rovalra.com으로 보내 위치를 조회합니다.") {
                        Toggle("서버 위치 표시", isOn: $model.showServerLocation)
                    }
                }
                Panel(title: "최근 서버") {
                    if model.history.isEmpty { Text("기록이 없습니다").foregroundStyle(Color.dim) }
                    ForEach(model.history) { game in
                        Row(title: model.name(of: game), detail: played(game)) {
                            if game.isPublic { Button("다시 참가") { Task { await model.launch(game.rejoinURL) } } }
                        }
                    }
                }
                Panel {
                    Row(title: "웹사이트의 플레이 버튼을 NLS Client로 열기", detail: "Roblox가 업데이트되어도 실행할 때마다 모드를 다시 적용합니다.") {
                        Toggle("웹사이트의 플레이 버튼을 NLS Client로 열기", isOn: Binding(get: { model.handlesLinks }, set: { on in Task { await model.setHandlesLinks(on) } }))
                    }
                }
            }
            .padding(32)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
    }

    private var hero: some View {
        ZStack {
            Room().stroke(Color.white.opacity(0.55)).accessibilityHidden(true)
            Button("모드 적용 후 Roblox 실행") { Task { await model.launch() } }.buttonStyle(LineButton(filled: true))
        }
        .frame(height: 230)
        .overlay(Rectangle().stroke(Color.white.opacity(0.55)))
    }

    private func played(_ game: Activity) -> String? {
        guard let joined = game.joined, let left = game.left, joined <= left else { return nil }
        return (joined..<left).formatted(.interval.hour().minute())
    }
}

private struct ModsView: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var makingSky = false
    private static let cursors = ["2006", "2013"]

    var body: some View {
        Page(title: "모드") {
            Panel(note: "다음에 NLS Client로 Roblox를 실행할 때 적용됩니다. 끄면 원본 파일로 되돌립니다.") {
                Row(title: "마우스 커서") {
                    Picker("마우스 커서", selection: Binding(get: cursor, set: setCursor)) {
                        Text("기본값").tag("")
                        ForEach(Self.cursors, id: \.self) { Text("\($0)년").tag($0) }
                    }
                    .fixedSize()
                }
                Row(title: "예전 캐릭터 효과음") { Toggle("예전 캐릭터 효과음", isOn: preset(.characterSounds)) }
                Row(title: "예전 아바타 편집기 배경") { Toggle("예전 아바타 편집기 배경", isOn: preset(.avatarBackground)) }
                Row(title: "사용자 글꼴") {
                    if FileManager.default.fileExists(atPath: font.path) {
                        Button("제거") { model.attempt("글꼴을 제거하지 못했습니다") { try FileManager.default.removeItem(at: font) } }
                    } else {
                        Button("선택…", action: chooseFont)
                    }
                }
            }
            Panel(title: "스카이박스", note: "자체 하늘을 쓰는 게임에서는 보이지 않습니다. 이전 하늘은 휴지통으로 옮깁니다.") {
                Row(title: "사진으로 하늘 만들기", detail: "사진을 고르거나 여기로 끌어다 놓으세요. 사방과 머리 위에 사진이 나옵니다.") {
                    HStack {
                        if !skyFiles.isEmpty { Button("하늘 제거") { model.attempt("하늘을 제거하지 못했습니다") { try trashSky() } } }
                        Button(makingSky ? "만드는 중…" : "사진 선택…", action: choosePhoto)
                    }
                    .disabled(makingSky)
                }
                .contentShape(Rectangle())
                .dropDestination(for: URL.self) { urls, _ in
                    guard !makingSky, let photo = urls.first, photo.isFileURL else { return false }
                    makeSky(from: photo)
                    return true
                }
            }
            Panel(title: "직접 넣은 파일", note: "content, ExtraContent, PlatformContent 폴더를 넣으면 같은 위치의 Roblox 파일을 바꿉니다.") {
                Row(title: "모드 폴더") { Button("열기") { NSWorkspace.shared.open(model.modsFolder) } }
                Row(title: "RIVALS 하늘에도 적용", detail: "모드 폴더의 sky512 파일을 RIVALS에도 씁니다. 계정 제재 위험이 있습니다.") {
                    Toggle("RIVALS 하늘에도 적용", isOn: Binding(get: { model.replacesRivalsSky }, set: { on in
                        model.replacesRivalsSky = on && model.confirm("RIVALS 하늘도 바꿀까요?", "Roblox의 에셋 캐시를 수정합니다. Roblox가 지원하지 않는 방법이라 계정이 제재될 수 있습니다.", button: "켜기")
                    }))
                }
            }
        }
    }

    private var skyFiles: [URL] {
        SkyMaker.faces.map { model.modsFolder.appending(path: "\(SkyMaker.folder)/sky512_\($0).tex") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func trashSky() throws {
        for file in skyFiles { try FileManager.default.trashItem(at: file, resultingItemURL: nil) }
    }

    private func choosePhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url { makeSky(from: url) }
    }

    private func makeSky(from photo: URL) {
        makingSky = true
        Task {
            let textures = await Task.detached { SkyMaker.textures(from: photo) }.value
            makingSky = false
            guard let textures else { return model.alert("사진을 열 수 없습니다", "PNG, JPG, HEIC 같은 사진 파일을 선택하세요.") }
            model.attempt("하늘을 만들지 못했습니다") {
                let folder = model.modsFolder.appending(path: SkyMaker.folder)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try trashSky()
                for (name, data) in textures { try data.write(to: folder.appending(path: name), options: .atomic) }
            }
        }
    }

    private var font: URL { model.modsFolder.appending(path: ModManager.customFont) }

    private func preset(_ preset: ModPreset) -> Binding<Bool> {
        Binding(get: { preset.isEnabled(in: model.modsFolder) }, set: { on in
            model.attempt("모드를 바꾸지 못했습니다") { try preset.setEnabled(on, in: model.modsFolder) }
        })
    }

    private func cursor() -> String {
        Self.cursors.first { ModPreset.cursor($0).isEnabled(in: model.modsFolder) } ?? ""
    }

    private func setCursor(_ year: String) {
        model.attempt("커서를 바꾸지 못했습니다") {
            for old in Self.cursors { try ModPreset.cursor(old).setEnabled(false, in: model.modsFolder) }
            if !year.isEmpty { try ModPreset.cursor(year).setEnabled(true, in: model.modsFolder) }
        }
    }

    private func chooseFont() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.font]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.attempt("글꼴을 추가하지 못했습니다") {
            let data = try Data(contentsOf: url)
            // ttf, otf and ttc headers, same check as on Windows
            guard [[0, 1, 0, 0], Array("OTTO".utf8), Array("ttcf".utf8)].contains(Array(data.prefix(4))) else {
                return model.alert("지원하지 않는 글꼴입니다", "ttf, otf, ttc 파일을 선택하세요.")
            }
            try FileManager.default.createDirectory(at: font.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: font, options: .atomic)
        }
    }
}

private struct FastFlagsView: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var name = ""
    @ViewState private var value = ""
    @ViewState private var search = ""

    var body: some View {
        Page(title: "FastFlags") {
            Panel(note: "Roblox가 허용 목록에 넣은 플래그만 실제로 적용됩니다.") {
                picker("안티앨리어싱 (MSAA)", FastFlags.msaa, ["1", "2", "4"]) { [FastFlags.msaa: $0] }
                picker("그래픽 품질 고정", FastFlags.quality, (1...21).map(String.init)) { [FastFlags.quality: $0] }
                picker("메시 품질", FastFlags.meshLevel, ["0", "1", "2", "3"]) { FastFlags.meshChanges(level: $0.flatMap { Int($0) }) }
            }
            Panel(title: "편집기") {
                HStack {
                    TextField("이름", text: $name, prompt: Text("FFlag 이름").foregroundColor(.dim)).lineField()
                    TextField("값", text: $value, prompt: Text("값").foregroundColor(.dim)).lineField().frame(width: 110)
                    Button("추가", action: add).disabled(!canAdd)
                }
                .onSubmit(add)
                HStack {
                    TextField("검색", text: $search, prompt: Text("검색").foregroundColor(.dim)).lineField()
                    Button("JSON 가져오기…", action: importJSON)
                    Button("모두 삭제") {
                        if model.confirm("FastFlag를 모두 삭제할까요?", "\(model.flags.count)개가 삭제됩니다.", button: "삭제") {
                            model.updateFlags(model.flags.mapValues { _ in nil })
                        }
                    }
                    .disabled(model.flags.isEmpty)
                }
                ForEach(model.flags.keys.filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) }.sorted(), id: \.self) { key in
                    HStack(spacing: 12) {
                        Text(key).textSelection(.enabled)
                        Spacer()
                        Text(model.flags[key] ?? "").foregroundStyle(Color.dim).textSelection(.enabled)
                        Button { (name, value) = (key, model.flags[key] ?? "") } label: { Image(systemName: "pencil").frame(width: 22, height: 22).contentShape(Rectangle()) }
                            .accessibilityLabel("\(key) 편집")
                        Button { model.updateFlags([key: nil]) } label: { Image(systemName: "trash").frame(width: 22, height: 22).contentShape(Rectangle()) }
                            .accessibilityLabel("\(key) 삭제")
                    }
                    .font(.system(size: 12, design: .monospaced))
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var canAdd: Bool {
        ![name, value].contains { $0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    private func add() {
        guard canAdd else { return }
        model.updateFlags([name.trimmingCharacters(in: .whitespaces): value.trimmingCharacters(in: .whitespaces)])
        (name, value) = ("", "")
    }

    private func picker(_ title: String, _ flag: String, _ options: [String], changes: @escaping (String?) -> [String: String?]) -> some View {
        let current = model.flags[flag] ?? ""
        return Row(title: title) {
            Picker(title, selection: Binding(get: { current }, set: { model.updateFlags(changes($0.isEmpty ? nil : $0)) })) {
                Text("기본값").tag("")
                ForEach(options, id: \.self) { Text($0).tag($0) }
                if !current.isEmpty, !options.contains(current) { Text(current).tag(current) }
            }
            .fixedSize()
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.attempt("JSON을 가져오지 못했습니다") {
            model.updateFlags(try FastFlags.parse(Data(contentsOf: url)).mapValues { $0 })
        }
    }
}

private struct GlobalSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var values: [GlobalSettings.Key: String] = [:]
    @ViewState private var locked = false
    private let settings = GlobalSettings(file: Paths.globalSettings)

    var body: some View {
        Page(title: "Roblox 설정") {
            if model.robloxRunning {
                Panel {
                    Row(title: "Roblox가 켜져 있습니다", detail: "Roblox가 종료될 때 이 파일을 덮어쓰므로, 꺼져 있을 때만 바꿀 수 있습니다.") {
                        Button("Roblox 종료") { Task { await model.quitRoblox() } }
                    }
                }
            }
            if values.isEmpty {
                Text("설정 파일이 없습니다. Roblox를 한 번 실행한 뒤 다시 여세요.").foregroundStyle(Color.dim)
            } else {
                Panel {
                    number("최대 프레임", .framerateCap, detail: refreshNote) { $0 < 1 ? "-1" : String(Int($0)) } // 0 breaks Roblox's renderer
                    Row(title: "그래픽 품질") {
                        Picker("그래픽 품질", selection: text(.quality)) {
                            Text("자동").tag("0")
                            ForEach(1...10, id: \.self) { Text("\($0)").tag(String($0)) }
                        }
                        .fixedSize()
                    }
                    number("마우스 감도", .sensitivity) { String(max($0, 0)) }
                    number("UI 배경 투명도 (0–3)", .transparency) { String(min(max($0, 0), 3)) }
                    Row(title: "글자 크기") {
                        Picker("글자 크기", selection: text(.textSize)) {
                            ForEach(1...4, id: \.self) { Text("\($0)").tag(String($0)) }
                        }
                        .fixedSize()
                    }
                    Row(title: "동작 줄이기") {
                        Toggle("동작 줄이기", isOn: Binding(get: { values[.reducedMotion] == "true" }, set: { set(.reducedMotion, String($0)) }))
                    }
                    Row(title: "설정 파일 잠그기", detail: "Roblox가 이 값을 바꾸지 못하게 합니다.") {
                        Toggle("설정 파일 잠그기", isOn: Binding(get: { locked }, set: { on in
                            model.attempt("잠그지 못했습니다") { try settings.setLocked(on) }
                            reload()
                        }))
                    }
                }
                .disabled(model.robloxRunning)
            }
        }
        .onAppear(perform: reload)
        .onChange(of: model.robloxRunning) { _ in reload() }
    }

    private var refreshNote: String? {
        NSScreen.main.map { "지금 화면은 최대 \($0.maximumFramesPerSecond)Hz입니다. 더 높게 넣어도 Roblox가 화면 주사율에 묶일 수 있습니다." }
    }

    private func number(_ title: String, _ key: GlobalSettings.Key, detail: String? = nil, format: @escaping (Double) -> String) -> some View {
        Row(title: title, detail: detail) {
            TextField(title, value: Binding(get: { Double(values[key] ?? "") ?? 0 }, set: { set(key, format($0)) }), format: .number.grouping(.never))
                .lineField().frame(width: 90)
        }
    }

    private func text(_ key: GlobalSettings.Key) -> Binding<String> {
        Binding(get: { values[key] ?? "" }, set: { set(key, $0) })
    }

    private func set(_ key: GlobalSettings.Key, _ value: String) {
        guard value != values[key] else { return }
        model.attempt("설정을 저장하지 못했습니다") { try settings.set(key, value) }
        reload()
    }

    private func reload() {
        values = (try? settings.values([.framerateCap, .quality, .sensitivity, .transparency, .reducedMotion, .textSize])) ?? [:]
        locked = settings.isLocked
    }
}

private struct CleanerView: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var days = 14

    var body: some View {
        Page(title: "정리") {
            Panel(note: model.robloxRunning ? "Roblox를 종료해야 정리할 수 있습니다." : nil) {
                Row(title: "오래된 파일 기준") {
                    Picker("오래된 파일 기준", selection: $days) {
                        ForEach([1, 7, 14, 30, 60], id: \.self) { Text("\($0)일").tag($0) }
                    }
                    .fixedSize()
                }
                Row(title: "Roblox 로그와 캐시") { Button("정리…", action: clean).disabled(model.robloxRunning) }
            }
        }
    }

    private func clean() {
        let files = Cleaner.files(olderThan: days)
        guard !files.isEmpty else { return model.alert("정리할 파일이 없습니다", "\(days)일보다 오래된 파일이 없습니다.") }
        guard model.confirm("파일 \(files.count)개를 삭제할까요?", "되돌릴 수 없습니다.", button: "삭제") else { return }
        let failed = files.filter { (try? FileManager.default.removeItem(at: $0)) == nil }.count
        model.alert("정리했습니다", "\(files.count - failed)개 삭제, \(failed)개 실패")
    }
}
