import SwiftUI

struct ContentView: View {
    var loadState: DiskVisualizationLoadState
    var refreshAction: (() -> Void)?
    var revealPathAction: ((String) -> Void)?

    @State private var filters = DiskVisualizationFilters()
    @State private var selection: DiskVisualizationSelection = .overview
    @State private var selectedFolderID: FolderNode.ID?
    @State private var isInspectorVisible = true

    init(
        loadState: DiskVisualizationLoadState = .loaded(.preview),
        refreshAction: (() -> Void)? = nil,
        revealPathAction: ((String) -> Void)? = nil
    ) {
        self.loadState = loadState
        self.refreshAction = refreshAction
        self.revealPathAction = revealPathAction
    }

    var body: some View {
        content
        .navigationTitle("DiskVisualizer")
        .toolbar {
            ToolbarItemGroup {
                Button {
                    isInspectorVisible.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }

                Button {
                    refreshAction?()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(refreshAction == nil)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch loadState {
        case .loaded(let snapshot):
            GeometryReader { proxy in
                let showFolderSidebar = proxy.size.width >= 980

                HSplitView {
                    if showFolderSidebar {
                        DiskSidebarView(
                            snapshot: snapshot,
                            selectedFolderID: $selectedFolderID,
                            selection: $selection
                        )
                        .frame(minWidth: 210, idealWidth: 240, maxWidth: 300)
                    }

                    DiskWorkspaceView(
                        snapshot: snapshot,
                        filters: $filters,
                        selection: $selection,
                        selectedFolderID: $selectedFolderID,
                        isInspectorVisible: $isInspectorVisible,
                        allowInspector: proxy.size.width >= 860,
                        revealPathAction: revealPathAction
                    )
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        case .loading:
            DiskLoadingStateView(message: loadState.loadingMessage ?? "Scanning disk...")
        case .idle:
            DiskEmptyStateView(state: .noScan)
        case .empty(let state):
            DiskEmptyStateView(state: state)
        case .failed(let error):
            DiskErrorStateView(error: error)
        }
    }
}

private struct DiskWorkspaceView: View {
    var snapshot: DiskVisualizationSnapshot
    @Binding var filters: DiskVisualizationFilters
    @Binding var selection: DiskVisualizationSelection
    @Binding var selectedFolderID: FolderNode.ID?
    @Binding var isInspectorVisible: Bool
    var allowInspector: Bool
    var revealPathAction: ((String) -> Void)?

    private var selectedFolder: FolderNode {
        if let selectedFolderID, let folder = snapshot.root.folder(withID: selectedFolderID) {
            return folder
        }

        return snapshot.folder(for: selection)
    }

    var body: some View {
        GeometryReader { proxy in
            let showInspector = isInspectorVisible && allowInspector && proxy.size.width >= 860

            Group {
                if showInspector {
                    HSplitView {
                        mainContent
                            .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)

                        DiskInspectorView(
                            snapshot: snapshot,
                            selection: selection,
                            revealPathAction: revealPathAction
                        )
                        .frame(minWidth: 250, idealWidth: 300, maxWidth: min(360, proxy.size.width * 0.36))
                    }
                } else {
                    mainContent
                }
            }
        }
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            DiskSearchFilterBar(filters: $filters)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    DiskBreadcrumbBar(
                        root: snapshot.root,
                        selectedFolderID: selectedFolder.id,
                        selectedFolderIDBinding: $selectedFolderID,
                        selection: $selection
                    )

                    DiskOverviewDashboardView(
                        snapshot: snapshot,
                        selectedFolder: selectedFolder,
                        filters: filters,
                        selection: $selection,
                        selectedFolderID: $selectedFolderID
                    )
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

#Preview {
    ContentView()
}

private extension DiskVisualizationLoadState {
    var loadingMessage: String? {
        if case .loading(let message) = self {
            return message
        }
        return nil
    }
}
