import SwiftUI

struct DiskVisualizerCommands: Commands {
    let store: DiskVisualizerAppStore

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Open Folder or Volume...") {
                store.chooseRoot()
            }
            .keyboardShortcut("o", modifiers: [.command])

            Button("Reveal in Finder") {
                store.revealSelectedRootInFinder()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(store.selectedRoot == nil)

            Divider()
        }

        CommandMenu("Scan") {
            Button("Start Scan") {
                store.startScanSelectedRoot()
            }
            .keyboardShortcut("r", modifiers: [.command])
            .disabled(!store.canStartScan)

            Button("Cancel Scan") {
                store.cancelScan()
            }
            .keyboardShortcut(".", modifiers: [.command])
            .disabled(!store.canCancelScan)

            Button("Remove Selected Root") {
                store.removeSelectedRoot()
            }
            .keyboardShortcut(.delete)
            .disabled(store.selectedRoot == nil)

            Divider()

            Button("Clear Recent Roots") {
                store.clearRecentRoots()
            }
            .disabled(store.recentRoots.roots.isEmpty)
        }
    }
}
