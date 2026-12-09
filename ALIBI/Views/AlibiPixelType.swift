import GameShell
import SwiftUI
import UIKit

/// ALIBI's look inside the shared shell: the board's brick, ivy and brass
/// as the three accents, parchment by day and a dark wood night, softened
/// modern-indie cards and controls tuned to the 128 px sprite ink.
extension GameLook {
    static let alibi = GameLook(
        accents: [
            (UIColor(red: 0.70, green: 0.25, blue: 0.19, alpha: 1), UIColor(red: 0.84, green: 0.39, blue: 0.30, alpha: 1)),
            (UIColor(red: 0.17, green: 0.45, blue: 0.42, alpha: 1), UIColor(red: 0.29, green: 0.60, blue: 0.55, alpha: 1)),
            (UIColor(red: 0.84, green: 0.58, blue: 0.18, alpha: 1), UIColor(red: 0.95, green: 0.74, blue: 0.34, alpha: 1)),
        ],
        background: (
            light: UIColor(red: 0.94, green: 0.90, blue: 0.81, alpha: 1),
            dark: UIColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1)
        ),
        ink: AlibiInk.ui,
        buttons: .pixel,
        fontDesign: .rounded,
        hasThemes: false
    )
}

/// The outline colour of every 128-px sprite (#1E1822), used for UI outlines too.
enum AlibiInk {
    static let ui = UIColor(red: 0.118, green: 0.094, blue: 0.133, alpha: 1)
    static let color = Color(ui)
}

/// A 5 by 7 bitmap font, drawn cell by cell, for titles and headings.
/// Body text stays in the system font so Dynamic Type still works.
struct PixelText: View {
    let text: String
    /// Points per font pixel.
    var pixel: CGFloat = 4
    var color: Color = .primary
    /// A hard drop one font pixel down and right, in the ink colour.
    var shadow: Color? = AlibiInk.color

    private var glyphs: [[String]] { text.uppercased().map { PixelFont.glyph($0) } }
    private var columns: Int { max(0, glyphs.count * 6 - 1) }

    var body: some View {
        Canvas { context, _ in
            if let shadow { draw(in: &context, color: shadow, offset: 1) }
            draw(in: &context, color: color, offset: 0)
        }
        .frame(width: CGFloat(columns + 1) * pixel, height: 8 * pixel)
        .accessibilityElement()
        .accessibilityLabel(text)
    }

    private func draw(in context: inout GraphicsContext, color: Color, offset: CGFloat) {
        var path = Path()
        for (index, rows) in glyphs.enumerated() {
            for (y, row) in rows.enumerated() {
                for (x, bit) in row.enumerated() where bit == "#" {
                    path.addRect(CGRect(
                        x: (CGFloat(index * 6 + x) + offset) * pixel,
                        y: (CGFloat(y) + offset) * pixel,
                        width: pixel, height: pixel
                    ))
                }
            }
        }
        context.fill(path, with: .color(color))
    }
}

enum PixelFont {
    static func glyph(_ character: Character) -> [String] {
        table[character] ?? table["?"]!
    }

    private static let table: [Character: [String]] = [
        "A": [" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
        "B": ["#### ", "#   #", "#   #", "#### ", "#   #", "#   #", "#### "],
        "C": [" ### ", "#   #", "#    ", "#    ", "#    ", "#   #", " ### "],
        "D": ["#### ", "#   #", "#   #", "#   #", "#   #", "#   #", "#### "],
        "E": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"],
        "F": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#    "],
        "G": [" ### ", "#   #", "#    ", "# ###", "#   #", "#   #", " ####"],
        "H": ["#   #", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
        "I": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "#####"],
        "J": ["  ###", "   # ", "   # ", "   # ", "   # ", "#  # ", " ##  "],
        "K": ["#   #", "#  # ", "# #  ", "##   ", "# #  ", "#  # ", "#   #"],
        "L": ["#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####"],
        "M": ["#   #", "## ##", "# # #", "# # #", "#   #", "#   #", "#   #"],
        "N": ["#   #", "##  #", "# # #", "#  ##", "#   #", "#   #", "#   #"],
        "O": [" ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "],
        "P": ["#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    "],
        "Q": [" ### ", "#   #", "#   #", "#   #", "# # #", "#  # ", " ## #"],
        "R": ["#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #"],
        "S": [" ####", "#    ", "#    ", " ### ", "    #", "    #", "#### "],
        "T": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "],
        "U": ["#   #", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "],
        "V": ["#   #", "#   #", "#   #", "#   #", "#   #", " # # ", "  #  "],
        "W": ["#   #", "#   #", "#   #", "# # #", "# # #", "## ##", "#   #"],
        "X": ["#   #", "#   #", " # # ", "  #  ", " # # ", "#   #", "#   #"],
        "Y": ["#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  "],
        "Z": ["#####", "    #", "   # ", "  #  ", " #   ", "#    ", "#####"],
        "0": [" ### ", "#   #", "#  ##", "# # #", "##  #", "#   #", " ### "],
        "1": ["  #  ", " ##  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "],
        "2": [" ### ", "#   #", "    #", "   # ", "  #  ", " #   ", "#####"],
        "3": ["#### ", "    #", "    #", " ### ", "    #", "    #", "#### "],
        "4": ["   # ", "  ## ", " # # ", "#  # ", "#####", "   # ", "   # "],
        "5": ["#####", "#    ", "#### ", "    #", "    #", "#   #", " ### "],
        "6": [" ### ", "#    ", "#    ", "#### ", "#   #", "#   #", " ### "],
        "7": ["#####", "    #", "   # ", "  #  ", "  #  ", "  #  ", "  #  "],
        "8": [" ### ", "#   #", "#   #", " ### ", "#   #", "#   #", " ### "],
        "9": [" ### ", "#   #", "#   #", " ####", "    #", "    #", " ### "],
        " ": ["     ", "     ", "     ", "     ", "     ", "     ", "     "],
        ".": ["     ", "     ", "     ", "     ", "     ", " ##  ", " ##  "],
        "'": ["  #  ", "  #  ", " #   ", "     ", "     ", "     ", "     "],
        "/": ["    #", "    #", "   # ", "  #  ", " #   ", "#    ", "#    "],
        "-": ["     ", "     ", "     ", "#####", "     ", "     ", "     "],
        ":": ["     ", " ##  ", " ##  ", "     ", " ##  ", " ##  ", "     "],
        "!": ["  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "     ", "  #  "],
        "?": [" ### ", "#   #", "    #", "   # ", "  #  ", "     ", "  #  "],
    ]
}
