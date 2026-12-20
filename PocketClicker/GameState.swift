import Foundation

struct GameState: Codable, Equatable {
    static let maximum = 1_000_000_000
    var coins = 0
    var totalEarned = 0
    var upgradeLevel = 0

    var perTap: Int { 1 + upgradeLevel }
    var upgradeCost: Int { 25 * (upgradeLevel + 1) }
    var canUpgrade: Bool { upgradeLevel < 999 && coins >= upgradeCost }

    mutating func tap() {
        coins = min(Self.maximum, coins + perTap)
        totalEarned = min(Self.maximum, totalEarned + perTap)
    }

    @discardableResult
    mutating func upgrade() -> Bool {
        guard canUpgrade else { return false }
        coins -= upgradeCost
        upgradeLevel += 1
        return true
    }

    static func load(from defaults: UserDefaults = .standard) -> GameState {
        guard let data = defaults.data(forKey: "pocketClicker.save.v1"),
              let game = try? JSONDecoder().decode(GameState.self, from: data),
              (0...maximum).contains(game.coins),
              (0...maximum).contains(game.totalEarned),
              (0...999).contains(game.upgradeLevel) else { return GameState() }
        return game
    }

    func save(to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: "pocketClicker.save.v1")
    }
}
