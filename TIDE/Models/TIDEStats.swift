import Foundation
import Observation

/// TIDE's private stats: per shore, pools played and won and the best
/// score; the daily streak. A shore opens when the one before it has a
/// win. UserDefaults only.
@Observable
final class TIDEStats {
    struct ShoreRecord: Codable, Equatable {
        var played = 0
        var won = 0
        var bestScore: Int?
    }

    struct Snapshot: Codable, Equatable {
        var shores: [String: ShoreRecord] = [:]
        var anemones = 0
        var washed = 0
        var dailyLastDay: String?
        var dailyStreak = 0
        var dailyBestStreak = 0
    }

    static let shared = TIDEStats()

    private(set) var snapshot: Snapshot
    private let key = "tideStats"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(Snapshot.self, from: data) {
            snapshot = saved
        } else {
            snapshot = Snapshot()
        }
    }

    func record(for shore: TideShore) -> ShoreRecord {
        snapshot.shores[shore.rawValue] ?? ShoreRecord()
    }

    func isOpen(_ shore: TideShore) -> Bool {
        guard let previous = shore.previous else { return true }
        return record(for: previous).won > 0
    }

    /// Records a finished pool. Returns true when it set a new best score.
    @discardableResult
    func record(_ game: TideGame) -> Bool {
        snapshot.anemones += game.anemones
        snapshot.washed += game.turn.washed
        var newBest = false
        if case .random = game.level.kind {
            var record = self.record(for: game.shore)
            record.played += 1
            if game.status == .won {
                record.won += 1
                if record.bestScore.map({ game.score > $0 }) ?? true {
                    record.bestScore = game.score
                    newBest = true
                }
            }
            snapshot.shores[game.shore.rawValue] = record
        }
        if game.status == .won, case .daily(let day) = game.level.kind {
            recordDaily(day)
        }
        save()
        return newBest
    }

    func dailySolved(_ day: String) -> Bool { snapshot.dailyLastDay == day }

    func reset() {
        snapshot = Snapshot()
        save()
    }

    private func recordDaily(_ day: String) {
        guard snapshot.dailyLastDay != day else { return }
        if let last = snapshot.dailyLastDay, isYesterday(last, of: day) {
            snapshot.dailyStreak += 1
        } else {
            snapshot.dailyStreak = 1
        }
        snapshot.dailyBestStreak = max(snapshot.dailyBestStreak, snapshot.dailyStreak)
        snapshot.dailyLastDay = day
    }

    private func isYesterday(_ earlier: String, of later: String) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        guard let a = formatter.date(from: earlier), let b = formatter.date(from: later) else { return false }
        return abs(b.timeIntervalSince(a) - 86_400) < 1
    }

    private func save() {
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
