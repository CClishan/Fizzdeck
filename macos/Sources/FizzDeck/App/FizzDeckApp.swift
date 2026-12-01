import AppKit
import SwiftUI
import UserNotifications

@main
struct FizzDeckApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(FizzLanguage.key) private var language: FizzLanguage = .system
    @AppStorage(AppearancePreferences.key) private var appearance: AppAppearance = .system
    @AppStorage(SidebarLayout.collapsedKey) private var sidebarCollapsed = false
    @AppStorage(SummaryPreferences.enabledKey) private var aiSummariesEnabled = false
    @FocusedBinding(\.fizzProjectTab) private var projectTab
    @State private var store = RepositoryStore()
    @State private var actions = ProjectActions()
    @State private var updateRequest = 0

    var body: some Scene {
        WindowGroup("FizzDeck", id: "main") {
            ContentView()
                .fizzInterfaceStyle()
                .environment(store)
                .environment(actions)
                .preferredColorScheme(appearance.colorScheme)
                .environment(\.locale, FizzL10n.locale)
                .onChange(of: language, initial: true) { _, choice in FizzL10n.use(choice) }
                .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
                    FizzL10n.use(language)
                }
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                .frame(minWidth: 1000, minHeight: 660)
                .background(WindowFrameGuard())
                .task {
                    ShortcutProjectData.liveStore = store
                    store.attachProjectActions(actions)
                    await store.prepare()
                }
                .onChange(of: agentSummaryState) { _, _ in store.agentContext.schedule(store) }
        }
        .handlesExternalEvents(matching: ["*"])
        .defaultSize(width: 1320, height: 860)
        .commands {
            CommandGroup(replacing: .sidebar) {
                Button(sidebarCollapsed ? FizzL10n.text("显示侧栏", "Show Sidebar") : FizzL10n.text("隐藏侧栏", "Hide Sidebar")) {
                    sidebarCollapsed.toggle()
                }
                .keyboardShortcut("s", modifiers: [.command, .control])
            }

            CommandGroup(after: .newItem) {
                Button(store.isCommandPalettePresented ? FizzL10n.text("关闭快速打开", "Close Quick Open") : FizzL10n.text("快速打开…", "Quick Open…")) {
                    store.toggleCommandPalette()
                }
                .keyboardShortcut("k", modifiers: [.command])
                .disabled(store.isFirstRunPresented)

                Divider()

                ForEach(AppDestination.workspaceCommands, id: \.key) { command in
                    Button(command.title) { store.openWorkspace(command.destination) }
                        .keyboardShortcut(KeyEquivalent(command.key), modifiers: .command)
                }

                Button(FizzL10n.text("返回工作台", "Back to Workbench")) {
                    store.openDashboard()
                }
                .keyboardShortcut("0", modifiers: [.command])

                Button(FizzL10n.text("上一个项目页签", "Previous Project Tab")) {
                    projectTab = projectTab?.adjacent(forward: false)
                }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                .disabled(projectTab == nil)

                Button(FizzL10n.text("下一个项目页签", "Next Project Tab")) {
                    projectTab = projectTab?.adjacent(forward: true)
                }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                .disabled(projectTab == nil)

                Button(FizzL10n.text("重新扫描", "Scan Again")) {
                    Task { await store.scan() }
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(store.isFirstRunPresented)
                Button(FizzL10n.text("在终端中打开", "Open in Terminal")) {
                    if let project = store.selectedProject {
                        SystemActions.openTerminal(project.path)
                    }
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(store.selectedProject == nil)
            }
        }

        Settings {
            AppSettingsView(updateRequest: updateRequest)
                .environment(store)
                .environment(\.locale, FizzL10n.locale)
                .fizzInterfaceStyle()
        }
        .defaultSize(width: 720, height: 500)

        MenuBarExtra {
            MenuBarMenu(store: store, actions: actions) { updateRequest &+= 1 }
                .fizzInterfaceStyle()
                .preferredColorScheme(appearance.colorScheme)
                .environment(\.locale, FizzL10n.locale)
        } label: {
            MenuBarLabel(store: store, actions: actions)
        }
        .menuBarExtraStyle(.window)
    }

    private var agentSummaryState: [String: SessionAISummary]? {
        guard !store.agentContext.sharedProjects.isEmpty, aiSummariesEnabled else { return nil }
        return SummaryEngine.shared.sessionSummaries
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppearancePreferences.applyStoredAppearance()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let request = AppRouting.projectRequest(from: userInfo)
        Task { @MainActor in
            if let request {
                AppRouting.openProject(path: request.path, tab: request.tab)
            } else {
                AppRouting.presentMainWindow()
            }
        }
        completionHandler()
    }
}
