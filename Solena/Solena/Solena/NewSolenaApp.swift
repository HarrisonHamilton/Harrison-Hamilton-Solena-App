import SwiftUI
import SwiftData

@main
struct NewSolenaApp: App {
    var body: some Scene {
        WindowGroup {
            NewTabRootView()
        }
        .modelContainer(for: [NewCheckInEntry.self, NewJournalEntry.self])
    }
}
