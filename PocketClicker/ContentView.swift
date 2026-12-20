import SwiftUI

struct ContentView: View {
    @State private var game = GameState.load()
    @State private var showingReset = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let ink = Color(red: 0.07, green: 0.10, blue: 0.19)
    private let mint = Color(red: 0.60, green: 0.98, blue: 0.77)

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                HStack {
                    Label("POCKET CLICKER", systemImage: "sparkle")
                        .font(.caption.weight(.black)).tracking(2)
                    Spacer()
                    Button { showingReset = true } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .padding(12).background(.white.opacity(0.08), in: Circle())
                    }
                    .accessibilityLabel("Reset game")
                }

                VStack(spacing: 10) {
                    Text("Little taps. Big stacks.")
                        .font(.title2.bold())
                    Text("Tap the coin. Build your fortune.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.65))
                }

                VStack(spacing: 4) {
                    Text(game.coins.formatted())
                        .font(.system(size: 58, weight: .black, design: .rounded))
                        .minimumScaleFactor(0.3).lineLimit(1).monospacedDigit()
                        .foregroundStyle(mint)
                    Text("COINS TO SPEND")
                        .font(.caption.weight(.semibold)).tracking(2)
                        .foregroundStyle(.white.opacity(0.65))
                }
                .accessibilityElement(children: .combine)

                Button {
                    game.tap()
                    game.save()
                } label: {
                    ZStack {
                        Circle().fill(mint.opacity(0.07)).frame(width: 236, height: 236)
                        Circle().stroke(mint.opacity(0.2), lineWidth: 1)
                            .frame(width: 216, height: 216)
                        Circle().fill(mint.gradient).frame(width: 186, height: 186)
                            .shadow(color: mint.opacity(0.2), radius: 24, y: 10)
                        VStack(spacing: 7) {
                            Image(systemName: "bolt.fill").font(.system(size: 54))
                            Text("TAP").font(.headline.weight(.black)).tracking(3)
                        }.foregroundStyle(ink)
                    }
                }
                .buttonStyle(CoinButtonStyle(reduceMotion: reduceMotion))
                .accessibilityLabel("Collect coins")
                .accessibilityHint("Earns \(game.perTap) coins per tap")

                HStack(spacing: 12) {
                    stat("PER TAP", value: "+\(game.perTap)", symbol: "hand.tap.fill")
                    stat("TOTAL EARNED", value: game.totalEarned.formatted(), symbol: "chart.line.uptrend.xyaxis")
                }

                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Image(systemName: "bolt.circle.fill").font(.title).foregroundStyle(mint)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Power up").font(.headline)
                            Text("Level \(game.upgradeLevel) · +1 coin per tap")
                                .font(.caption).foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                    }
                    Button {
                        if game.upgrade() { game.save() }
                    } label: {
                        Text(game.upgradeLevel == 999 ? "Fully upgraded!" : "Upgrade · \(game.upgradeCost.formatted()) coins")
                            .font(.subheadline.bold()).frame(maxWidth: .infinity).padding(16)
                            .background(game.canUpgrade ? mint : .white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(game.canUpgrade ? ink : .white.opacity(0.5))
                    }
                    .disabled(!game.canUpgrade)
                }
                .padding(20).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24))

                Text("Your progress saves automatically on this device.")
                    .font(.caption).foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: 480).padding(24).frame(maxWidth: .infinity)
        }
        .background(ink.ignoresSafeArea()).foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .confirmationDialog("Reset all coins and upgrades?", isPresented: $showingReset, titleVisibility: .visible) {
            Button("Reset progress", role: .destructive) {
                game = GameState()
                game.save()
            }
            Button("Keep playing", role: .cancel) { }
        }
    }

    private func stat(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.6))
            Text(value).font(.title3.bold()).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

private struct CoinButtonStyle: ButtonStyle {
    let reduceMotion: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
