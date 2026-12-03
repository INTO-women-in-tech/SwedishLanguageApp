import Foundation
import Combine
import Speech
import AVFoundation

/// Speech recognition service for lesson voice input (speaking Swedish words).
/// Follows the same audio session pattern as the working call feature in SwedishTutorView,
/// and adds silence detection so a spoken answer is finalised automatically.
final class SpeechRecognitionService: NSObject, ObservableObject, SFSpeechRecognizerDelegate {
    static let shared = SpeechRecognitionService()

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "sv-SE"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private let audioControlQueue = DispatchQueue(label: "app.lesson.speech-recognition", qos: .userInitiated)

    @Published private(set) var isListening = false
    @Published private(set) var transcribedText = ""
    @Published private(set) var recognitionError: String?

    private var silenceTask: Task<Void, Never>?
    private var maximumDurationTask: Task<Void, Never>?
    private var generation = 0

    private override init() {
        super.init()
        speechRecognizer?.delegate = self
    }

    // MARK: - Permissions

    func requestPermission() async -> Bool {
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        return status == .authorized
    }

    func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    /// Requests both speech + microphone access and reports a friendly error if denied.
    func requestPermissions() async -> Bool {
        guard await requestPermission() else {
            await MainActor.run {
                recognitionError = "Tillåt taligenkänning i Inställningar för att öva uttal."
            }
            return false
        }
        guard await requestMicrophonePermission() else {
            await MainActor.run {
                recognitionError = "Tillåt mikrofonåtkomst i Inställningar för att öva uttal."
            }
            return false
        }
        await MainActor.run {
            recognitionError = nil
        }
        return true
    }

    // MARK: - Listening

    func startListening() {
        guard !isListening else { return }

        transcribedText = ""
        recognitionError = nil
        generation += 1
        let currentGeneration = generation

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            recognitionError = "Svensk taligenkänning är inte tillgänglig just nu."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.defaultToSpeaker, .duckOthers]
            )
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            guard !session.currentRoute.inputs.isEmpty else {
                throw NSError(
                    domain: "LessonSpeech",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Mikrofonen är inte tillgänglig."]
                )
            }
        } catch {
            recognitionError = "Kunde inte konfigurera mikrofonen: \(error.localizedDescription)"
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        recognitionRequest = request

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self, self.generation == currentGeneration else { return }

                if let result {
                    let text = result.bestTranscription.formattedString
                    if !text.isEmpty {
                        self.transcribedText = text
                        self.scheduleSilenceStop(generation: currentGeneration)
                    }
                    if result.isFinal {
                        self.stopListening()
                        return
                    }
                }

                if let error {
                    if self.transcribedText.isEmpty {
                        self.recognitionError = "Jag kunde inte höra något. Försök igen."
                        NSLog("Lesson speech recognition error: %@", error.localizedDescription)
                    }
                    self.stopListening()
                }
            }
        }

        let engine = audioEngine
        audioControlQueue.async { [weak self] in
            do {
                let input = engine.inputNode
                do {
                    try input.setVoiceProcessingEnabled(true)
                } catch {
                    NSLog("Could not enable microphone voice processing: %@", error.localizedDescription)
                }

                let format = input.outputFormat(forBus: 0)
                guard format.sampleRate > 0, format.channelCount > 0 else {
                    throw NSError(
                        domain: "LessonSpeech",
                        code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "Mikrofonindata är inte tillgängliga."]
                    )
                }

                input.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
                    request.append(buffer)
                }

                engine.prepare()
                try engine.start()

                Task { @MainActor [weak self] in
                    guard let self, self.generation == currentGeneration else { return }
                    self.isListening = true
                    self.scheduleMaximumDuration(generation: currentGeneration)
                }
            } catch {
                Task { @MainActor [weak self] in
                    guard let self, self.generation == currentGeneration else { return }
                    self.recognitionError = "Kunde inte starta mikrofonen: \(error.localizedDescription)"
                    self.stopListening()
                }
            }
        }
    }

    func stopListening() {
        generation += 1
        silenceTask?.cancel()
        silenceTask = nil
        maximumDurationTask?.cancel()
        maximumDurationTask = nil

        let engine = audioEngine
        audioControlQueue.async {
            if engine.isRunning {
                engine.stop()
            }
            engine.inputNode.removeTap(onBus: 0)
        }

        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Timers

    /// Stops listening once the recogniser has been silent for a moment after hearing something.
    @MainActor
    private func scheduleSilenceStop(generation: Int) {
        silenceTask?.cancel()
        silenceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1_500))
            guard !Task.isCancelled,
                  let self,
                  self.generation == generation,
                  self.isListening,
                  !self.transcribedText.isEmpty else { return }
            self.stopListening()
        }
    }

    /// Safety net in case the recogniser never finalises on its own.
    @MainActor
    private func scheduleMaximumDuration(generation: Int) {
        maximumDurationTask?.cancel()
        maximumDurationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled,
                  let self,
                  self.generation == generation,
                  self.isListening else { return }
            self.stopListening()
        }
    }

    // MARK: - Evaluation

    func evaluateSpokenWord(_ spoken: String, against target: String) -> Bool {
        let spokenNormalized = Self.normalizedSpeech(spoken)
        let targetNormalized = Self.normalizedSpeech(target)
        guard !spokenNormalized.isEmpty, !targetNormalized.isEmpty else { return false }

        if spokenNormalized == targetNormalized { return true }

        let spokenTokens = spokenNormalized.split(separator: " ").map(String.init)
        if spokenTokens.contains(targetNormalized) { return true }

        // Tolerate one small recognition slip on longer words ("fågel" ~ "fogel").
        if targetNormalized.count >= 5 {
            if Self.levenshtein(spokenNormalized, targetNormalized) <= 1 { return true }
            if spokenTokens.contains(where: { Self.levenshtein($0, targetNormalized) <= 1 }) { return true }
        }

        return false
    }

    private static func normalizedSpeech(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
            .lowercased()
            .filter { $0.isLetter || $0.isNumber || $0.isWhitespace }
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let left = Array(lhs)
        let right = Array(rhs)
        if left.isEmpty { return right.count }
        if right.isEmpty { return left.count }

        var previous = Array(0...right.count)
        for (i, leftCharacter) in left.enumerated() {
            var current = [i + 1] + Array(repeating: 0, count: right.count)
            for (j, rightCharacter) in right.enumerated() {
                let cost = leftCharacter == rightCharacter ? 0 : 1
                current[j + 1] = min(
                    previous[j + 1] + 1,
                    current[j] + 1,
                    previous[j] + cost
                )
            }
            previous = current
        }
        return previous[right.count]
    }

    // MARK: - SFSpeechRecognizerDelegate

    nonisolated func speechRecognizer(_ recognizer: SFSpeechRecognizer, didChangeAvailability available: Bool) {
        Task { @MainActor in
            guard !available, self.isListening else { return }
            self.recognitionError = "Taligenkänning blev otillgänglig."
            self.stopListening()
        }
    }
}
