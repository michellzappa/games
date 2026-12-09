import GameShell
import SwiftUI

/// The rules, what the clue words mean on the plan, and the furniture of
/// this house: the reference card behind the question mark in a case. The
/// guided first play is `AlibiTutorialView`.
struct AlibiRulesView: View {
    /// The house in play, or nil for every kind of furniture.
    var alibi: AlibiCase?
    let onClose: () -> Void

    private var furniture: [Furniture] {
        guard let alibi else { return Furniture.allCases }
        let present = Set(alibi.floor.furniture.compactMap { $0 })
        return Furniture.allCases.filter { present.contains($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    section("The goal") {
                        line("Put every person on the plan so that every clue is true. Then the case closes, and the other person in the victim's room is the killer.")
                    }
                    section("The rules") {
                        line("Each row holds exactly one person. So does each column.")
                        line("Nobody stands on dark furniture: tables, plants, bookcases and the like. People can stand on chairs, sofas, beds, rugs and benches.")
                        line("Every clue is true.")
                        line("The victim was alone with the murderer. Their room holds exactly two people.")
                    }
                    section("Reading the clues") {
                        line("North is the top of the plan. West is the left.")
                        line("Next to means the cell directly above, below, left or right. Diagonals do not count.")
                        line("Diagonally next to means the two cells touch at a corner.")
                        line("By a window means a cell on the north wall with a window.")
                        line("A corner of the house is one of the four corner cells.")
                        line("Alone in the room means nobody else is in that room.")
                        line("Each room has its name on its north wall, at its top-left corner.")
                    }
                    section(alibi == nil ? "Furniture" : "Furniture in this house") {
                        ForEach(furniture, id: \.self) { kind in
                            HStack(spacing: 12) {
                                furnitureGlyph(kind)
                                Text(kind.name).font(.body.weight(.semibold))
                                Spacer()
                                Text(kind.blocks ? "Nobody stands here" : "Someone can stand here")
                                    .font(.footnote)
                                    .foregroundStyle(kind.blocks ? GameAccent.danger.color : .secondary)
                            }
                        }
                        HStack(spacing: 12) {
                            Rectangle()
                                .fill(AlibiPalette.window)
                                .frame(width: 24, height: 5)
                                .frame(width: 40, height: 40)
                                .background(AlibiPalette.room(0), in: RoundedRectangle(cornerRadius: 6))
                            Text("Window").font(.body.weight(.semibold))
                            Spacer()
                        }
                    }
                    section("Playing") {
                        line("Tap a person in the roster under the plan, then a cell. They leave the roster while they are on the plan. Tap a person on the plan to move them.")
                        line("Tap someone in the roster to read their clues. Tap an empty cell to cross it out. To take someone off the map, open their clues and tap Back to roster, or hold their cell.")
                        line("A brass ring and a dashed line: two people share that row or column.")
                        line("A red ring: that person breaks one of their clues. The clue turns red in their case file.")
                        line("Tables, plants and other solid furniture refuse a person. Pick another cell.")
                        line("The bulb gives a hint in two steps: first the reason, then the cell.")
                        line("Help level in Settings switches between Guided, Standard and Strict.")
                    }
                }
                .padding(20)
            }
            .navigationTitle("How to play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onClose)
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.bold))
            content()
        }
    }

    /// The furniture as the board draws it, or its symbol without the art.
    @ViewBuilder
    private func furnitureGlyph(_ kind: Furniture) -> some View {
        let art = AlibiPixelArt.shared
        if art.isAvailable {
            let previewShape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            Image(decorative: art.furniture[AlibiPixelArt.index(of: kind)], scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: 40, height: 40)
                .background(previewShape.fill(Color.primary.opacity(0.05)))
                .overlay(previewShape.strokeBorder(AlibiInk.color.opacity(0.25), lineWidth: 1))
        } else {
            Image(systemName: kind.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.black.opacity(kind.blocks ? 0.62 : 0.3))
                .frame(width: 40, height: 40)
                .background(AlibiPalette.room(0), in: RoundedRectangle(cornerRadius: 6))
        }
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(.body)
            .fixedSize(horizontal: false, vertical: true)
    }
}
