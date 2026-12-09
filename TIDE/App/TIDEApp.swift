import GameShell
import SwiftUI
import UIKit

@main
struct TIDEApp: App {
    @State private var supportStore = SupportStore()

    init() {
        GameIdentity.install(.tide)
        GameLook.install(.tide)
        GameAudio.shared.configureSession()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(supportStore)
                .task {
                    if !ProcessInfo.processInfo.arguments.contains("-TIDEScreenshotMode"),
                       ESTTelemetry.enabled {
                        TelemetryCoordinator.shared.start()
                    }
                    await supportStore.start()
                }
        }
    }
}

struct RootView: View {
    enum Screen: Equatable {
        case title
        case game(TideLevel)
    }

    @State private var screen: Screen = .title
    @State private var showLeaderboards = false
    @State private var showSettings = false
    @State private var showTutorial = false
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false
    @AppStorage("immersiveGameMode") private var immersiveGameMode = true
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @Bindable private var appearance = Appearance.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemColorDifferentiation
    @Environment(\.colorSchemeContrast) private var systemColorSchemeContrast

    private var isScreenshotMode: Bool {
        ProcessInfo.processInfo.arguments.contains("-TIDEScreenshotMode")
    }

    private var inGame: Bool {
        if case .game = screen { return true }
        return false
    }

    var body: some View {
        ZStack {
            switch screen {
            case .title:
                TIDETitleView(
                    onPlay: { level in screen = .game(level) },
                    onLeaderboards: { showLeaderboards = true },
                    onSettings: { showSettings = true },
                    onHowToPlay: { showTutorial = true }
                )
                .transition(.opacity)
            case .game(let level):
                TideGameView(level: level, onExit: { screen = .title }, onAgain: { screen = .game(again(level)) })
                    .id(level)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: screen)
        .preferredColorScheme(appearance.preferredColorScheme)
        .environment(\.estReduceMotion, appearance.reduceMotion.resolved(using: systemReduceMotion))
        .environment(\.estHighContrast, appearance.highContrast.resolved(using: systemColorSchemeContrast == .increased))
        .environment(\.estColorBlindAssist, appearance.colorBlindAssist.resolved(using: systemColorDifferentiation))
        .statusBarHidden(inGame && immersiveGameMode)
        .sheet(isPresented: $showSettings) { TIDESettingsView() }
        .sheet(isPresented: $showLeaderboards) { TIDELeaderboardView() }
        .fullScreenCover(isPresented: $showTutorial) {
            TideTutorialView {
                hasSeenTutorial = true
                TIDEEvent.tutorialViewed.record()
                showTutorial = false
            }
            .interactiveDismissDisabled()
        }
        .onAppear {
            ESTTelemetry.migrateConsentIfNeeded()
            GameCenterManager.shared.setAccessPointVisible(false)
            updateIdleTimer()
            if !isScreenshotMode {
                GameCenterManager.shared.authenticate()
            }
            if !isScreenshotMode && !hasSeenTutorial {
                showTutorial = true
            }
        }
        .onChange(of: keepScreenAwake) { _, _ in updateIdleTimer() }
        .onChange(of: scenePhase) { _, _ in updateIdleTimer() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    /// A new pool on the same shore; the same pool for the daily.
    private func again(_ level: TideLevel) -> TideLevel {
        if case .random = level.kind { return .random(level.shore) }
        return level
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = keepScreenAwake && scenePhase == .active && inGame
    }
}
