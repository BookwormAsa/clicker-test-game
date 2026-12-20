import SwiftUI

@main
struct PaperboundApp: App {
    @StateObject private var library = Library()
    var body: some Scene {
        WindowGroup { HomeView().environmentObject(library).tint(.accent).preferredColorScheme(.light) }
    }
}
