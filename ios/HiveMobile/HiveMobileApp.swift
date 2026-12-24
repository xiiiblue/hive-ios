import SwiftUI

@main
struct HiveMobileApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var connections = Connections()

    var body: some Scene {
        WindowGroup { HomeView(connections: connections) }
    }
}

private enum HomeSheet: Identifiable {
    case switcher
    case editor(Environment?)
    case export(ExportedFile)

    var id: String {
        switch self {
        case .switcher: return "switcher"
        case .editor(let entry): return "editor-" + (entry?.id.uuidString ?? "new")
        case .export(let file): return file.url.absoluteString
        }
    }
}

private struct HomeView: View {
    @ObservedObject var connections: Connections
    @EnvironmentObject private var shortcuts: EnvironmentShortcutScene
    @State private var managing = false
    @State private var sheet: HomeSheet?
    @State private var removing: Environment?
    @State private var connectionError: String?
    @State private var downloadError: String?
    @State private var retry = UUID()
    @State private var pageColor: UIColor?
    @State private var pendingExports: [ExportedFile] = []

    private var showingManagement: Bool { managing || connections.active == nil }
    private var workbenchColorScheme: ColorScheme? {
        guard !showingManagement && connectionError == nil, let color = pageColor else { return nil }
        return Workbench.isDarkColor(color) ? .dark : .light
    }

    var body: some View {
        ZStack {
            if let entry = connections.active {
                Workbench(entry: entry, status: $connectionError, pageColor: $pageColor,
                          webViewCreated: connections.webViewCreated) { file in
                    pendingExports.append(file)
                    presentPendingSheet()
                } reportDownloadError: { message in
                    downloadError = message
                }
                // 网页上下双向铺满全面屏（顶到灵动岛与底部手势区），键盘仍由系统避让。
                .ignoresSafeArea(.container, edges: [.top, .bottom])
                .id(entry.id.uuidString + retry.uuidString)
                .allowsHitTesting(!showingManagement && connectionError == nil)
                .accessibilityHidden(showingManagement || connectionError != nil)
            }
            if showingManagement {
                EnvironmentManagementView(
                    entries: connections.entries,
                    currentID: connections.activeId,
                    close: connections.active == nil ? nil : { managing = false },
                    open: select,
                    add: { sheet = .editor(nil) },
                    edit: { sheet = .editor($0) },
                    remove: { removing = $0 }
                )
            } else if let connectionError {
                ConnectionFailureView(message: connectionError, retry: {
                    self.connectionError = nil
                    retry = UUID()
                }, switchEnvironment: {
                    sheet = .switcher
                })
            }
        }
        // 状态栏背景与文字深浅色实时跟随工作台主题。
        .background {
            if !showingManagement && connectionError == nil {
                Color(uiColor: pageColor ?? Workbench.canvas).ignoresSafeArea(.container)
            }
        }
        .preferredColorScheme(workbenchColorScheme)
        .onChange(of: shortcuts.switchRequested, initial: true) { _, _ in presentPendingSheet() }
        .sheet(item: $sheet, onDismiss: presentPendingSheet) { panel in
            switch panel {
            case .switcher:
                EnvironmentSwitcher(
                    entries: connections.entries,
                    currentID: connections.activeId,
                    open: { entry in select(entry); sheet = nil },
                    manage: { managing = true; sheet = nil }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            case .editor(let entry):
                ConnectionEditor(old: entry, cancel: { sheet = nil }) { name, address in
                    let previousID = connections.activeId
                    let saved = try connections.put(entry, name: name, address: address)
                    if saved.id != previousID {
                        connectionError = nil
                    } else if connectionError != nil {
                        connectionError = nil
                        retry = UUID()
                    }
                    managing = false
                    sheet = nil
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            case .export(let file):
                ExportPicker(file: file) { sheet = nil }
            }
        }
        .alert(
            "移除\(removing?.name ?? "环境")？",
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            presenting: removing
        ) { entry in
            Button("移除", role: .destructive) {
                if connections.activeId == entry.id { connectionError = nil }
                connections.remove(entry)
                removing = nil
            }
            Button("取消", role: .cancel) { removing = nil }
        } message: { _ in
            Text("这会移除该环境在这台设备上的登录状态。")
        }
        .alert(
            downloadError ?? "文件下载失败",
            isPresented: Binding(get: { downloadError != nil }, set: { if !$0 { downloadError = nil } })
        ) {
            Button("好", role: .cancel) { downloadError = nil }
        }
    }

    private func select(_ entry: Environment) {
        if connections.activeId != entry.id { connectionError = nil }
        connections.choose(entry)
        managing = false
    }

    private func presentPendingSheet() {
        guard sheet == nil else { return }
        if !pendingExports.isEmpty {
            sheet = .export(pendingExports.removeFirst())
        } else if shortcuts.switchRequested {
            shortcuts.switchRequested = false
            if showingManagement { managing = true }
            else { sheet = .switcher }
        }
    }
}
