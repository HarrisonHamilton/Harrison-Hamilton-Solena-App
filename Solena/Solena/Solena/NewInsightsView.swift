import SwiftUI
import SwiftData

struct NewInsightsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\NewCheckInEntry.date, order: .reverse)]) private var entries: [NewCheckInEntry]

    @State private var newMood: Double = 5

    var body: some View {
        NavigationStack {
            ZStack {
                SolenaScreenBackground()

                ScrollView {
                    VStack(spacing: 20) {
                        // 3) Did this help? summary (placeholder until sessions exist)
                        helpSummaryCard

                        // 1) Mood input area (keeps functionality)
                        moodInputCard

                        // 2) Gentle Timeline cards
                        timelineSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                }
            }
            .navigationTitle("Insights")
        }
    }

    private var moodInputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How are you feeling?")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text("Slide to log your mood. Tap Save when ready.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))

            HStack(alignment: .center, spacing: 16) {
                // Orb preview that reacts to mood
                orbPreview(for: newMood)
                    .frame(width: 64, height: 64)

                VStack(spacing: 8) {
                    Slider(value: $newMood, in: 0...10, step: 1)
                        .tint(.cyan)
                    HStack {
                        Text("Current: ")
                            .foregroundStyle(.white.opacity(0.7))
                        Text("\(Int(newMood))")
                            .foregroundStyle(.white)
                            .font(.headline)
                            .monospacedDigit()
                        Spacer()
                        Button {
                            let entry = NewCheckInEntry(date: Date(), mood: Int(newMood), anxiety: nil, note: nil)
                            modelContext.insert(entry)
                            try? modelContext.save()
                            SolenaHaptics.success()
                        } label: {
                            Text("Save")
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(SolenaPrimaryButtonStyle())
                    }
                }
            }
        }
        .padding(16)
        .solenaPanel(accent: true)
    }

    private var helpSummaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Did this help?")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("No sessions yet — try Panic/Spike relief to see changes over time.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(16)
        .solenaPanel()
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent check-ins")
                .font(.title2.bold())
                .foregroundStyle(.white)

            VStack(spacing: 12) {
                ForEach(entries, id: \.self) { entry in
                    timelineCard(for: entry)
                }
            }
        }
    }

    private func timelineCard(for entry: NewCheckInEntry) -> some View {
        let friendlyDate = friendlyDateString(for: entry.date)
        let timeString = timeString(for: entry.date)
        return HStack(spacing: 12) {
            orbPreview(for: Double(entry.mood))
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(friendlyDate)
                    .foregroundStyle(.white)
                    .font(.headline)
                Text(timeString)
                    .foregroundStyle(.white.opacity(0.75))
                    .font(.subheadline)
            }
            Spacer()
            Text("\(entry.mood)")
                .foregroundStyle(.white.opacity(0.85))
                .font(.headline)
                .monospacedDigit()
        }
        .padding(12)
        .solenaPanel()
        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
    }

    private func orbPreview(for mood: Double) -> some View {
        let hue = 0.55 - 0.30 * min(max(mood/10.0, 0), 1) // gentle shift
        let color = Color(hue: hue, saturation: 0.8, brightness: 1.0)
        return ZStack {
            Circle()
                .fill(color.opacity(0.9))
                .blur(radius: 0.5)
            Circle()
                .stroke(color.opacity(0.35), lineWidth: 2)
                .blur(radius: 2)
        }
    }

    private func friendlyDateString(for date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        let df = DateFormatter(); df.dateFormat = "EEE, d MMM"
        return df.string(from: date)
    }

    private func timeString(for date: Date) -> String {
        let df = DateFormatter(); df.dateFormat = "h:mm a"
        return df.string(from: date)
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: NewCheckInEntry.self, configurations: config)
    NewInsightsView().modelContainer(container)
}
