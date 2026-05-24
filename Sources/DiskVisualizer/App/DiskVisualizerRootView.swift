import DiskVisualizerCore
import SwiftUI

struct DiskVisualizerRootView: View {
    @Bindable var store: DiskVisualizerAppStore
    @SceneStorage("DiskVisualizer.selectedRootID") private var selectedRootIDValue: String?

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    store.chooseRoot()
                } label: {
                    Label("Open Folder or Volume", systemImage: "folder.badge.plus")
                }
                .help("Open Folder or Volume")

                if store.canCancelScan {
                    Button {
                        store.cancelScan()
                    } label: {
                        Label("Cancel Scan", systemImage: "stop.fill")
                    }
                    .help("Cancel Scan")
                } else {
                    Button {
                        store.startScanSelectedRoot()
                    } label: {
                        Label("Start Scan", systemImage: "play.fill")
                    }
                    .help("Start Scan")
                    .disabled(!store.canStartScan)
                }

                Button {
                    store.revealSelectedRootInFinder()
                } label: {
                    Label("Reveal in Finder", systemImage: "arrow.up.forward.square")
                }
                .help("Reveal in Finder")
                .disabled(store.selectedRoot == nil)
            }
        }
        .alert(item: $store.presentedError) { error in
            Alert(
                title: Text(error.title),
                message: Text(error.message),
                dismissButton: .default(Text("OK"))
            )
        }
        .onAppear {
            restoreSceneSelection()
        }
        .onChange(of: store.selectedRootID) { _, newValue in
            selectedRootIDValue = newValue?.uuidString
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            if store.recentRoots.roots.isEmpty {
                ContentUnavailableView {
                    Label("No Recent Roots", systemImage: "externaldrive.badge.plus")
                } description: {
                    Text("Open a folder or mounted volume to begin.")
                } actions: {
                    Button("Open Folder or Volume...") {
                        store.chooseRoot()
                    }
                    .keyboardShortcut("o", modifiers: [.command])
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $store.selectedRootID) {
                    Section("Recent Roots") {
                        ForEach(store.recentRoots.roots) { root in
                            RootSidebarRow(root: root)
                                .tag(root.id)
                                .contextMenu {
                                    Button("Reveal in Finder") {
                                        store.revealRootInFinder(root)
                                    }

                                    Button("Remove from Recents") {
                                        store.removeRoot(root)
                                    }
                                }
                        }
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .navigationTitle("Roots")
    }

    @ViewBuilder
    private var detail: some View {
        if let root = store.selectedRoot {
            RootWorkspaceView(store: store, root: root)
        } else {
            ContentUnavailableView {
                Label("Select a Root", systemImage: "externaldrive")
            } description: {
                Text("Choose a folder or volume from the sidebar, or open a new one.")
            } actions: {
                Button("Open Folder or Volume...") {
                    store.chooseRoot()
                }
            }
        }
    }

    private func restoreSceneSelection() {
        guard store.selectedRootID == nil else {
            return
        }

        if
            let selectedRootIDValue,
            let selectedRootID = UUID(uuidString: selectedRootIDValue),
            store.recentRoots.roots.contains(where: { $0.id == selectedRootID })
        {
            store.selectedRootID = selectedRootID
        } else {
            store.selectedRootID = store.recentRoots.roots.first?.id
        }
    }
}

private struct RootSidebarRow: View {
    let root: RootRecord

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "externaldrive")
                .foregroundStyle(.secondary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 2) {
                Text(root.displayName)
                    .lineLimit(1)

                Text(root.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct RootWorkspaceView: View {
    @Bindable var store: DiskVisualizerAppStore
    let root: RootRecord

    var body: some View {
        VStack(spacing: 0) {
            RootStatusHeader(
                root: root,
                scanPhase: store.scanPhase,
                scanProgress: store.scanProgress,
                canStartScan: store.canStartScan,
                canCancelScan: store.canCancelScan
            ) {
                store.startScanSelectedRoot()
            } cancelAction: {
                store.cancelScan()
            } revealAction: {
                store.revealSelectedRootInFinder()
            }

            Divider()

            ContentView(
                loadState: store.visualizationLoadState,
                refreshAction: store.canStartScan ? {
                    store.startScanSelectedRoot()
                } : nil,
                revealPathAction: { path in
                    store.revealPathInFinder(path)
                }
            )
        }
        .navigationTitle(root.displayName)
    }
}

private struct RootStatusHeader: View {
    let root: RootRecord
    let scanPhase: ScanPhase
    let scanProgress: ScanProgress?
    let canStartScan: Bool
    let canCancelScan: Bool
    let scanAction: () -> Void
    let cancelAction: () -> Void
    let revealAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "externaldrive.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 4) {
                    Text(root.displayName)
                        .font(.headline)
                        .lineLimit(1)
                    Text(root.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }

                Spacer()

                if canCancelScan {
                    Button {
                        cancelAction()
                    } label: {
                        Label("Cancel", systemImage: "stop.fill")
                    }
                } else {
                    Button {
                        scanAction()
                    } label: {
                        Label("Scan", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canStartScan)
                }

                Button {
                    revealAction()
                } label: {
                    Label("Reveal", systemImage: "arrow.up.forward.square")
                }
            }

            HStack(spacing: 12) {
                Label(scanPhase.message, systemImage: scanPhase.systemImage)
                    .foregroundStyle(scanPhase.isFailure ? .orange : .secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if scanPhase.isBusy {
                    ProgressView()
                        .controlSize(.small)
                    if let scanProgress {
                        Text("\(scanProgress.scannedItemCount.formatted()) items")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if let latest = root.scanHistory.first {
                    Text("Last: \(latest.finishedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.callout)

            if root.bookmarkIsStale {
                Label("The saved permission bookmark is stale. Reopen this root if access fails.", systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
