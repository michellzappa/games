import StoreKit
import SwiftUI
import UIKit

/// The Centaur Labs games in the App Store, for the "More games" section of
/// every game's Settings. A game appears here only once it is live in the
/// App Store; the running game leaves itself out. The same list is the
/// Games group on centaur-labs.io (michellzappa/blog, lib/apps.ts): change both.
public struct CatalogGame: Identifiable, Sendable {
    /// `GameIdentity.product` of the game.
    public let product: String
    public let name: String
    /// One short line, the App Store subtitle.
    public let tagline: String
    /// The App Store app ID.
    public let appStoreID: Int

    public var id: String { product }

    /// A 120 px copy of the game's icon, `Resources/more-games-<product>.png`.
    var icon: UIImage? { UIImage(named: "more-games-\(product)", in: .module, compatibleWith: nil) }

    public static let all: [CatalogGame] = [
        CatalogGame(product: "est", name: "EST", tagline: "A pattern puzzle, solo or duel", appStoreID: 6806817604),
        CatalogGame(product: "alibi", name: "ALIBI", tagline: "Daily whodunit logic grid", appStoreID: 6844567834),
    ]

    /// Every game but the one running.
    public static var others: [CatalogGame] { all.filter { $0.product != GameIdentity.current.product } }

    /// The other game a result screen suggests: one per UTC day, in turn,
    /// so a player who finishes several games in a day sees the same one.
    public static var suggestion: CatalogGame? {
        let games = others
        guard !games.isEmpty else { return nil }
        let day = Int(Date().timeIntervalSince1970 / 86_400)
        return games[day % games.count]
    }

    /// Counts a tap that opened this game's App Store page. The running
    /// game sends the count, so the Worker sees which game sent the player.
    func recordOpened() {
        ESTTelemetry.record(key: "more_games_\(product)_opened")
    }
}

/// The other games advertise each other: a result screen shows one with
/// this button, below its own buttons. A tap opens the App Store page over
/// the app. Nothing shows while no other game is live.
public struct MoreGamesButton: View {
    @State private var showing: CatalogGame?

    public init() {}

    public var body: some View {
        if let game = CatalogGame.suggestion {
            Button {
                game.recordOpened()
                showing = game
            } label: {
                HStack(spacing: 8) {
                    if let icon = game.icon {
                        Image(uiImage: icon)
                            .resizable()
                            .frame(width: 22, height: 22)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    Text("Try \(game.name)")
                }
            }
            .buttonStyle(.game(.quiet))
            .accessibilityLabel("Try \(game.name), \(game.tagline)")
            .onAppear { ESTTelemetry.record(key: "more_games_shown") }
            .sheet(item: $showing) { game in
                StoreProductView(appStoreID: game.appStoreID) { showing = nil }
                    .ignoresSafeArea()
            }
        }
    }
}

/// The Settings section: one row per other game. A tap opens the game's
/// App Store page over the app, so the player stays in the game.
struct MoreGamesSection: View {
    @State private var showing: CatalogGame?

    var body: some View {
        let games = CatalogGame.others
        if !games.isEmpty {
            Section("More games") {
                ForEach(games) { game in
                    Button {
                        game.recordOpened()
                        showing = game
                    } label: {
                        HStack(spacing: 12) {
                            if let icon = game.icon {
                                Image(uiImage: icon)
                                    .resizable()
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(game.name).foregroundStyle(.primary)
                                Text(game.tagline)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityLabel("\(game.name), \(game.tagline)")
                }
            }
            .sheet(item: $showing) { game in
                StoreProductView(appStoreID: game.appStoreID) { showing = nil }
                    .ignoresSafeArea()
            }
        }
    }
}

/// Apple's App Store product page, shown in the app.
private struct StoreProductView: UIViewControllerRepresentable {
    let appStoreID: Int
    let onDone: () -> Void

    final class Coordinator: NSObject, SKStoreProductViewControllerDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }
        func productViewControllerDidFinish(_ viewController: SKStoreProductViewController) { onDone() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIViewController(context: Context) -> SKStoreProductViewController {
        let controller = SKStoreProductViewController()
        controller.delegate = context.coordinator
        controller.loadProduct(withParameters: [SKStoreProductParameterITunesItemIdentifier: NSNumber(value: appStoreID)])
        return controller
    }

    func updateUIViewController(_ controller: SKStoreProductViewController, context: Context) {}
}
