import AppKit
import SwiftUI

@main
struct NotchIslandApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    // 应用只有顶部面板，无需创建普通文档窗口。
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let island = IslandWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        island.show()
    }
}
