import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        Task { for url in urls { await AppModel.shared.launch(url) } }
    }

    // stays in the menu bar to track the current server
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct NLSClientApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @ObservedObject private var model = AppModel.shared

    var body: some Scene {
        Window("NLS Client", id: "main") {
            MainView().environmentObject(model)
        }
        .handlesExternalEvents(matching: []) // links go to AppDelegate, not to a new window
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 860, height: 620)

        MenuBarExtra("NLS Client", systemImage: "cube.transparent") {
            MenuBarView().environmentObject(model)
        }
    }
}

if CommandLine.arguments.contains("--self-test") {
    try selfTest()
} else {
    NLSClientApp.main()
}
