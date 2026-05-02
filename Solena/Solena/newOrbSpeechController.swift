import Foundation
import AVFoundation
import Speech
import UIKit
import Combine
import SwiftUI

@MainActor
final class OrbSpeechController: ObservableObject {
    @Published var isListening: Bool = false
    @Published var transcript: String = ""
    @Published var authorizationState: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    @Published var microphoneAuthorized: Bool = false
    @Published var lastError: String? = nil
    @Published var isProcessingFinal: Bool = false
    @Published var isMuted: Bool = false
    @Published var isShowingReply: Bool = false

    @Published var isAutoPausing: Bool = false
    @Published var isFinalized: Bool = false
    var onFinalTranscript: ((String) -> Void)? = nil

    // Intent + Action routing
    var intentRouter: OrbIntentRouting = RuleBasedOrbIntentRouter()
    var actionRouter: OrbActionRouting = RuleBasedOrbActionRouter()
    // Control auto-opening behavior for strong intents
    var autoOpenStrongIntents: Bool = true

    // Added pendingAction for deferred action execution
    @Published var pendingAction: OrbAction? = nil
    @Published var pendingCategory: OrbIntent? = nil
    @Published var lastSuggestedText: String? = nil

    private let audioEngine = AVAudioEngine()
    private var speechRecognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: Locale.current.identifier))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var isStopping: Bool = false

    private var silenceAfterLastWordSeconds: TimeInterval = 1.4
    private var autoMuteGraceSeconds: TimeInterval = 1.0
    private var debounceWorkItem: DispatchWorkItem?
    private var lastCommittedTranscript: String = ""
    private var lastFinalizeAt: Date = .distantPast

    private var lastPartialAt: Date = .distantPast
    private var hardCapWorkItem: DispatchWorkItem?
    private let hardCapSeconds: TimeInterval = 3.0
    
    private var lastFinalUtterance: String = ""
    private var rearmAt: Date = .distantPast

    // Reply service and state
    var replyService: OrbReplyServicing = OrbReplyService()
    var useMockReplies: Bool = false // set true to use MockOrbReplyService
    private var isReplyInFlight: Bool = false

    // Last routed result (for UI bindings if needed)
    @Published var lastIntent: OrbIntent = .unknown
    @Published var lastDetectedIntent: OrbIntent = .unknown
    @Published var lastAction: OrbAction? = nil

    // Force a fresh recognition session: tear down and rebuild
    private func ensureFreshRecognitionSession() {
        // Tear down
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        // Rebuild
        setupRecognitionSession()
    }

    // Remove audio tap and stop engine without touching the recognition task
    private func removeAudioCapture() {
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
    }

    // Attach audio tap and start engine if not muted and task exists
    private func attachAudioCaptureIfNeeded() {
        guard !isMuted else { return }
        guard recognitionRequest != nil else { return }
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }
        if !audioEngine.isRunning {
            do { try audioEngine.start() } catch { lastError = "Audio engine failed: \(error.localizedDescription)" }
        }
    }

    // Helper to set up recognition task and audio capture if allowed
    private func setupRecognitionSession() {
        // If already have a task, don't recreate
        if recognitionTask != nil { return }
        guard let recognizer = speechRecognizer, recognizer.isAvailable else { return }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            if let result = result {
                let newText = result.bestTranscription.formattedString
                Task { @MainActor in
                    let newTrimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
                    // Only update the on-screen text when there is actual speech content.
                    if !newTrimmed.isEmpty {
                        // Ignore immediate echo of the last final utterance when a new session starts
                        let sinceRearm = Date().timeIntervalSince(self.rearmAt)
                        let isEcho = (newTrimmed == self.lastFinalUtterance) || (sinceRearm < 1.0 && (newTrimmed == self.lastFinalUtterance || newTrimmed.hasPrefix(self.lastFinalUtterance + " ")))
                        if !isEcho {
                            if newText != self.transcript {
                                self.isShowingReply = false
                                self.transcript = newText
                                self.lastPartialAt = Date()
                                self.scheduleAutoPause()
                                self.scheduleHardCap()
                            }
                        }
                    }
                    if result.isFinal && !self.isStopping {
                        self.cancelDebounce()
                        self.cancelHardCap()
                        self.finalizeTranscript()
                    }
                }
            }
            if let error = error {
                Task { @MainActor in
                    let nsError = error as NSError
                    // Suppress all errors that arise during our own transitions
                    if self.isStopping || self.isFinalized || self.isAutoPausing || self.isMuted {
                        return
                    }
                    // 216 is the cancellation code; ignore silently
                    if nsError.code == 216 { return }
                    // Surface other errors
                    self.lastError = error.localizedDescription
                    // Do not auto-stop here; allow UI to decide, and we may rearm session later
                }
            }
        }
        // Attach audio only if not muted
        attachAudioCaptureIfNeeded()
    }

    func requestPermissions() async {
        // Request microphone
        let micGranted: Bool
        if #available(iOS 17.0, *) {
            micGranted = await AVAudioApplication.requestRecordPermission()
        } else {
            micGranted = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    cont.resume(returning: granted)
                }
            }
        }
        microphoneAuthorized = micGranted
        // Request speech
        let status = await withCheckedContinuation { (cont: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { s in cont.resume(returning: s) }
        }
        authorizationState = status
    }

    func toggleListening() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if isListening {
            lastError = nil
            cancelDebounce()
            isProcessingFinal = false
            isMuted = false
            stopListening()
        } else {
            isFinalized = false
            isAutoPausing = false
            isProcessingFinal = false
            isMuted = false
            lastCommittedTranscript = ""
            // Removed: isShowingReply = false
            startListening()
        }
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        guard isListening else { return }
        if muted {
            removeAudioCapture()
        } else {
            // If we have no active task (e.g., after finalize), rebuild; otherwise just attach audio
            if recognitionTask == nil {
                ensureFreshRecognitionSession()
            }
            attachAudioCaptureIfNeeded()
        }
    }

    func startListening() {
        guard microphoneAuthorized else { lastError = "Microphone permission not granted"; return }
        guard authorizationState == .authorized else { lastError = "Speech recognition permission not granted"; return }

        if recognitionTask != nil {
            // Safety: tear down any stale task before starting a new session
            recognitionRequest?.endAudio()
            recognitionTask?.cancel()
            recognitionTask = nil
            recognitionRequest = nil
        }

        isStopping = false
        isFinalized = false
        isAutoPausing = false
        isProcessingFinal = false
        cancelDebounce()
        lastCommittedTranscript = transcript
        // Removed: isShowingReply = false
        // Keep the last reply visible until new speech arrives
        isListening = true
        lastError = nil

        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            lastError = "Audio session error: \(error.localizedDescription)"; isListening = false; return
        }

        // Set up recognition task and audio capture
        setupRecognitionSession()

        attachAudioCaptureIfNeeded()
        if isMuted { removeAudioCapture() }
    }

    func stopListening() {
        cancelDebounce()
        if !isListening && recognitionTask == nil && !audioEngine.isRunning { return }
        if isStopping { return }
        isStopping = true
        isAutoPausing = false
        isMuted = false
        // Stop audio engine and remove tap
        removeAudioCapture()
        // End recognition cleanly
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        // Update state
        isListening = false
        // Deactivate audio session for other apps
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func cancelDebounce() {
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
    }

    private func scheduleAutoPause() {
        cancelDebounce()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self = self, self.isListening, !self.isFinalized, !self.isStopping else { return }
                self.beginAutoPause()
            }
        }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + silenceAfterLastWordSeconds, execute: work)
    }

    private func beginAutoPause() {
        guard !isAutoPausing, !isStopping, !isFinalized else { return }
        isAutoPausing = true
        // Disable further input by stopping engine but keep UI as listening
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        // Ignore any late partials; after grace, finalize unconditionally unless a true final already occurred
        let grace = autoMuteGraceSeconds
        DispatchQueue.main.asyncAfter(deadline: .now() + grace) { [weak self] in
            guard let self = self else { return }
            if self.isFinalized || self.isStopping { return }
            self.finalizeTranscript()
            self.cancelHardCap()
        }
    }

    private func scheduleHardCap() {
        hardCapWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if self.isStopping || self.isFinalized { return }
            // Force finalize even if recognizer never delivered a true final
            self.finalizeTranscript()
        }
        hardCapWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + hardCapSeconds, execute: work)
    }

    private func cancelHardCap() {
        hardCapWorkItem?.cancel()
        hardCapWorkItem = nil
    }
    
    // MARK: - Confirmation helpers
    private func normalizeForYesNo(_ s: String) -> String {
        var t = s.lowercased()
        t = t.replacingOccurrences(of: "\u{2019}", with: "'")
        t = t.replacingOccurrences(of: "\u{2018}", with: "'")
        t = t.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == " " ? Character($0) : " " }.reduce("") { $0 + String($1) }
        while t.contains("  ") { t = t.replacingOccurrences(of: "  ", with: " ") }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func classifyYesNo(_ text: String) -> (isYes: Bool, isNo: Bool) {
        let trimmed = normalizeForYesNo(text)
        let yesWords = [
            "yes","yes please","ok","okay","alright","sure","please do","please","go ahead","do it","open it","yep","yeah","yup","affirmative","go for it"
        ]
        let noWords = [
            "no","nope","not now","not right now","don’t","dont","nah","no thanks","not really","maybe later","another time","cancel","stop","please don’t","please dont"
        ]
        func containsWord(_ hay: String, _ word: String) -> Bool { (" " + hay + " ").contains(" " + word + " ") }
        let isYes = yesWords.contains { containsWord(trimmed, $0) }
        let isNo = noWords.contains { containsWord(trimmed, $0) }
        return (isYes, isNo)
    }
    
    private func shortName(for action: OrbAction) -> String {
        switch action {
        case .openPanic: return "Panic"
        case .openBreathing: return "Breathing"
        case .openGrounding: return "Grounding"
        case .openCalmMenu: return "Calm Menu"
        case .openJournal: return "Vent"
        case .openUplift: return "Quick Calm"
        case .openInsights: return "Insights"
        case .openSettings: return "Settings"
        }
    }
    
    private func acknowledgement(for action: OrbAction) -> String {
        switch action {
        case .openPanic: return "Okay. Opening Panic now—stay with the rhythm."
        case .openBreathing: return "Okay. Opening Breathing now."
        case .openGrounding: return "Okay. Opening Grounding now."
        case .openCalmMenu: return "Okay. Opening Calm Menu now."
        case .openJournal: return "Okay. Opening Vent now."
        case .openUplift: return "Okay. Opening Quick Calm now."
        case .openInsights: return "Okay. Opening Insights now."
        case .openSettings: return "Okay. Opening Settings now."
        }
    }

    private func setDetectedIntent(_ intent: OrbIntent) {
        lastIntent = intent
        lastDetectedIntent = intent
    }

    private func clearPendingSuggestion() {
        pendingAction = nil
        pendingCategory = nil
        lastSuggestedText = nil
        lastAction = nil
    }

    @discardableResult
    func processUserInput(_ input: String, source: String) -> Bool {
        let raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return false }

        let normalized = normalizeForYesNo(raw)

        if let pending = pendingAction {
            let confirmation = classifyYesNo(raw)
            print("[DEBUG][Orb][\(source)] confirmation pendingAction=\(String(describing: pending)) yes=\(confirmation.isYes) no=\(confirmation.isNo)")

            if confirmation.isYes {
                print("[DEBUG][Orb][\(source)] confirmationResult=yes")
                actionRouter.perform(pending)
                transcript = acknowledgement(for: pending)
                isShowingReply = true
                clearPendingSuggestion()
                print("[DEBUG][Orb][\(source)] finalActionExecuted=\(String(describing: pending))")
                return true
            }

            if confirmation.isNo {
                print("[DEBUG][Orb][\(source)] confirmationResult=no")
                clearPendingSuggestion()
                transcript = "No problem. We can try breathing, grounding, or vent whenever you want."
                isShowingReply = true
                print("[DEBUG][Orb][\(source)] pendingActionCleared")
                return true
            }

            print("[DEBUG][Orb][\(source)] confirmationResult=unclear pendingAction=\(String(describing: pending))")
            transcript = "Just to check, do you want me to open \(shortName(for: pending))?"
            isShowingReply = true
            return true
        }

        let routed = intentRouter.route(raw)
        setDetectedIntent(routed.intent)
        lastAction = routed.action
        print("[DEBUG][Orb][\(source)] detectedIntent=\(String(describing: routed.intent)) pendingActionBefore=\(String(describing: pendingAction)) suggestedAction=\(String(describing: routed.action)) raw=\"\(raw)\" normalized=\"\(normalized)\"")

        let isDirectCommand: Bool = {
            if case .openScreen(_) = routed.intent { return true }
            return false
        }()
        let isPanic = routed.intent == .panic

        if isPanic {
            let action = routed.action ?? .openPanic
            actionRouter.perform(action)
            transcript = acknowledgement(for: action)
            isShowingReply = true
            clearPendingSuggestion()
            print("[DEBUG][Orb][\(source)] finalActionExecuted=\(String(describing: action))")
            return true
        }

        if isDirectCommand, let action = routed.action {
            actionRouter.perform(action)
            transcript = acknowledgement(for: action)
            isShowingReply = true
            clearPendingSuggestion()
            print("[DEBUG][Orb][\(source)] finalActionExecuted=\(String(describing: action))")
            return true
        }

        transcript = routed.reply
        isShowingReply = true
        pendingAction = routed.action
        pendingCategory = routed.intent
        lastSuggestedText = raw
        print("[DEBUG][Orb][\(source)] pendingAction=\(String(describing: pendingAction)) lastDetectedIntent=\(String(describing: lastDetectedIntent))")
        return true
    }

    private func finalizeTranscript() {
        if isFinalized { return }
        isFinalized = true
        cancelDebounce()
        cancelHardCap()
        let now = Date()
        if now.timeIntervalSince(lastFinalizeAt) < 0.5 {
            print("[Speech] Skipping finalize: debounced")
            return
        }
        lastFinalizeAt = now
        
        let final = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        print("[Speech] Finalize begin: \"\(transcript)\"")
        print("[Speech] Final text raw=\"\(final)\"")

        isAutoPausing = false
        // Stop capturing audio immediately to freeze input while we finalize
        removeAudioCapture()

        if final.isEmpty {
            // Nothing meaningful to route; clear and re-arm
            transcript = ""
            if isListening {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                    guard let self = self else { return }
                    self.isFinalized = false
                    self.ensureFreshRecognitionSession()
                    self.attachAudioCaptureIfNeeded()
                }
            }
            return
        }

        if final == lastCommittedTranscript {
            // Duplicate final; ignore and re-arm
            if isListening {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                    guard let self = self else { return }
                    self.isFinalized = false
                    self.ensureFreshRecognitionSession()
                    self.attachAudioCaptureIfNeeded()
                }
            }
            return
        }

        lastCommittedTranscript = final
        lastFinalUtterance = final

        // End current recognition
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil

        _ = processUserInput(final, source: "speech")

        if isListening {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self = self else { return }
                self.isFinalized = false
                self.rearmAt = Date()
                self.ensureFreshRecognitionSession()
                self.attachAudioCaptureIfNeeded()
            }
        }
        return
    }
}
