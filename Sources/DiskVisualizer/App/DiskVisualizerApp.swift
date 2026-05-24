import AppKit
import SwiftUI

@main
struct DiskVisualizerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = DiskVisualizerAppStore()

    var body: some Scene {
        WindowGroup("DiskVisualizer") {
            DiskVisualizerRootView(store: store)
                .frame(minWidth: 680, minHeight: 520)
        }
        .commands {
            DiskVisualizerCommands(store: store)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
