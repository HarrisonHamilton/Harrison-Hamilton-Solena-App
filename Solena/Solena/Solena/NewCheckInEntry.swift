import Foundation
import SwiftData

@Model
final class NewCheckInEntry {
    var date: Date
    var mood: Int
    var anxiety: Int?
    var note: String?

    init(date: Date = Date(), mood: Int, anxiety: Int? = nil, note: String? = nil) {
        self.date = date
        self.mood = mood
        self.anxiety = anxiety
        self.note = note
    }
}
