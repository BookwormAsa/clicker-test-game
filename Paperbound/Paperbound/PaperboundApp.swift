import SwiftUI

@main
struct PaperboundApp: App {
    @StateObject private var library = Library()
    init() {
        if ProcessInfo.processInfo.arguments.contains("--ui-testing") { ImportChecks.run() }
    }
    var body: some Scene {
        WindowGroup { HomeView().environmentObject(library).tint(.accent).preferredColorScheme(.light) }
    }
}
