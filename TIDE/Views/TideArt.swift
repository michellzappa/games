import SwiftUI
import UIKit

/// The baked pixel art in `TIDE/Resources/Pixel` (studio/tide/sheets,
/// `scripts/tide-bake-pixel.swift`). Every image draws with no smoothing
/// so the art pixels stay square.
enum TideArt {
    static func image(_ name: String) -> Image {
        Image(uiImage: UIImage(named: name) ?? UIImage())
            .resizable()
            .interpolation(.none)
    }

    static func creature(_ creature: Creature) -> Image { image("tide-creature-\(String(describing: creature))") }
    static func anemone(_ creature: Creature) -> Image { image("tide-anemone-\(String(describing: creature))") }
    /// One of 16 stone slabs, fixed by the tile so it never changes in play.
    static func stone(_ id: Int) -> Image { image(String(format: "tide-stone-%02d", abs(id) % 16)) }

    static let sandLight = UIImage(named: "tide-sand-00")
    static let sandDark = UIImage(named: "tide-sand-15")
}

/// Sand under the pool: the plain wet-sand tile by day, deep water by night.
struct TideGround: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let tile = scheme == .dark ? TideArt.sandDark : TideArt.sandLight {
            Image(uiImage: tile)
                .resizable(resizingMode: .tile)
                .interpolation(.none)
        }
    }
}
