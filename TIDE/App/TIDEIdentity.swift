import GameShell

extension GameIdentity {
    /// No support purchase yet: what it unlocks waits on the Centaur Club
    /// decision (docs/centaur-club.md).
    static let tide = GameIdentity(
        name: "TIDE",
        product: "tide",
        bundleID: "com.centaur-labs.tide",
        supportProductID: nil
    )
}
