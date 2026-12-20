import SwiftUI

@MainActor
final class Library: ObservableObject {
    @Published var levels: [Level] = []
    @Published var error: String?
    private let url: URL
    init() {
        url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("worlds-v1.json")
        if let data = try? Data(contentsOf: url) {
            do {
                let decoded = try JSONDecoder().decode([Level].self, from: data)
                guard decoded.allSatisfy(\.isValid) else { throw CocoaError(.fileReadCorruptFile) }
                levels = decoded
            } catch { self.error = "Your saved worlds could not be read. The original save was kept on this device." }
        } else { levels = [.demo()]; persist() }
    }
    func save(_ value: Level) {
        guard value.isValid else { error = "This world contains invalid level data."; return }
        var level = value; level.modified = Date()
        if let index = levels.firstIndex(where: { $0.id == level.id }) { levels[index] = level }
        else { levels.insert(level,at:0) }
        persist()
    }
    func duplicate(_ value: Level) {
        var copy = value; copy.id = UUID(); copy.name = String((value.name + " copy").prefix(100)); save(copy)
    }
    func delete(_ value: Level) { levels.removeAll { $0.id == value.id }; persist() }
    private func persist() {
        do { try JSONEncoder().encode(levels).write(to: url, options: .atomic) }
        catch { self.error = "Could not save your changes: \(error.localizedDescription)" }
    }
}

extension Color {
    init(hex: UInt32) { self.init(red: Double((hex>>16)&255)/255, green: Double((hex>>8)&255)/255, blue: Double(hex&255)/255) }
    static let paper = Color(hex:0xF7F4ED)
    static let ink = Color(hex:0x273438)
    static let accent = Color(hex:0x6356DE)
}
extension Tile { var color: Color { Color(hex: hex) } }
