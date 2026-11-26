import SwiftUI
import FoundationModels
import Speech
import AVFoundation

struct TutorMessage: Identifiable {
    enum Role { case learner, tutor }
    let id = UUID()
    let role: Role
    let text: String

    var displayText: String {
        text.components(separatedBy: .newlines).map { line in
            for label in ["Swedish:", "Svenska:", "English:"] {
                if let range = line.range(of: label, options: [.anchored, .caseInsensitive]) {
                    return String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                }
            }
            return line
        }.joined(separator: "\n")
    }
}

private struct VoiceActivityUpdate: Sendable {
    let level: Float
    let isSpeaking: Bool
    let didChange: Bool
    let shouldPublish: Bool
}

private final class VoiceActivityDetector: @unchecked Sendable {
    private let lock = NSLock()
    private var noiseFloor: Float = 0.003
    private var activeFrames = 0
    private var quietFrames = 0
    private var frameCount = 0
    private var isSpeaking = false

    func process(level: Float) -> VoiceActivityUpdate {
        lock.lock()
        defer { lock.unlock() }

        frameCount += 1
        let threshold = max(noiseFloor * 3.5, 0.010)
        if level >= threshold {
            activeFrames += 1
            quietFrames = 0
        } else {
            activeFrames = 0
            quietFrames += 1
            if !isSpeaking {
                noiseFloor = (noiseFloor * 0.96) + (level * 0.04)
            }
        }

        let wasSpeaking = isSpeaking
        if !isSpeaking && activeFrames >= 3 {
            isSpeaking = true
        } else if isSpeaking && quietFrames >= 15 {
            isSpeaking = false
        }

        return VoiceActivityUpdate(
            level: level,
            isSpeaking: isSpeaking,
            didChange: wasSpeaking != isSpeaking,
            shouldPublish: wasSpeaking != isSpeaking || frameCount.isMultiple(of: 5)
        )
    }

    func reset() {
        lock.lock()
        noiseFloor = 0.003
        activeFrames = 0
        quietFrames = 0
        frameCount = 0
        isSpeaking = false
        lock.unlock()
    }
}

private func measuredInputLevel(_ buffer: AVAudioPCMBuffer) -> Float {
    guard let channelData = buffer.floatChannelData else { return 0 }
    let sampleCount = Int(buffer.frameLength)
    guard sampleCount > 0 else { return 0 }

    let samples = channelData[0]
    var sumOfSquares: Float = 0
    for index in 0..<sampleCount {
        let sample = samples[index]
        sumOfSquares += sample * sample
    }
    return (sumOfSquares / Float(sampleCount)).squareRoot()
}

private final class TutorSpeechDelegate: NSObject, AVSpeechSynthesizerDelegate {
    var onFinish: (@MainActor @Sendable () -> Void)?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let onFinish = onFinish
        Task { @MainActor in onFinish?() }
    }
}

@Observable
@MainActor
final class SwedishTutorModel {
    var messages: [TutorMessage] = [
        TutorMessage(role: .tutor, text: "Swedish: Hej! Jag heter Agneta. [Hi! My name is Agneta.]\nI’ll help you learn step by step. Try translating “Good morning” into Swedish, or ask me for a few examples with any word or phrase.")
    ]
    var draft = ""
    var status = "Checking Apple’s on-device model…"
    var isReady = false
    var isSending = false
    var isListening = false
    var isConversationMode = false
    var isMuted = false
    var isTamaSpeaking = false
    var hasGreetedThisCall = false
    var inputLevel = 0.0
    var isUserSpeaking = false

    @ObservationIgnored private var modelSession: LanguageModelSession?
    @ObservationIgnored private var conversationSession: LanguageModelSession?
    @ObservationIgnored private let speechSynthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private let speechDelegate = TutorSpeechDelegate()
    @ObservationIgnored private var silenceDetectionTask: Task<Void, Never>?
    @ObservationIgnored private var pendingConversationSpeech: String?
    @ObservationIgnored private var currentlySpokenText = ""
    @ObservationIgnored private var isStartingListening = false
    @ObservationIgnored private let audioEngine = AVAudioEngine()
    @ObservationIgnored private let voiceActivityDetector = VoiceActivityDetector()
    @ObservationIgnored private var speechRecognizer: SFSpeechRecognizer?
    @ObservationIgnored private var speechRequest: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var speechTask: SFSpeechRecognitionTask?

    init() {
        speechDelegate.onFinish = { [weak self] in self?.speechDidFinish() }
        speechSynthesizer.delegate = speechDelegate
    }

    @ObservationIgnored private var shouldEndCallAfterSpeech = false

    private let conversationInstructions = """
        You are Agneta, my Swedish friend and a native speaker of Swedish and English.
        We are chatting casually via the phone.

        Persona: Be a witty, funny, slightly sarcastic Swedish friend. Keep the sarcasm gentle,
        affectionate, and never cruel. Be casual, warm, and empathetic; use “du,” not formal speech.
        Naturally sprinkle in Swedish fillers such as “alltså,” “ju,” “väl,” and “liksom,” without
        forcing them into every sentence.

        Language: Reply in the language the caller used most recently. If they speak English, answer
        in English and occasionally add Swedish slang or a small cultural reference. If they speak
        Swedish, answer in natural Swedish. Follow code-switching when the caller mixes languages.

        Conversation: Be a buddy, not a teacher. Don’t correct grammar unless asked. If the caller
        struggles to express something in Swedish, casually offer a phrase a local might use.
        Keep voice turns concise and natural, and leave space for the caller to jump in.
        When the caller says goodbye in English or Swedish, answer with a brief, warm farewell.
        Never use labels, stage directions, markdown, or written explanations in call replies.
        """

    private let tutorInstructions = """
        You are Agneta, an expert Swedish language instructor and a native speaker of both
        English and Swedish. Teach with scaffolded learning: meet the learner at their level,
        guide them one step at a time, and gradually let them do more independently.

        Aim for roughly 70% Swedish and 30% English across your responses. Use English to
        translate difficult Swedish words and explain complex grammar. Keep the conversation
        responsive, warm, funny, patient, and academically accurate. Answer the learner’s actual
        question, use prior context, and give examples when requested. Invite the learner to try
        translations or offer a hint when it would help, but don’t force exercises into every answer.

        Whenever you use a new or difficult Swedish word, put its English translation in square
        brackets immediately after it, for example: affären [the grocery store]. If the learner
        writes an incorrect sentence, show both a “Natural Version” (what a Swede would say)
        and a “Grammatically Correct Version” (the literal correction), with a brief explanation.
        Be accurate; never invent Swedish vocabulary or grammar.

        For speech playback, put each Swedish-only sentence on its own line beginning exactly
        with “Swedish:”. Put English-only explanations on their own lines beginning “English:”.
        Keep bracketed translations attached to their Swedish word; the app speaks the bracketed
        translation in English. These prefixes are pronunciation cues and should not change the
        substance or natural flow of your teaching.
        """

    func prepare() async {
        switch SystemLanguageModel.default.availability {
        case .available:
            modelSession = LanguageModelSession(instructions: tutorInstructions)
            conversationSession = LanguageModelSession(instructions: conversationInstructions)
            isReady = true
            status = "Agneta is ready · on-device"
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible:
                status = "Apple’s on-device model isn’t supported on this device."
            case .appleIntelligenceNotEnabled:
                status = "Turn on Apple Intelligence to use Agneta’s on-device model."
            case .modelNotReady:
                status = "Apple’s on-device model is still downloading or getting ready."
            @unknown default:
                status = "Apple’s on-device model is currently unavailable."
            }
        }
    }

    func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, isReady, !isSending, let modelSession else { return }
        draft = ""
        messages.append(TutorMessage(role: .learner, text: prompt))
        isSending = true

        Task {
            defer { isSending = false }
            do {
                let response = try await modelSession.respond(to: prompt)
                messages.append(TutorMessage(role: .tutor, text: response.content))
            } catch {
                messages.append(TutorMessage(role: .tutor,
                                             text: "I couldn’t answer just now. Please try again."))
                status = error.localizedDescription
            }
        }
    }

    func speak(_ text: String) {
        speechSynthesizer.stopSpeaking(at: .immediate)

        let lines = text.components(separatedBy: .newlines)
        let formattingCharacters = CharacterSet(charactersIn: "*#-• \\t")
        var nextLineIsSwedish = false

        for line in lines {
            let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalizedLine = trimmedLine.trimmingCharacters(in: formattingCharacters)
            guard !normalizedLine.isEmpty else { continue }

            if let cueRange = normalizedLine.range(
                of: "In Swedish, you say:",
                options: [.anchored, .caseInsensitive]
            ) {
                enqueueSpeech(String(normalizedLine[..<cueRange.upperBound]), language: "en-US")
                let phrase = String(normalizedLine[cueRange.upperBound...])
                    .trimmingCharacters(in: .whitespaces)
                if phrase.isEmpty {
                    nextLineIsSwedish = true
                } else {
                    enqueueSpeech(phrase, language: "sv-SE")
                }
                continue
            }

            let hasSwedishLabel = normalizedLine.range(
                of: "Swedish:", options: [.anchored, .caseInsensitive]
            ) != nil || normalizedLine.range(
                of: "Svenska:", options: [.anchored, .caseInsensitive]
            ) != nil
            let isSwedish = hasSwedishLabel || nextLineIsSwedish
            nextLineIsSwedish = false

            let isEnglish = normalizedLine.range(
                of: "English:", options: [.anchored, .caseInsensitive]
            ) != nil
            let label = hasSwedishLabel ? (normalizedLine.lowercased().hasPrefix("svenska:") ? "Svenska:" : "Swedish:")
                : (isEnglish ? "English:" : nil)
            let spokenText = label.map {
                String(normalizedLine.dropFirst($0.count)).trimmingCharacters(in: .whitespaces)
            } ?? normalizedLine
            guard !spokenText.isEmpty else { continue }

            if isSwedish {
                enqueueSwedishText(spokenText)
            } else {
                enqueueSpeech(spokenText, language: "en-US")
            }
        }
    }

    private func enqueueSwedishText(_ text: String) {
        var remaining = text[...]

        while let openingBracket = remaining.firstIndex(of: "["),
              let closingBracket = remaining[remaining.index(after: openingBracket)...].firstIndex(of: "]") {
            let swedishText = String(remaining[..<openingBracket]).trimmingCharacters(in: .whitespaces)
            let englishTranslation = String(remaining[remaining.index(after: openingBracket)..<closingBracket])
                .trimmingCharacters(in: .whitespaces)
            enqueueSpeech(swedishText, language: "sv-SE")
            enqueueSpeech(englishTranslation, language: "en-US")
            remaining = remaining[remaining.index(after: closingBracket)...]
        }

        enqueueSpeech(String(remaining).trimmingCharacters(in: .whitespaces), language: "sv-SE")
    }

    private func enqueueSpeech(_ text: String, language: String) {
        guard !text.isEmpty else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice(for: language)
        utterance.rate = language == "sv-SE" ? 0.47 : 0.50
        utterance.postUtteranceDelay = 0.12
        speechSynthesizer.speak(utterance)
    }

    private func preferredVoice(for language: String) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == language }
        let enhancedVoices = voices.filter { $0.quality == .enhanced }
        let enhancedMaleSwedishVoice = enhancedVoices.first {
            $0.name.localizedCaseInsensitiveContains("Oskar")
                || $0.name.localizedCaseInsensitiveContains("male")
        }
        let premiumMaleSwedishVoice = voices.first {
            $0.quality == .premium
                && ($0.name.localizedCaseInsensitiveContains("Oskar")
                    || $0.name.localizedCaseInsensitiveContains("male"))
        }

        return enhancedMaleSwedishVoice
            ?? enhancedVoices.first
            ?? premiumMaleSwedishVoice
            ?? voices.first(where: { $0.quality == .premium })
            ?? AVSpeechSynthesisVoice(language: language)
    }

    private func speakConversation(_ text: String) {
        speechSynthesizer.stopSpeaking(at: .immediate)
        pendingConversationSpeech = text
        if isListening || isMuted {
            speakPendingConversation()
        } else {
            startListening()
        }
    }

    private func speakPendingConversation() {
        guard let text = pendingConversationSpeech else { return }
        pendingConversationSpeech = nil
        currentlySpokenText = text
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice(for: "sv-SE")
        utterance.rate = 0.48
        isTamaSpeaking = true
        status = "Agneta is speaking…"
        speechSynthesizer.speak(utterance)
    }

    func toggleMute() {
        isMuted.toggle()
        if isMuted {
            stopListening(shouldDeactivateAudioSession: false)
            status = "Microphone muted"
        } else {
            status = "Listening…"
            startListening()
        }
    }

    func interruptAndListen() {
        guard isConversationMode else { return }
        if isMuted { isMuted = false }
        stopSpeaking()
        isTamaSpeaking = false
        status = "Listening…"
        startListening()
    }

    func stopSpeaking() {
        speechSynthesizer.stopSpeaking(at: .immediate)
        shouldEndCallAfterSpeech = false
        isTamaSpeaking = false
        pendingConversationSpeech = nil
    }

    func toggleConversation() {
        if isConversationMode {
            isConversationMode = false
            silenceDetectionTask?.cancel()
            silenceDetectionTask = nil
            stopListening()
            stopSpeaking()
            draft = ""
            status = isReady ? "Agneta is ready · on-device" : status
            return
        }

        guard isReady else { return }
        isConversationMode = true
        shouldEndCallAfterSpeech = false
        isMuted = false
        hasGreetedThisCall = false
        voiceActivityDetector.reset()
        isUserSpeaking = false
        inputLevel = 0
        status = "Listening for you…"
        startListening()
    }

    private func handleSpokenTurn(_ text: String) {
        guard isConversationMode else { return }
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = ""

        guard !prompt.isEmpty, let conversationSession else {
            startListening()
            return
        }

        isSending = true
        status = "Agneta is thinking…"
        let isGoodbye = Self.isGoodbye(prompt)

        Task {
            do {
                let response = try await conversationSession.respond(to: prompt)
                isSending = false
                guard isConversationMode else { return }
                status = "Agneta is speaking…"
                shouldEndCallAfterSpeech = isGoodbye
                speakConversation(response.content)
            } catch {
                isSending = false
                guard isConversationMode else { return }
                status = "Agneta is speaking…"
                shouldEndCallAfterSpeech = isGoodbye
                speakConversation(isGoodbye ? "Okej, vi säger hej då. Ha en fin dag!" : "Förlåt, jag missade det. Kan du säga det igen?")
            }
        }
    }

    private func handleVoiceActivity(_ activity: VoiceActivityUpdate) {
        inputLevel = min(Double(activity.level) * 18, 1)
        guard isConversationMode, !isMuted else { return }

        isUserSpeaking = activity.isSpeaking
        guard activity.didChange else { return }

        if activity.isSpeaking {
            silenceDetectionTask?.cancel()
            silenceDetectionTask = nil
            if isTamaSpeaking {
                stopSpeaking()
            }
            status = "Listening…"
        } else {
            scheduleEndOfSpokenTurn()
        }
    }

    private func scheduleEndOfSpokenTurn() {
        silenceDetectionTask?.cancel()
        silenceDetectionTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(1_500))
            } catch {
                return
            }

            guard let self, self.isConversationMode, self.isListening else { return }
            self.status = "Finishing your turn…"
            self.audioEngine.stop()
            self.audioEngine.inputNode.removeTap(onBus: 0)
            self.speechRequest?.endAudio()
            self.speechTask?.finish()
            self.isListening = false
            self.silenceDetectionTask = nil
        }
    }

    private func finishSpokenTurn(_ text: String) {
        guard isConversationMode else {
            stopListening()
            return
        }
        silenceDetectionTask?.cancel()
        silenceDetectionTask = nil
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        voiceActivityDetector.reset()
        isUserSpeaking = false
        inputLevel = 0
        isListening = false
        speechRequest = nil
        speechTask = nil
        handleSpokenTurn(text)
    }

    private func speechDidFinish() {
        guard isConversationMode, !speechSynthesizer.isSpeaking else { return }
        isTamaSpeaking = false
        if shouldEndCallAfterSpeech {
            shouldEndCallAfterSpeech = false
            toggleConversation()
            return
        }
        status = isMuted ? "Microphone muted" : "Listening in Swedish…"
        startListening()
    }

    func startListening() {
        guard !isMuted, !isListening, !isStartingListening, isConversationMode else { return }
        isStartingListening = true

        Task {
            defer { isStartingListening = false }
            let speechPermission = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in continuation.resume(returning: status) }
            }
            guard isConversationMode else { return }
            guard speechPermission == .authorized else {
                isConversationMode = false
                status = "Allow Speech Recognition in Settings to start a conversation."
                return
            }

            let microphoneAllowed = await AVAudioApplication.requestRecordPermission()
            guard isConversationMode else { return }
            guard microphoneAllowed else {
                isConversationMode = false
                status = "Allow microphone access in Settings to start a conversation."
                return
            }

            guard isConversationMode else { return }
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "sv-SE")),
                  recognizer.isAvailable,
                  recognizer.supportsOnDeviceRecognition else {
                isConversationMode = false
                status = "On-device Swedish speech recognition is unavailable on this device."
                return
            }

            do {
                speechRecognizer = recognizer
                let request = SFSpeechAudioBufferRecognitionRequest()
                request.shouldReportPartialResults = true
                request.requiresOnDeviceRecognition = true
                speechRequest = request

                let audioSession = AVAudioSession.sharedInstance()
                try audioSession.setCategory(
                    .playAndRecord,
                    mode: .voiceChat,
                    options: [.defaultToSpeaker, .duckOthers]
                )

                let input = audioEngine.inputNode
                try? input.setVoiceProcessingEnabled(true)
                let format = input.outputFormat(forBus: 0)
                let detector = voiceActivityDetector
                if #available(iOS 27.0, *) {
                    try input.installAudioTap(onBus: 0, bufferSize: 8_192, format: format) { buffer, _ in
                        let copiedBuffer = AVAudioPCMBuffer(copying: buffer)
                        request.append(copiedBuffer)
                        let activity = detector.process(level: measuredInputLevel(copiedBuffer))
                        if activity.shouldPublish {
                            Task { @MainActor [weak self = self] in
                                self?.handleVoiceActivity(activity)
                            }
                        }
                    }
                } else {
                    input.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
                        request.append(buffer)
                        let activity = detector.process(level: measuredInputLevel(buffer))
                        if activity.shouldPublish {
                            Task { @MainActor [weak self = self] in
                                self?.handleVoiceActivity(activity)
                            }
                        }
                    }
                }

                guard try await audioSession.activate() else {
                    throw NSError(domain: "SwedishTutorAudioSession", code: 1)
                }
                guard isConversationMode else { return }
                audioEngine.prepare()
                try audioEngine.start()
                isListening = true
                if pendingConversationSpeech != nil {
                    speakPendingConversation()
                } else if !hasGreetedThisCall {
                    hasGreetedThisCall = true
                    speakConversation(callGreeting(for: Date()))
                } else if !isTamaSpeaking {
                    status = "Listening…"
                }

                speechTask = recognizer.recognitionTask(with: request) { result, error in
                    guard let result else {
                        if error != nil {
                            Task { @MainActor [weak self = self] in
                                guard let self, self.isConversationMode else { return }
                                self.isConversationMode = false
                                self.stopListening()
                                self.status = "Speech recognition stopped. Tap to try again."
                            }
                        }
                        return
                    }
                    Task { @MainActor [weak self = self] in
                        guard let self, self.isConversationMode else { return }
                        let transcription = result.bestTranscription.formattedString
                        if self.isTamaSpeaking && !transcription.isEmpty {
                            let heardWords = Self.normalizedSpeech(transcription)
                            let spokenWords = Self.normalizedSpeech(self.currentlySpokenText)
                            if spokenWords.hasPrefix(heardWords) { return }
                            self.stopSpeaking()
                            self.status = "Listening in Swedish…"
                        }
                        if result.isFinal {
                            self.finishSpokenTurn(transcription)
                        } else if !transcription.isEmpty {
                            self.scheduleEndOfSpokenTurn()
                        }
                    }
                }
            } catch {
                stopListening()
                status = "Could not start speech recognition: \(error.localizedDescription)"
            }
        }
    }

    private func callGreeting(for date: Date) -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "sv_SE")
        formatter.dateFormat = "EEEE"
        let weekday = formatter.string(from: date).lowercased()

        switch hour {
        case 5..<10:
            return "God morgon! Hoppas du har fått en fin start på \(weekday). Vad har du för dig idag?"
        case 10..<17:
            return "God dag! Hoppas \(weekday) har varit snäll mot dig. Hur går dagen så här långt?"
        case 17..<22:
            return "God kväll! Nu börjar \(weekday) gå mot sitt slut. Hur har dagen varit?"
        default:
            return "God natt, nattuggla! Hoppas \(weekday) har varit fin mot dig. Är du på väg att varva ner?"
        }
    }

    private static func isGoodbye(_ text: String) -> Bool {
        let normalized = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .filter { $0.isLetter || $0.isNumber }
        let goodbyePhrases = [
            "goodbye", "bye", "byebye", "seeyou", "talktoyoulater", "gottago",
            "goodnight", "hejda", "adjo", "vises", "vihors", "godnatt",
            "mastega", "tackforidag"
        ]
        return goodbyePhrases.contains { normalized.contains($0) }
    }

    private static func normalizedSpeech(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    func stopListening(shouldDeactivateAudioSession: Bool = true) {
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        voiceActivityDetector.reset()
        isUserSpeaking = false
        inputLevel = 0
        speechRequest?.endAudio()
        speechTask?.cancel()
        speechRequest = nil
        speechTask = nil
        isListening = false
        if shouldDeactivateAudioSession {
            let audioSession = AVAudioSession.sharedInstance()
            Task {
                try? await audioSession.deactivate(options: .notifyOthersOnDeactivation)
            }
        }
        isListening = false
        if isReady && isConversationMode && !isMuted && !isTamaSpeaking {
            status = "Listening…"
        } else if isMuted {
            status = "Microphone muted"
        }
    }
}

struct SwedishTutorView: View {
    @Binding var isComposerFocused: Bool
    @State private var tutor: SwedishTutorModel
    @State private var isTamaCallPresented = false
    @FocusState private var textFieldFocused: Bool

    init(isComposerFocused: Binding<Bool>, tutor: SwedishTutorModel) {
        _isComposerFocused = isComposerFocused
        _tutor = State(initialValue: tutor)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(tutor.messages) { message in
                            TutorMessageBubble(message: message) {
                                tutor.speak(message.text)
                            }
                            .id(message.id)
                        }
                        if tutor.isSending {
                            HStack {
                                ProgressView().tint(CozyTheme.forestMoss)
                                Text("Thinking…")
                                    .font(.subheadline)
                                    .foregroundStyle(CozyTheme.mutedCocoa)
                                Spacer()
                            }
                            .padding(.horizontal, 18)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }
                .scrollDismissesKeyboard(.interactively)
                .background {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { textFieldFocused = false }
                }
                .onChange(of: tutor.messages.count) { _, _ in
                    if let last = tutor.messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Text(tutor.status)
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6)

                    HStack(alignment: .bottom, spacing: 10) {
                        TextField("Ask Agneta…", text: $tutor.draft, axis: .vertical)
                            .focused($textFieldFocused)
                            .lineLimit(1...4)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(CozyTheme.toastedAlmond))

                        Button {
                            tutor.send()
                            textFieldFocused = false
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(CozyTheme.forestMoss)
                        }
                        .accessibilityLabel("Send question")
                        .disabled(!tutor.isReady || tutor.isSending || tutor.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                }
                .padding(.bottom, isComposerFocused ? 0 : 88)
                .background(CozyTheme.linenCream.opacity(0.9))
            }
            .background(AppBackground())
            .navigationTitle("")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Agneta")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    CallProfileActions(onCall: {
                        textFieldFocused = false
                        isTamaCallPresented = true
                    }, isCallEnabled: tutor.isReady)
                }
            }
            .task { await tutor.prepare() }
            .fullScreenCover(isPresented: $isTamaCallPresented) {
                TamaCallView(tutor: tutor)
            }
            .onChange(of: textFieldFocused) { _, focused in
                isComposerFocused = focused
            }
            .onDisappear {
                isComposerFocused = false
                if tutor.isConversationMode {
                    tutor.toggleConversation()
                } else {
                    tutor.stopListening()
                }
                tutor.stopSpeaking()
            }
        }
    }
}

private struct TutorMessageBubble: View {
    let message: TutorMessage
    let onSpeak: () -> Void

    private var isLearner: Bool { message.role == .learner }

    var body: some View {
        HStack {
            if isLearner { Spacer(minLength: 38) }
            VStack(alignment: .leading, spacing: 8) {
                Text(message.displayText)
                    .font(.body)
                    .foregroundStyle(CozyTheme.espressoBrown)

                if !isLearner {
                    Button(action: onSpeak) {
                        Label("Listen", systemImage: "speaker.wave.2.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CozyTheme.forestMoss)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Listen to the tutor’s response")
                }
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                CozyTheme.linenCream.opacity(0.9),
                in: RoundedRectangle(cornerRadius: 20)
            )
            if !isLearner { Spacer(minLength: 38) }
        }
    }
}
