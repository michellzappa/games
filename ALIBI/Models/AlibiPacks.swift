import Foundation
import GridKit

/// A pack: thirty cases of one size in one theme. Every theme has three
/// houses, small, medium and large (5, 6 and 8 cells wide). The country
/// house theme's three are the Cottage, the Manor and the Grand Hotel, the
/// only ranked packs. A themed pack has its own cases (its theme's rooms
/// and furniture) drawn and told in its `AlibiSkin`.
///
/// A case is `Seed.level(pack:index:)` run through the generator, so a
/// pack is a formula. Changing the pack id, the level count, a theme, the
/// clue vocabulary or the generator changes every case players have seen:
/// bump `generatorVersion`, which gives every pack a new id and the daily
/// a new salt.
struct AlibiPack: Hashable, Identifiable, Codable {
    enum Size: Int, CaseIterable, Codable {
        case small, medium, large
    }

    /// The `AlibiSkin` id of the theme.
    let theme: String
    let size: Size

    static let generatorVersion = 1
    static let levels = 30

    static let cottage = AlibiPack(theme: "classic", size: .small)
    static let manor = AlibiPack(theme: "classic", size: .medium)
    static let hotel = AlibiPack(theme: "classic", size: .large)

    /// The country houses: ranked on the leaderboards.
    static let houses: [AlibiPack] = [.cottage, .manor, .hotel]

    /// Every pack, theme by theme.
    static let all: [AlibiPack] = AlibiSkin.all.flatMap { packs(in: $0) }

    static func packs(in skin: AlibiSkin) -> [AlibiPack] {
        Size.allCases.map { AlibiPack(theme: skin.id, size: $0) }
    }

    var skin: AlibiSkin { AlibiSkin.all.first { $0.id == theme } ?? .classic }
    var isRanked: Bool { Self.houses.contains(self) }

    /// "cottage", "manor", "hotel" for the country house (as before, so
    /// progress and leaderboards keep their ids); "neon-small" and so on.
    var key: String {
        if theme == AlibiSkin.classic.id { return ["cottage", "manor", "hotel"][size.rawValue] }
        return "\(theme)-\(["small", "medium", "large"][size.rawValue])"
    }

    var id: String { key }

    /// The pack id in seeds and in the level store.
    var storeID: String { "\(key).v\(Self.generatorVersion)" }

    var name: String { skin.houses[size.rawValue] }

    var spec: AlibiGenerator.Spec {
        let classic: [AlibiTheme] = [.cottage, .manor, .hotel]
        let theme = self.theme == AlibiSkin.classic.id ? classic[size.rawValue] : (AlibiTheme.themed[self.theme] ?? .manor)
        switch size {
        case .small: return .init(size: 5, rooms: 4, theme: theme, minTier: 1, maxTier: 1, attempts: 20)
        case .medium: return .init(size: 6, rooms: 5, theme: theme, minTier: 1, maxTier: 2, attempts: 20)
        case .large: return .init(size: 8, rooms: 7, theme: theme, minTier: 2, maxTier: 3, attempts: 10)
        }
    }

    var subtitle: String { "\(spec.size) by \(spec.size), \(spec.size) people" }
}

/// One playable case: where it comes from and the seed that builds it.
struct AlibiLevel: Hashable, Identifiable {
    enum Kind: Hashable {
        case pack(AlibiPack, Int)
        case daily(String)
        /// The tutorial's cases: never recorded, never ranked.
        case practice(Int)
    }

    let kind: Kind
    let seed: UInt64
    let spec: AlibiGenerator.Spec
    /// The theme the case is drawn and told in: its pack's, or for the
    /// daily the theme of the day (`dailySkin`), the same for everyone.
    var skin: AlibiSkin = .classic

    var id: String {
        switch kind {
        case .pack(let pack, let index): "\(pack.storeID)/\(index)"
        case .daily(let day): "daily/\(day)"
        case .practice(let n): "practice/\(n)"
        }
    }

    var title: String {
        switch kind {
        case .pack(let pack, let index): "\(pack.name) \(index + 1)"
        case .daily: "Daily case"
        case .practice: "Practice"
        }
    }

    /// A tutorial case: 5 by 5 for the worked steps, 4 by 4 to practise.
    static func practice(_ n: Int, size: Int) -> AlibiLevel {
        let spec = AlibiGenerator.Spec(size: size, rooms: size - 1, theme: .cottage, minTier: 1, maxTier: 1, attempts: 20)
        return AlibiLevel(kind: .practice(n), seed: Seed.level(pack: "practice", index: n), spec: spec)
    }

    static func pack(_ pack: AlibiPack, index: Int) -> AlibiLevel {
        AlibiLevel(kind: .pack(pack, index), seed: Seed.level(pack: pack.storeID, index: index), spec: pack.spec, skin: pack.skin)
    }

    /// Today's case, the same for everyone: 6 by 6, tier 2, the theme
    /// turns with the UTC day.
    /// The daily walks through every theme, one a day in list order, so
    /// everyone gets the same house on the same day. The daily is free in
    /// every theme: it is how a player meets the themes they have not
    /// bought (MZ, 2026-12-09).
    static func dailySkin(_ date: Date = .now) -> AlibiSkin {
        let day = Int(floor(date.timeIntervalSince1970 / 86_400))
        return AlibiSkin.all[((day % AlibiSkin.all.count) + AlibiSkin.all.count) % AlibiSkin.all.count]
    }

    static func daily(_ date: Date = .now, skin: AlibiSkin? = nil) -> AlibiLevel {
        let skin = skin ?? dailySkin(date)
        let day = dayKey(date)
        let theme = AlibiTheme.all[Int(Seed.fnv(day) % UInt64(AlibiTheme.all.count))]
        let spec = AlibiGenerator.Spec(size: 6, rooms: 5, theme: theme, minTier: 2, maxTier: 2, attempts: 20)
        return AlibiLevel(kind: .daily(day), seed: Seed.daily(date, salt: "alibi.v\(AlibiPack.generatorVersion)"), spec: spec, skin: skin)
    }

    /// Builds the case. 8 by 8 can take a second: call it off the main
    /// actor.
    func makeCase() -> AlibiCase {
        var generator = SeededGenerator(seed: seed)
        return AlibiGenerator.generate(spec, using: &generator).skinned(skin)
    }

    static func dayKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func == (a: AlibiLevel, b: AlibiLevel) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Progress: per-case best time and stars, the best unhinted time per
/// case (for the leaderboards), the daily streak, and the counts the Play
/// style screen reads. UserDefaults only.
@Observable
final class AlibiProgress {
    static let shared = AlibiProgress()

    let levels = LevelStore(key: "alibiLevels")
    /// The best time of each case solved without a hint.
    let clean = LevelStore(key: "alibiCleanLevels")

    private(set) var dailyLastDay: String?
    private(set) var dailyStreak = 0
    private(set) var dailyBestStreak = 0
    private(set) var solved = 0
    private(set) var hinted = 0
    private(set) var wrongAccusations = 0

    private let defaults = UserDefaults.standard

    private init() {
        dailyLastDay = defaults.string(forKey: "alibiDailyLastDay")
        dailyStreak = defaults.integer(forKey: "alibiDailyStreak")
        dailyBestStreak = max(defaults.integer(forKey: "alibiDailyBestStreak"), dailyStreak)
        solved = defaults.integer(forKey: "alibiSolved")
        hinted = defaults.integer(forKey: "alibiHinted")
        wrongAccusations = defaults.integer(forKey: "alibiWrongAccusations")
    }

    /// The first case in the pack not yet solved, or the last one.
    func nextIndex(in pack: AlibiPack) -> Int {
        (0..<AlibiPack.levels).first { !levels.record(pack: pack.storeID, index: $0).completed } ?? AlibiPack.levels - 1
    }

    func solvedCount(in pack: AlibiPack) -> Int {
        levels.completedCount(pack: pack.storeID, levels: AlibiPack.levels)
    }

    func threeStarCount(in pack: AlibiPack) -> Int {
        (0..<AlibiPack.levels).filter { levels.record(pack: pack.storeID, index: $0).stars >= 3 }.count
    }

    /// The sum of the best unhinted times, once every case has one.
    func cleanTotal(in pack: AlibiPack) -> Int? {
        var total = 0
        for index in 0..<AlibiPack.levels {
            guard let best = clean.record(pack: pack.storeID, index: index).best else { return nil }
            total += best
        }
        return total
    }

    func dailySolved(_ day: String) -> Bool { dailyLastDay == day }

    /// Records a solved case. Returns true for a new personal best.
    @discardableResult
    func record(level: AlibiLevel, centiseconds: Int, stars: Int, hintUsed: Bool = false, wrongAccusations: Int = 0) -> Bool {
        if case .practice = level.kind { return false }
        solved += 1
        if hintUsed { hinted += 1 }
        self.wrongAccusations += wrongAccusations
        defaults.set(solved, forKey: "alibiSolved")
        defaults.set(hinted, forKey: "alibiHinted")
        defaults.set(self.wrongAccusations, forKey: "alibiWrongAccusations")
        switch level.kind {
        case .pack(let pack, let index):
            let before = levels.record(pack: pack.storeID, index: index).best
            levels.complete(pack: pack.storeID, index: index, score: centiseconds, stars: stars)
            if !hintUsed { clean.complete(pack: pack.storeID, index: index, score: centiseconds, stars: stars) }
            return before.map { centiseconds < $0 } ?? true
        case .daily(let day):
            guard dailyLastDay != day else { return false }
            let yesterday = AlibiLevel.dayKey(Date.now.addingTimeInterval(-86_400))
            dailyStreak = dailyLastDay == yesterday ? dailyStreak + 1 : 1
            dailyBestStreak = max(dailyBestStreak, dailyStreak)
            dailyLastDay = day
            defaults.set(day, forKey: "alibiDailyLastDay")
            defaults.set(dailyStreak, forKey: "alibiDailyStreak")
            defaults.set(dailyBestStreak, forKey: "alibiDailyBestStreak")
            return false
        case .practice:
            return false
        }
    }

    /// Clears every case, time, streak and count on this device.
    func reset() {
        levels.reset()
        clean.reset()
        dailyLastDay = nil
        dailyStreak = 0
        dailyBestStreak = 0
        solved = 0
        hinted = 0
        wrongAccusations = 0
        for key in ["alibiDailyLastDay", "alibiDailyStreak", "alibiDailyBestStreak", "alibiSolved", "alibiHinted", "alibiWrongAccusations"] {
            defaults.removeObject(forKey: key)
        }
    }
}
