import SwiftUI
import SwiftData

struct NewSupportView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allEntries: [NewCheckInEntry]
    @Query private var allJournalEntries: [NewJournalEntry]

    @AppStorage("orbColorName") private var orbColorName: String = "Blue"
    @AppStorage("increaseGlow") private var increaseGlow: Bool = true
    @AppStorage("animationSpeed") private var animationSpeed: String = "Normal"

    @AppStorage("reduceMotion") private var reduceMotionStore: Bool = false
    @AppStorage("softerVisuals") private var softerVisuals: Bool = false
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    @AppStorage("orbCompanionTheme") private var orbCompanionTheme: String = "Default"
    @AppStorage("backgroundStyle") private var backgroundStyle: String = "Gradient"
    @AppStorage("orbColorRGBA") private var orbColorRGBA: String = ""
    @AppStorage("showTabBarPreference") private var showTabBarPreference: Bool = false

    @State private var showCompanionPicker: Bool = false
    @State private var showClearDataConfirm: Bool = false
    @State private var showBackgroundPicker: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                SolenaScreenBackground()

                ScrollView {
                    VStack(spacing: 20) {
                        // 1) Support & Safety
                        supportSafetyCard

                        // 2) Personalisation
                        personalisationCard

                        // 3) Preferences
                        preferencesCard

                        // 4) About & Data
                        aboutDataCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                }
            }
            .navigationTitle("Support")
            .sheet(isPresented: $showCompanionPicker) {
                NavigationStack { companionPicker }
            }
            .sheet(isPresented: $showBackgroundPicker) {
                NavigationStack { backgroundPicker }
            }
            .confirmationDialog("Clear all data?", isPresented: $showClearDataConfirm, titleVisibility: .visible) {
                Button("Clear all data", role: .destructive) {
                    for entry in allEntries {
                        modelContext.delete(entry)
                    }
                    for j in allJournalEntries {
                        modelContext.delete(j)
                    }
                    try? modelContext.save()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will remove your locally stored entries. This action can’t be undone.")
            }
        }
    }

    private var supportSafetyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Support & Safety")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text("If you need support right now, these options can help.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))

            VStack(spacing: 12) {
                LinkButton(title: "Samaritans", subtitle: "24/7 listening support", url: URL(string: "https://www.samaritans.org/")!)
                LinkButton(title: "NHS 111", subtitle: "Non-emergency medical help", url: URL(string: "https://www.nhs.uk/nhs-services/111/")!)
                Button {
                    if let url = URL(string: "tel://999") { UIApplication.shared.open(url) }
                } label: {
                    glassRowContent(icon: "phone.fill", title: "Emergency services", subtitle: "Dial 999 (UK)")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(cardStroke)
    }

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preferences")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text("Adjust how Solena feels.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))

            VStack(spacing: 10) {
                Toggle(isOn: $reduceMotionStore) { toggleLabel(title: "Reduce motion", subtitle: "Reduces animation intensity") }
                Divider().background(Color.white.opacity(0.12))
                Toggle(isOn: $showTabBarPreference) { toggleLabel(title: "Show Tab Bar", subtitle: "Keep the tab bar visible") }
                Divider().background(Color.white.opacity(0.12))
                Toggle(isOn: $softerVisuals) { toggleLabel(title: "Softer visuals", subtitle: "Reduces glow/contrast intensity") }
                Divider().background(Color.white.opacity(0.12))
                Toggle(isOn: $hapticFeedbackEnabled) { toggleLabel(title: "Haptic feedback", subtitle: "Gentle taps for interactions") }
            }
            .tint(Color.cyan)
        }
        .padding(16)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(cardStroke)
    }

    private var personalisationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Personalisation")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text("Make Solena feel more like you.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))

            Button { showCompanionPicker = true } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Image(systemName: "sparkles")
                            .foregroundStyle(.white)
                            .font(.headline.weight(.semibold))
                    }
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Companion / Theme")
                            .foregroundStyle(.white)
                            .font(.headline)
                        Text({
                            switch orbCompanionTheme {
                            case "Default": return "Default orb (Calm presence)"
                            case "Robot": return "Robot orb"
                            default: return orbCompanionTheme
                            }
                        }())
                            .foregroundStyle(.white.opacity(0.75))
                            .font(.subheadline)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.7))
                        .font(.subheadline.weight(.semibold))
                }
                .padding(12)
                .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
            }
            .buttonStyle(.plain)

            Button { showBackgroundPicker = true } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Image(systemName: "photo.on.rectangle")
                            .foregroundStyle(.white)
                            .font(.headline.weight(.semibold))
                    }
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Background")
                            .foregroundStyle(.white)
                            .font(.headline)
                        Text(backgroundSubtitle)
                            .foregroundStyle(.white.opacity(0.75))
                            .font(.subheadline)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.7))
                        .font(.subheadline.weight(.semibold))
                }
                .padding(12)
                .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                Text("Orb Color")
                    .font(.headline)
                    .foregroundStyle(.white)
                HStack(spacing: 12) {
                    ColorPicker("Choose", selection: Binding(
                        get: {
                            if let c = parseRGBA(orbColorRGBA) { return c }
                            return Color(hue: 0.58, saturation: 0.55, brightness: 1.0)
                        },
                        set: { newColor in
                            orbColorRGBA = rgbaString(newColor)
                        }
                    ))
                    .labelsHidden()
                    Button("Reset") {
                        orbColorRGBA = ""
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(12)
            .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
        }
        .padding(16)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(cardStroke)
    }

    private var companionPicker: some View {
        ScrollView {
            VStack(spacing: 12) {
                companionRow(title: "Default orb (Calm presence)", selected: orbCompanionTheme == "Default", subtitle: nil) {
                    updateCompanionTheme("Default")
                }
                companionRow(title: "Robot orb", selected: orbCompanionTheme == "Robot", subtitle: "Cute robot companion") {
                    updateCompanionTheme("Robot")
                }
                companionRow(title: "Nature orb", selected: orbCompanionTheme == "Nature", subtitle: "Coming soon") {
                    updateCompanionTheme("Nature")
                }
            }
            .padding(16)
        }
        .background(LinearGradient(colors: [Color.black.opacity(0.95), Color.black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
        .navigationTitle("Companion / Theme")
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private var backgroundPicker: some View {
        ScrollView {
            VStack(spacing: 12) {
                backgroundRow(title: "Default", selected: backgroundStyle == "Gradient", subtitle: "Dark gradient") {
                    updateBackgroundStyle("Gradient")
                }
                backgroundRow(title: "Factory", selected: backgroundStyle == "Factory", subtitle: "Uses your factory PNG") {
                    updateBackgroundStyle("Factory")
                }
                backgroundRow(title: "Nature", selected: backgroundStyle == "Nature", subtitle: "Reserved for future art") {
                    updateBackgroundStyle("Nature")
                }
            }
            .padding(16)
        }
        .background(LinearGradient(colors: [Color.black.opacity(0.95), Color.black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
        .navigationTitle("Background")
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private var aboutDataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About & Data")
                .font(.title2.bold())
                .foregroundStyle(.white)

            glassInfoRow(title: "About the app", message: "Solena provides calming tools and gentle reflection to support mental wellbeing. It isn’t a replacement for professional care.")
            glassInfoRow(title: "Why these tools help", message: "Simple breathing, grounding, and reflection practices can calm the nervous system and build resilience.")
            glassInfoRow(title: "Your data", message: "Your entries are stored locally on your device. We respect your privacy.")

            Button(role: .destructive) {
                showClearDataConfirm = true
            } label: {
                HStack {
                    Spacer()
                    Text("Clear all data")
                        .font(.headline)
                    Spacer()
                }
                .padding(12)
                .background(Color.red.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(cardStroke)
    }

    // MARK: - Components

    private var cardBackground: some ShapeStyle {
        LinearGradient(colors: [Color.cyan.opacity(0.35), Color.blue.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var cardStroke: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
    }

    private func glassRowContent(icon: String, title: String, subtitle: String? = nil) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: icon)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(.white)
                    .font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .foregroundStyle(.white.opacity(0.75))
                        .font(.subheadline)
                }
            }
            Spacer()
        }
        .padding(12)
        .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
    }

    private func toggleLabel(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.white).font(.headline)
            Text(subtitle).foregroundStyle(.white.opacity(0.75)).font(.subheadline)
        }
    }

    private func companionRow(title: String, selected: Bool, subtitle: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.white)
                    if let subtitle {
                        Text(subtitle)
                            .foregroundStyle(.white.opacity(0.7))
                            .font(.footnote)
                    }
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.12 : 0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(selected ? 0.26 : 0.12), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func backgroundRow(title: String, selected: Bool, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .foregroundStyle(.white.opacity(0.7))
                        .font(.footnote)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.12 : 0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(selected ? 0.26 : 0.12), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var backgroundSubtitle: String {
        switch backgroundStyle {
        case "Factory":
            return "Factory background"
        case "Nature":
            return "Nature background"
        default:
            return "Dark gradient"
        }
    }

    private func updateCompanionTheme(_ theme: String) {
        SolenaHaptics.selection()
        guard orbCompanionTheme != theme else {
            showCompanionPicker = false
            return
        }
        orbCompanionTheme = theme
        DispatchQueue.main.async {
            showCompanionPicker = false
        }
    }

    private func updateBackgroundStyle(_ style: String) {
        SolenaHaptics.selection()
        guard backgroundStyle != style else {
            showBackgroundPicker = false
            return
        }
        backgroundStyle = style
        DispatchQueue.main.async {
            showBackgroundPicker = false
        }
    }

    private struct LinkButton: View {
        let title: String
        let subtitle: String
        let url: URL
        var body: some View {
            Link(destination: url) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Image(systemName: "link")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .foregroundStyle(.white)
                            .font(.headline)
                        Text(subtitle)
                            .foregroundStyle(.white.opacity(0.75))
                            .font(.subheadline)
                    }
                    Spacer()
                }
                .padding(12)
                .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
            }
            .buttonStyle(.plain)
        }
    }

    private func glassInfoRow(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(12)
        .background(LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
    }

    private func rgbaString(_ color: Color) -> String {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return "" }
        return "\(Double(r)),\(Double(g)),\(Double(b)),\(Double(a))"
    }
    private func parseRGBA(_ s: String) -> Color? {
        let comps = s.split(separator: ",").compactMap { Double($0) }
        guard comps.count == 4 else { return nil }
        return Color(.sRGB, red: comps[0], green: comps[1], blue: comps[2], opacity: comps[3])
    }
}

#Preview { NewSupportView() }
