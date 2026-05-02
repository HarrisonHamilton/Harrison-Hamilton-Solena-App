import SwiftUI
import AVFoundation

struct NewStoryReaderView: View {
    let story: Story
    @ObservedObject var favs: FavouritesStore

    @Environment(\.dismiss) private var dismiss

    enum FontSize: String, CaseIterable, Identifiable { case small = "Small", medium = "Medium", large = "Large"; var id: String { rawValue } }
    @State private var fontSize: FontSize = .medium
    @State private var readingMode: Bool = false

    @State private var synthesizer = AVSpeechSynthesizer()
    @State private var isSpeaking: Bool = false
    @State private var isPaused: Bool = false
    @State private var selectedVoiceID: String = ""
    @State private var speechRate: Float = AVSpeechUtteranceDefaultSpeechRate
    @State private var speechPitch: Float = 1.0
    @State private var currentParagraphIndex: Int? = nil
    @State private var speechDelegate: SpeechDelegate? = nil

    var body: some View {
        ZStack {
            SolenaScreenBackground()

            VStack(alignment: .leading, spacing: 16) {
                // Header
                VStack(alignment: .leading, spacing: 6) {
                    Text(story.title)
                        .font(.title.bold())
                        .foregroundStyle(.white)
                    HStack(spacing: 10) {
                        Text(story.category)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                        Text("\(story.estimatedMinutes) min")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                        if let source = story.sourceNote {
                            Text(source)
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)

                // Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(paragraphs.indices, id: \.self) { idx in
                            let p = paragraphs[idx]
                            Text(p)
                                .foregroundStyle(.white)
                                .font(fontForSize)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 2)
                                .background(readingMode && idx == (currentParagraphIndex ?? 0) ? Color.white.opacity(0.08) : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                // Controls
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        if !isSpeaking {
                            Button {
                                activateAudioSession()
                                let voice = AVSpeechSynthesisVoice(identifier: selectedVoiceID) ?? AVSpeechSynthesisVoice(language: "en-GB") ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
                                let utterance = AVSpeechUtterance(string: story.content)
                                utterance.voice = voice
                                utterance.rate = AVSpeechUtteranceDefaultSpeechRate
                                utterance.pitchMultiplier = speechPitch
                                currentParagraphIndex = 0
                                synthesizer.speak(utterance)
                                isSpeaking = true
                                isPaused = false
                                readingMode = true
                            } label: {
                                Label("Start", systemImage: "play.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(SolenaPrimaryButtonStyle())
                        } else if isPaused {
                            Button {
                                if synthesizer.isPaused { synthesizer.continueSpeaking(); isPaused = false }
                            } label: {
                                Label("Resume", systemImage: "playpause.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(SolenaPrimaryButtonStyle())
                        } else {
                            Button {
                                if synthesizer.isSpeaking { synthesizer.pauseSpeaking(at: .word); isPaused = true }
                            } label: {
                                Label("Pause", systemImage: "pause.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(SolenaPrimaryButtonStyle())
                        }

                        Spacer()

                        Button {
                            synthesizer.stopSpeaking(at: .immediate)
                            isSpeaking = false
                            isPaused = false
                            readingMode = false
                            deactivateAudioSession()
                        } label: {
                            Label("Stop", systemImage: "stop.fill")
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(SolenaSecondaryButtonStyle())
                    }

                    VStack(spacing: 10) {
                        HStack {
                            Button {
                                favs.toggle(id: story.id)
                            } label: {
                                Label(favs.isFavourite(id: story.id) ? "Saved" : "Save", systemImage: favs.isFavourite(id: story.id) ? "heart.fill" : "heart")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(SolenaSecondaryButtonStyle())
                            Spacer()
                            HStack(spacing: 8) {
                                Text("Font").foregroundStyle(.white.opacity(0.8))
                                Picker("Font size", selection: $fontSize) {
                                    ForEach(FontSize.allCases) { s in
                                        Text(s.rawValue).tag(s)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(maxWidth: 240)
                            }
                        }
                        HStack {
                            Text("Voice").foregroundStyle(.white.opacity(0.8))
                            Picker("Voice", selection: $selectedVoiceID) {
                                ForEach(voiceOptions, id: \.identifier) { v in
                                    Text("\(v.name) (\(v.language)\(v.quality == .enhanced ? " • Enhanced" : ""))").tag(v.identifier)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(.white)
                            Spacer()
                        }
                        HStack(spacing: 12) {
                            Text("Rate").foregroundStyle(.white.opacity(0.8))
                            Slider(value: Binding(get: { Double(speechRate) }, set: { speechRate = Float($0) }), in: 0.35...0.65)
                            Text(String(format: "%.2f", speechRate))
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        HStack(spacing: 12) {
                            Text("Pitch").foregroundStyle(.white.opacity(0.8))
                            Slider(value: Binding(get: { Double(speechPitch) }, set: { speechPitch = Float($0) }), in: 0.8...1.2)
                            Text(String(format: "%.2f", speechPitch))
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }

                    Button {
                        dismiss()
                    } label: {
                        Label("Back to list", systemImage: "chevron.left")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(SolenaSecondaryButtonStyle())
                }
                .padding(.horizontal)
                .padding(.bottom)
                .padding(.top, 6)
                .solenaPanel()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear {
            if selectedVoiceID.isEmpty { selectedVoiceID = defaultVoiceID() }
            if speechDelegate == nil {
                let d = SpeechDelegate()
                d.onRange = { range in
                    let idx = paragraphIndex(for: range.location)
                    currentParagraphIndex = idx
                }
                d.onFinish = {
                    isSpeaking = false
                    isPaused = false
                    readingMode = false
                    currentParagraphIndex = nil
                    deactivateAudioSession()
                }
                speechDelegate = d
                synthesizer.delegate = d
            }
        }
        .onDisappear {
            synthesizer.stopSpeaking(at: .immediate)
            isSpeaking = false
            isPaused = false
            deactivateAudioSession()
        }
    }

    private var paragraphs: [String] {
        story.content.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private var fontForSize: Font {
        switch fontSize {
        case .small: return .system(size: 15)
        case .medium: return .system(size: 18)
        case .large: return .system(size: 22)
        }
    }
    
    private func paragraphIndex(for location: Int) -> Int {
        let parts = story.content.components(separatedBy: "\n\n")
        var pos = 0
        for (i, p) in parts.enumerated() {
            let len = (p as NSString).length
            if location < pos + len { return i }
            pos += len + 2 // account for the two newlines between paragraphs
        }
        return max(0, parts.count - 1)
    }

    private func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.duckOthers])
        try? session.setActive(true, options: [])
    }
    
    private func deactivateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }
    
    private var voiceOptions: [AVSpeechSynthesisVoice] {
        let all = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") }
        let enhanced = all.filter { $0.quality == .enhanced }
        let source = enhanced.isEmpty ? all : enhanced
        return source.sorted { a, b in
            if a.quality != b.quality { return a.quality.rawValue > b.quality.rawValue }
            if a.language != b.language { return a.language < b.language }
            return a.name < b.name
        }
    }

    private func defaultVoiceID() -> String {
        if let v = voiceOptions.first(where: { $0.language == "en-GB" && $0.quality == .enhanced }) { return v.identifier }
        if let v = voiceOptions.first(where: { $0.language == "en-GB" }) { return v.identifier }
        if let v = voiceOptions.first(where: { $0.language == AVSpeechSynthesisVoice.currentLanguageCode() }) { return v.identifier }
        return voiceOptions.first?.identifier ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())?.identifier ?? ""
    }
}
final class SpeechDelegate: NSObject, AVSpeechSynthesizerDelegate {
    var onRange: ((NSRange) -> Void)?
    var onFinish: (() -> Void)?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        onRange?(characterRange)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onFinish?()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        onFinish?()
    }
}
