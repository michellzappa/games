import UIKit

/// The Home Screen icons a player can pick in Settings: the scene from the
/// main icon, drawn in a few of the themed houses. Each one is an asset
/// catalog icon named in project.yml (`ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`)
/// with a small `IconPreview…` image for the picker. Draw them with
/// `scripts/generate-alibi-icon.swift <asset prefix> <png>`.
struct AlibiAppIcon: Identifiable, Equatable {
    let skin: AlibiSkin
    /// The alternate icon's asset name; nil for the main icon.
    let iconName: String?

    var id: String { skin.id }
    var title: String { skin.title }
    var preview: String { "IconPreview" + (iconName.map { String($0.dropFirst("AppIcon".count)) } ?? "Classic") }

    static let all: [AlibiAppIcon] = [
        AlibiAppIcon(skin: .classic, iconName: nil),
        AlibiAppIcon(skin: .neon, iconName: "AppIconNeon"),
        AlibiAppIcon(skin: .haunt, iconName: "AppIconHaunt"),
        AlibiAppIcon(skin: .space, iconName: "AppIconSpace"),
        AlibiAppIcon(skin: .chalet, iconName: "AppIconChalet"),
    ]

    @MainActor static var current: AlibiAppIcon {
        let name = UIApplication.shared.alternateIconName
        return all.first { $0.iconName == name } ?? all[0]
    }

    @MainActor static func set(_ icon: AlibiAppIcon) async {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons, application.alternateIconName != icon.iconName else { return }
        try? await application.setAlternateIconName(icon.iconName)
    }
}
