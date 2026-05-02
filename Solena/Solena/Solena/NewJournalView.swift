import SwiftUI
import CoreHaptics
import SwiftData

@Model
public final class NewJournalEntry {
    var date: Date
    var title: String
    var body: String
    init(date: Date, title: String, body: String) {
        self.date = date
        self.title = title
        self.body = body
    }
}

struct NewJournalView: View {
    @State private var text: String = ""
    @State private var title: String = ""
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\NewJournalEntry.date, order: .reverse)]) private var entries: [NewJournalEntry]
    @Query(sort: [SortDescriptor(\NewCheckInEntry.date, order: .reverse)]) private var moodEntries: [NewCheckInEntry]
    
    @State private var mode: JournalMode = .vent
    @Namespace private var releaseNamespace
    @State private var showReleaseAffirmation: Bool = false

    @State private var hapticsEngine: CHHapticEngine?

    @State private var showEntryDetail: Bool = false
    @State private var selectedEntry: NewJournalEntry? = nil
    @State private var navigateToDetailIndex: Int? = nil

    private enum JournalMode: String, CaseIterable { case vent = "Vent & Release", reflect = "Reflect & Save" }

    var body: some View {
        NavigationStack {
            ZStack {
                SolenaScreenBackground()

                ScrollView {
                    VStack(spacing: 16) {
                        // Mode selector
                        segmentedModePicker

                        // Editor card
                        editorCard

                        // Affirmation after release
                        if showReleaseAffirmation {
                            Text("You don’t need to carry this anymore.")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .padding(12)
                                .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                                )
                        }

                        // History as soft cards
                        if !entries.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Entries")
                                    .font(.title2.bold())
                                    .foregroundStyle(.white)
                                VStack(spacing: 12) {
                                    ForEach(entries.indices, id: \.self) { index in
                                        SwipeToDeleteJournalRow(onDelete: {
                                            SolenaHaptics.warning()
                                            modelContext.delete(entries[index])
                                            try? modelContext.save()
                                        }) {
                                            selectedEntry = entries[index]
                                            navigateToDetailIndex = index
                                        } content: {
                                            journalCard(for: entries[index])
                                        }
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: 8) {
                                Text("No entries yet")
                                    .foregroundStyle(.white.opacity(0.75))
                                Text("Write something and tap Save")
                                    .font(.footnote)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Journal")
            .onAppear { prepareHaptics() }
            .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focused = false } } }
            .navigationDestination(
                isPresented: Binding(
                    get: { navigateToDetailIndex != nil },
                    set: { isPresented in
                        if !isPresented {
                            navigateToDetailIndex = nil
                            selectedEntry = nil
                        }
                    }
                )
            ) {
                if let sel = navigateToDetailIndex, sel < entries.count {
                    entryDetailView(for: entries[sel])
                } else {
                    EmptyView()
                }
            }
        }
    }

    private var segmentedModePicker: some View {
        HStack(spacing: 8) {
            Button(action: {
                SolenaHaptics.selection()
                withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.84)) { mode = .vent }
            }) {
                Text(JournalMode.vent.rawValue)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .solenaPill(selected: mode == .vent)
            }
            .buttonStyle(.plain)

            Button(action: {
                SolenaHaptics.selection()
                withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.84)) { mode = .reflect }
            }) {
                Text(JournalMode.reflect.rawValue)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .solenaPill(selected: mode == .reflect)
            }
            .buttonStyle(.plain)
        }
        .padding(4)
        .solenaPanel()
    }

    private var editorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(mode == .vent ? "Vent & Release" : "Reflect & Save")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text(mode == .vent ? "Let it out. You don’t have to keep this." : "Capture what you want to remember or understand.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))

            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
                .foregroundStyle(.white)

            ZStack(alignment: .topLeading) {
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(mode == .vent ? "Start writing… (it won’t be saved)" : "Start writing…")
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                }
                TextEditor(text: $text)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    .padding(14)
                    .frame(minHeight: 180)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                    )
                    .matchedGeometryEffect(id: "ventText", in: releaseNamespace, properties: .position, anchor: .top)
            }

            HStack {
                Spacer()
                if mode == .vent {
                    Button(action: releaseAction) {
                        Label("Release", systemImage: "wind")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(SolenaPrimaryButtonStyle())
                } else {
                    Button("Save", action: saveEntry)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .buttonStyle(SolenaPrimaryButtonStyle())
                }
            }
        }
        .padding(16)
        .solenaPanel(accent: true)
        .gesture(DragGesture().onChanged { _ in focused = false })
    }

    @ViewBuilder
    private func entryDetailView(for e: NewJournalEntry) -> some View {
        ZStack {
            SolenaScreenBackground()
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(e.title.isEmpty ? "(Untitled)" : e.title)
                            .font(.title.bold())
                            .foregroundStyle(.white)
                        Text(e.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                        Divider().background(Color.white.opacity(0.15))
                        Text(e.body)
                            .foregroundStyle(.white)
                            .font(.body)
                            .lineSpacing(6)
                    }
                    .padding(16)
                    .background(
                        LinearGradient(colors: [Color.cyan.opacity(0.35), Color.blue.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    )
                }
                .padding(16)
            }
        }
        .navigationTitle("Entry")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func journalCard(for entry: NewJournalEntry) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Circle()
                .fill(colorForEntry(entry))
                .frame(width: 12, height: 12)
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.title.isEmpty ? "(Untitled)" : entry.title)
                    .foregroundStyle(.white)
                    .font(.headline)
                Text("\(entry.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
    }

    private func colorForEntry(_ entry: NewJournalEntry) -> Color {
        let cal = Calendar.current
        let sameDayMoods = moodEntries.filter { cal.isDate($0.date, inSameDayAs: entry.date) }
        guard !sameDayMoods.isEmpty else { return Color.gray.opacity(0.6) }
        // Pick the mood closest in time to the entry
        let closest = sameDayMoods.min(by: { abs($0.date.timeIntervalSince(entry.date)) < abs($1.date.timeIntervalSince(entry.date)) })!
        // Map mood 0..10 to a color similar to Insights orbPreview
        let hue = 0.55 - 0.30 * min(max(Double(closest.mood)/10.0, 0), 1)
        return Color(hue: hue, saturation: 0.8, brightness: 1.0)
    }

    private func saveEntry() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let computedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? String(trimmed.prefix(60)).trimmingCharacters(in: .whitespacesAndNewlines) : title
        let new = NewJournalEntry(date: Date(), title: computedTitle, body: trimmed)
        modelContext.insert(new)
        do {
            try modelContext.save()
            SolenaHaptics.success()
            withAnimation(.spring(duration: 0.3)) {
                // No-op animation to ensure view updates smoothly after insert
            }
            title = ""
            text = ""
            focused = false
        } catch {
            // If saving fails, don't clear the UI so the user doesn't lose the text
            print("Failed to save journal entry: \(error)")
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) { modelContext.delete(entries[index]) }
        try? modelContext.save()
    }

    private func releaseAction() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SolenaHaptics.warning()
        playReleaseHaptic()
        withAnimation(.easeInOut(duration: 0.6)) {
            showReleaseAffirmation = false
        }
        // Capture and clear, then navigate to orb to perform the release animation
        let handoffText = title.isEmpty ? text : title
        UserDefaults.standard.set(false, forKey: "ventCleared")
        UserDefaults.standard.set(handoffText, forKey: "pendingVentText")
        withAnimation(.easeInOut(duration: 0.8)) {
            text = ""
            title = ""
            focused = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NotificationCenter.default.post(name: Notification.Name("SwitchToOrbTab"), object: nil)
            dismiss()
        }
        // Affirmation will be shown from Orb on completion via ventCleared flag
    }

    private func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            hapticsEngine = try CHHapticEngine()
            try hapticsEngine?.start()
        } catch {
            // Ignore haptics failures gracefully
        }
    }

    private func playReleaseHaptic() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7)
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
            let event = CHHapticEvent(eventType: .hapticTransient, parameters: [intensity, sharpness], relativeTime: 0)
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try hapticsEngine?.makePlayer(with: pattern)
            try player?.start(atTime: 0)
        } catch {
            // Ignore haptics failures gracefully
        }
    }
}

private struct SwipeToDeleteJournalRow<Content: View>: View {
    let onDelete: () -> Void
    let open: () -> Void
    @ViewBuilder let content: Content

    @State private var offsetX: CGFloat = 0
    @State private var dragStartOffset: CGFloat = 0
    private let revealWidth: CGFloat = 92

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: onDelete) {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                    Text("Discard")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .frame(width: revealWidth, height: 72)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.red.opacity(0.28))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.red.opacity(0.42), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .opacity(offsetX < -24 ? 1 : 0)

            content
            .contentShape(Rectangle())
            .onTapGesture {
                if offsetX == 0 {
                    open()
                } else {
                    withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.84)) {
                        offsetX = 0
                    }
                }
            }
            .offset(x: offsetX)
            .simultaneousGesture(
                DragGesture()
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        if dragStartOffset == 0 && value.translation == .zero {
                            dragStartOffset = offsetX
                        }
                        let proposed = dragStartOffset + value.translation.width
                        offsetX = min(0, max(-revealWidth, proposed))
                    }
                    .onEnded { value in
                        defer { dragStartOffset = offsetX }
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.84)) {
                            if value.translation.width < -24 {
                                offsetX = -revealWidth
                            } else if value.translation.width > 24 {
                                offsetX = 0
                            } else {
                                offsetX = offsetX < -revealWidth / 2 ? -revealWidth : 0
                            }
                        }
                    }
            )
        }
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: NewJournalEntry.self, NewCheckInEntry.self, configurations: config)
    return NewJournalView().modelContainer(container)
}
