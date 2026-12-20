import Foundation

@main
struct GameStateChecks {
    static func main() {
        var game = GameState()
        precondition(!game.upgrade(), "Cannot buy an upgrade without coins")
        for _ in 0..<25 { game.tap() }
        precondition(game.coins == 25 && game.totalEarned == 25)
        precondition(game.upgrade())
        precondition(game.coins == 0 && game.perTap == 2 && game.upgradeCost == 50)
        game.tap()
        precondition(game.coins == 2 && game.totalEarned == 27)

        let suite = "PocketClicker.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        game.save(to: defaults)
        precondition(GameState.load(from: defaults) == game, "Progress must survive relaunch")
        defaults.set(Data("invalid".utf8), forKey: "pocketClicker.save.v1")
        precondition(GameState.load(from: defaults) == GameState())
        GameState(coins: -1).save(to: defaults)
        precondition(GameState.load(from: defaults) == GameState())

        var capped = GameState(coins: GameState.maximum, totalEarned: GameState.maximum, upgradeLevel: 999)
        capped.tap()
        precondition(capped.coins == GameState.maximum && !capped.upgrade())
        game = GameState()
        game.save(to: defaults)
        precondition(GameState.load(from: defaults) == GameState(), "Reset must persist")
        print("GameState checks passed")
    }
}
