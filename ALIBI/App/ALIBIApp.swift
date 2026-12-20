import GameShell
import SwiftUI
import UIKit

extension GameIdentity {
    static let alibi = GameIdentity(
        name: "ALIBI",
        product: "alibi",
        bundleID: "com.centaur-labs.alibi",
        supportProductID: "alibi.support",
        supportPerks: [
            SupportPerk(systemImage: "house.fill", text: "Every other theme, each with its own houses and cases"),
            SupportPerk(systemImage: "app.badge.fill", text: "Every app icon"),
        ],
        supportNote: "The country house, the ski chalet, the leaderboards and the daily case stay free for everyone."
    )
}

@main
struct ALIBIApp: App {
    @State private var supportStore = SupportStore()

    init() {
        GameIdentity.install(.alibi)
        RatingPrompt.shared.noteLaunch()
        UserFacingError.handler = { RatingPrompt.shared.recordError() }
        GameLook.install(.alibi)
        GameAudio.shared.configureSession()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(supportStore)
                .task {
                    if !ProcessInfo.processInfo.arguments.contains("-ALIBIScreenshotMode"),
                       ESTTelemetry.enabled {
                        TelemetryCoordinator.shared.start()
                    }
                    await supportStore.start()
                }
        }
    }
}

/// Title and game, with settings, leaderboards and the tutorial over them.
/// The tutorial opens by itself on the first launch.
struct RootView: View {
    enum Screen: Equatable {
        case title
        case game(AlibiLevel)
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
        ProcessInfo.processInfo.arguments.contains("-ALIBIScreenshotMode")
    }

    private var inGame: Bool {
        if case .game = screen { return true }
        return false
    }

    var body: some View {
        ZStack {
            switch screen {
            case .title:
                AlibiTitleView(
                    onPlay: { screen = .game($0) },
                    onLeaderboards: { showLeaderboards = true },
                    onSettings: { showSettings = true },
                    onHowToPlay: { showTutorial = true }
                )
                .transition(.opacity)
            case .game(let level):
                AlibiGameView(level: level, onExit: { screen = .title }, onNext: { screen = .game($0) })
                    .id(level.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: screen)
        .preferredColorScheme(appearance.preferredColorScheme)
        .environment(\.estReduceMotion, appearance.reduceMotion.resolved(using: systemReduceMotion))
        .environment(\.estHighContrast, appearance.highContrast.resolved(using: systemColorSchemeContrast == .increased))
        .environment(\.estColorBlindAssist, appearance.colorBlindAssist.resolved(using: systemColorDifferentiation))
        .statusBarHidden(inGame && immersiveGameMode && !isScreenshotMode)
        .sheet(isPresented: $showSettings) { AlibiSettingsView() }
        .sheet(isPresented: $showLeaderboards) { AlibiLeaderboardView() }
        .fullScreenCover(isPresented: $showTutorial) {
            AlibiTutorialView {
                hasSeenTutorial = true
                AlibiEvent.tutorialViewed.record()
                showTutorial = false
            }
            .interactiveDismissDisabled()
        }
        .onAppear {
            ESTTelemetry.migrateConsentIfNeeded()
            updateGameCenterAccessPoint()
            updateIdleTimer()
            if !isScreenshotMode {
                GameCenterManager.shared.authenticate()
            }
            if !isScreenshotMode && !hasSeenTutorial {
                showTutorial = true
            }
        }
        .onChange(of: screen) { _, _ in updateGameCenterAccessPoint(); updateIdleTimer() }
        .onChange(of: showSettings) { _, _ in updateGameCenterAccessPoint() }
        .onChange(of: keepScreenAwake) { _, _ in updateIdleTimer() }
        .onChange(of: scenePhase) { _, _ in updateIdleTimer() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func updateGameCenterAccessPoint() {
        GameCenterManager.shared.setAccessPointVisible(false)
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = keepScreenAwake && scenePhase == .active && inGame
    }
}
