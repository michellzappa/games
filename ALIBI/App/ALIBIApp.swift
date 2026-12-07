import GameShell
import SwiftUI

extension GameIdentity {
    static let alibi = GameIdentity(
        name: "ALIBI",
        product: "alibi",
        bundleID: "com.centaur-labs.alibi",
        supportProductID: "alibi.support"
    )
}

@main
struct ALIBIApp: App {
    init() {
        GameIdentity.install(.alibi)
        GameLook.install(.alibi)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Title and game. Settings, leaderboards, telemetry and the tutorial join
/// in later phases (docs/alibi.md, section 10).
struct RootView: View {
    enum Screen: Equatable {
        case title
        case game(AlibiLevel)
    }

    @State private var screen: Screen = .title
    @Bindable private var appearance = Appearance.shared
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var body: some View {
        ZStack {
            switch screen {
            case .title:
                AlibiTitleView(onPlay: { screen = .game($0) })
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
    }
}
