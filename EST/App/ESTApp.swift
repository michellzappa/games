import GameShell
import GridKit
import SwiftUI
import UIKit

@main
struct ESTApp: App {
    @State private var supportStore = SupportStore()

    init() {
        GameIdentity.install(.est)
        RatingPrompt.shared.noteLaunch()
        UserFacingError.handler = { RatingPrompt.shared.recordError() }
        GameAudio.shared.configureSession()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(supportStore)
                .task {
                    if !ProcessInfo.processInfo.arguments.contains("-ESTScreenshotMode"),
                       ESTTelemetry.enabled {
                        TelemetryCoordinator.shared.start()
                    }
                    AppIconManager.update(for: Appearance.shared.theme)
                    await supportStore.start()
                }
        }
    }
}

struct RootView: View {
    enum Screen: Equatable {
        case title
        case solo(GameEngine.Variant)
        case resumeSolo(GameEngine.Variant)
        case daily
        case party(Int)
        case networkParty
    }

    @State private var screen: Screen = .title
    @State private var showMatchmaker = false
    @State private var showNearby = false
    @State private var showLeaderboards = false
    @State private var showSettings = false
    @State private var networkSession: NetworkPartySession?
    /// The window size, for the matchmaking player cap. TitleView reads the
    /// same size for its four-player buttons, so the two always agree.
    @State private var windowSize: CGSize = .zero
    /// First launch opens the tutorial over the title screen. Set once the
    /// learner finishes or skips it; the rules sheet replays it on demand.
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false
    /// Games can use the full screen by hiding system game chrome. This is
    /// intentionally app-wide so every game mode feels the same.
    @AppStorage("immersiveGameMode") private var immersiveGameMode = true
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @State private var showTutorial = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemColorDifferentiation
    @Environment(\.colorSchemeContrast) private var systemColorSchemeContrast

    /// The marketing screenshot test needs a clean title screen on every run.
    /// This launch argument is only consumed by UI-test launches; normal users
    /// still get the first-launch tutorial.
    private var isScreenshotMode: Bool {
        ProcessInfo.processInfo.arguments.contains("-ESTScreenshotMode")
    }

    private var isGameScreen: Bool {
        switch screen {
        case .title: false
        case .solo, .resumeSolo, .daily, .party, .networkParty: true
        }
    }

    private var shouldHideGameChrome: Bool {
        isGameScreen && immersiveGameMode
    }

    private var effectiveReduceMotion: Bool {
        Appearance.shared.reduceMotion.resolved(using: systemReduceMotion)
    }

    private var effectiveHighContrast: Bool {
        Appearance.shared.highContrast.resolved(using: systemColorSchemeContrast == .increased)
    }

    private var effectiveColorBlindAssist: Bool {
        Appearance.shared.colorBlindAssist.resolved(using: systemColorDifferentiation)
    }

    var body: some View {
        ZStack {
            switch screen {
            case .title:
                TitleView(
                    onSolo: { screen = .solo(.full) },
                    onQuickSolo: { screen = .solo(.quick) },
                    onDaily: { screen = .daily },
                    onParty: { screen = .party($0) },
                    onOnlineParty: { showMatchmaker = true },
                    onNearbyParty: { showNearby = true },
                    onLeaderboards: { showLeaderboards = true },
                    onResumeSolo: { screen = .resumeSolo($0) },
                    showSettings: $showSettings
                )
                .transition(.opacity)
            case .solo(let variant):
                SoloGameView(variant: variant, onExit: { screen = .title })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .resumeSolo(let variant):
                SoloGameView(
                    variant: variant,
                    resumesSavedRun: true,
                    onExit: { screen = .title }
                )
                .transition(.move(edge: .trailing).combined(with: .opacity))
            case .daily:
                SoloGameView(isDaily: true, onExit: { screen = .title })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .party(let count):
                PartyGameView(playerCount: count, onExit: { screen = .title })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .networkParty:
                if let networkSession {
                    NetworkPartyGameView(session: networkSession) {
                        self.networkSession = nil
                        screen = .title
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        // Keep the system status-bar region part of the selected app surface.
        // The child screens all use this same color, so there is no white
        // strip above the title or game board.
        .background(Appearance.shared.gameBackground.ignoresSafeArea())
        .onGeometryChange(for: CGSize.self) { $0.size } action: { windowSize = $0 }
        .animation(.spring(duration: 0.4), value: screen)
        .environment(\.estReduceMotion, effectiveReduceMotion)
        .environment(\.estHighContrast, effectiveHighContrast)
        .environment(\.estColorBlindAssist, effectiveColorBlindAssist)
        .contrast(effectiveHighContrast ? 1.1 : 1)
        .transaction { transaction in
            if effectiveReduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        // Follows the device unless the player picks Light or Dark in
        // Settings. Themes never force a mode.
        .preferredColorScheme(Appearance.shared.preferredColorScheme)
        .statusBarHidden(shouldHideGameChrome)
        .sheet(isPresented: $showMatchmaker) {
            MatchmakerView(
                configuration: MatchmakerConfiguration(
                    minimumPlayers: PartySession.minimumPlayerCount,
                    maximumPlayers: PartySession.matchmakingMaximumPlayerCount(in: windowSize)
                ),
                onMatch: { match in
                    showMatchmaker = false
                    networkSession = NetworkPartySession(transport: GameCenterTransport(match: match))
                    screen = .networkParty
                },
                onDismiss: { showMatchmaker = false }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showNearby) {
            NearbyLobbyView(
                maximumPlayers: PartySession.matchmakingMaximumPlayerCount(in: windowSize),
                onStart: { party in
                    showNearby = false
                    networkSession = NetworkPartySession(transport: party)
                    screen = .networkParty
                },
                onCancel: { showNearby = false }
            )
            .interactiveDismissDisabled()
        }
        .sheet(isPresented: $showLeaderboards) {
            ESTLeaderboardView()
        }
        .fullScreenCover(isPresented: $showTutorial) {
            TutorialView {
                hasSeenTutorial = true
                ESTTelemetry.record(.tutorialViewed)
                showTutorial = false
            }
            .interactiveDismissDisabled()
        }
        .onAppear {
            ESTTelemetry.migrateConsentIfNeeded()
            updateIdleTimer()
            if !isScreenshotMode {
                GameCenterManager.shared.authenticate()
            }
            if !isScreenshotMode && !hasSeenTutorial {
                showTutorial = true
            }
        }
        .onChange(of: screen) { _, _ in
            updateIdleTimer()
        }
        .onChange(of: showNearby) { _, _ in
            updateIdleTimer()
        }
        .onChange(of: keepScreenAwake) { _, _ in
            updateIdleTimer()
        }
        .onChange(of: scenePhase) { _, _ in
            updateIdleTimer()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    @MainActor
    private func updateIdleTimer() {
        // A locked screen sends the app to the background, and the system
        // then drops every MultipeerConnectivity and Game Center link. A
        // multi-device game and its lobby always keep the screen on.
        let playsWithOthers = screen == .networkParty || showNearby
        UIApplication.shared.isIdleTimerDisabled = (keepScreenAwake || playsWithOthers) && scenePhase == .active
    }
}
