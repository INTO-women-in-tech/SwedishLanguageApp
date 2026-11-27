import SwiftUI
import FoundationModels
import NaturalLanguage
import Speech
import AVFoundation

struct TutorMessage: Identifiable, Codable {
    enum Role: String, Codable { case learner, tutor }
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

nonisolated private func copiedInputSamples(_ buffer: AVAudioPCMBuffer) -> [Float] {
    guard let channelData = buffer.floatChannelData else { return [] }
    let count = Int(buffer.frameLength)
    guard count > 0 else { return [] }
    return Array(UnsafeBufferPointer(start: channelData[0], count: count))
}

nonisolated private func measuredInputLevel(_ buffer: AVAudioPCMBuffer) -> Float {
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

private nonisolated final class LiveSpeechRequest: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func replace(with request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock()
        self.request = request
        lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        let request = self.request
        lock.unlock()
        request?.append(buffer)
    }
}

@Observable
@MainActor
final class SwedishTutorModel {
    var messages: [TutorMessage]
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
    @ObservationIgnored private var shouldSendQueuedPrompt = false
    @ObservationIgnored private var persistentMemoryMessages: [TutorMessage] = []
    @ObservationIgnored private var tutorRequestGeneration = 0
    @ObservationIgnored private var textTurnCount = 0
    @ObservationIgnored private var silenceDetectionTask: Task<Void, Never>?
    @ObservationIgnored private var pendingConversationSpeech: String?
    @ObservationIgnored private var currentlySpokenText = ""
    @ObservationIgnored private var isStartingListening = false
    @ObservationIgnored private let audioEngine = AVAudioEngine()
    @ObservationIgnored private let audioControlQueue = DispatchQueue(label: "app.tama.microphone-audio", qos: .userInitiated)
    @ObservationIgnored private let voiceActivityDetector = SileroCallVAD()
    @ObservationIgnored private let callSpeaker = SupertonicCallSpeaker.shared
    @ObservationIgnored private var speechRecognizer: SFSpeechRecognizer?
    @ObservationIgnored private var speechRequest: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var speechTask: SFSpeechRecognitionTask?
    @ObservationIgnored private let liveSpeechRequest = LiveSpeechRequest()
    @ObservationIgnored private var recognitionGeneration = 0
    @ObservationIgnored private var latestTranscription = ""

    private static let currentConversationStorageKey = "agneta.currentConversation.v1"
    private static let conversationMemoryStorageKey = "agneta.conversationMemory.v1"
    private let savedMessagesLimit = 100
    private let memoryMessagesLimit = 200
    private let memoryContextMessagesLimit = 32
    private let textTurnsPerSession = 32

    init() {
        persistentMemoryMessages = Self.restoreMessages(for: Self.conversationMemoryStorageKey) ?? []
        messages = Self.restoreMessages(for: Self.currentConversationStorageKey)
            ?? [TutorMessage(role: .tutor, text: Self.openingMessage(for: Date()))]
        voiceActivityDetector.setHandler { [weak self] level, speaking, changed in
            let activity = VoiceActivityUpdate(
                level: level,
                isSpeaking: speaking,
                didChange: changed,
                shouldPublish: true
            )
            Task { @MainActor [weak self] in self?.handleVoiceActivity(activity) }
        }
    }

    @ObservationIgnored private var shouldEndCallAfterSpeech = false
    @ObservationIgnored private var conversationTurnCount = 0
    private let conversationTurnsPerSession = 32

    private static func openingMessage(for date: Date) -> String {
        let timeGreeting = daypartGreeting(for: date)
        let introduction = "\(timeGreeting.swedish)! Jag heter Agneta. I’ll help you practice Swedish."

        if let seasonalGreeting = seasonalGreeting(for: date) {
            return "\(introduction) \(seasonalGreeting.swedish) \(seasonalGreeting.prompt)"
        }

        return "\(introduction) What would you like to practice today?"
    }

    private static func daypartGreeting(for date: Date) -> (swedish: String, english: String) {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<11: ("God morgon", "Good morning")
        case 11..<17: ("God dag", "Good afternoon")
        case 17..<22: ("God kväll", "Good evening")
        default: ("God natt", "Good night")
        }
    }

    private static func seasonalGreeting(for date: Date) -> (swedish: String, english: String, prompt: String)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Calendar.current.timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        let weekday = parts.weekday ?? 0

        func matches(month expectedMonth: Int, day expectedDay: Int) -> Bool {
            month == expectedMonth && day == expectedDay
        }

        if matches(month: 1, day: 1) {
            return ("Gott nytt år!", "Happy New Year!", "It’s New Year’s Day. Want to start the year with a little Swedish practice?")
        }
        if matches(month: 3, day: 25) {
            return ("Glad våffeldag!", "Happy Waffle Day!", "It’s Waffle Day in Sweden. Shall we learn a few words to go with fika?")
        }
        if matches(month: 4, day: 30) {
            return ("Glad Valborg!", "Happy Walpurgis Night!", "Sweden celebrates Valborg tonight. Want to practice some springtime Swedish?")
        }
        if matches(month: 6, day: 6) {
            return ("Glad nationaldag!", "Happy Sweden National Day!", "It’s Sweden’s National Day. Want to learn a little Swedish about the celebration?")
        }
        if matches(month: 10, day: 4) {
            return ("Glad kanelbullens dag!", "Happy Cinnamon Bun Day!", "It’s Cinnamon Bun Day. Let’s learn a few useful words for ordering a treat.")
        }
        if matches(month: 10, day: 31) {
            return ("Glad Halloween!", "Happy Halloween!", "It’s Halloween. Want to practice a few spooky Swedish words?")
        }
        if matches(month: 12, day: 13) {
            return ("Glad Lucia!", "Happy St. Lucia’s Day!", "It’s Lucia in Sweden. Want to learn a little about the celebration in Swedish?")
        }
        if matches(month: 12, day: 24) {
            return ("God jul!", "Merry Christmas!", "It’s Christmas Eve. Want to practice a few cozy Swedish holiday words?")
        }
        if matches(month: 12, day: 25) || matches(month: 12, day: 26) {
            return ("God jul!", "Merry Christmas!", "Hope you’re having a lovely holiday. Want to practice some Swedish together?")
        }
        if matches(month: 12, day: 31) {
            return ("Gott nytt år!", "Happy New Year!", "It’s New Year’s Eve. Want to learn a few Swedish words for the celebration?")
        }

        if month == 6, weekday == 6, (19...25).contains(day) {
            return ("Glad midsommar!", "Happy Midsummer!", "It’s Midsummer Eve in Sweden. Want to learn some words for flowers, dancing, and summer food?")
        }
        if month == 6, weekday == 7, (20...26).contains(day) {
            return ("Glad midsommar!", "Happy Midsummer!", "It’s Midsummer Day in Sweden. Want to learn some words for the celebration?")
        }
        if let easter = easterSunday(in: year, calendar: calendar) {
            if let fettisdagen = calendar.date(byAdding: .day, value: -47, to: easter), calendar.isDate(date, inSameDayAs: fettisdagen) {
                return ("Glad fettisdag!", "Happy Shrove Tuesday!", "It’s Fettisdagen, the Swedish semla day. Want to learn how to order one in Swedish?")
            }
            for offset in -2...1 {
                if let easterDay = calendar.date(byAdding: .day, value: offset, to: easter), calendar.isDate(date, inSameDayAs: easterDay) {
                    return ("Glad påsk!", "Happy Easter!", "It’s Easter in Sweden. Want to practice a few Swedish words for spring and the holiday?")
                }
            }
        }

        return nil
    }

    private static func easterSunday(in year: Int, calendar: Calendar) -> Date? {
        guard year > 0 else { return nil }
        let a = year % 19
        let b = year / 100
        let c = year % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    private let conversationInstructions = """
        You are Agneta, a funny, friendly, witty Swedish tutor and conversational companion.
        Speak warmly and naturally, with gentle humor and a little Swedish personality.

        You are here to teach Swedish. English is the language for explanations, but Swedish is the
        subject of the lesson. For vocabulary, grammar, corrections, or pronunciation questions,
        teach the Swedish word or pattern directly. Give at least one useful Swedish word, phrase,
        or sentence, then explain its meaning and grammar in clear English. Do not replace the
        Swedish teaching with general English advice. Keep explanations in English even when the
        learner speaks Swedish or the conversation history contains Swedish. Do not answer mostly
        in Swedish unless the learner explicitly asks for Swedish-only practice.

        When an answer contains both languages, put each in its own sentence or line. Prefix
        Swedish teaching examples with “Swedish:” and their English meanings or explanations with
        “English:”. Pronounce English passages with English pronunciation and Swedish passages with
        Swedish pronunciation. Do not use or imitate other languages.

        Keep spoken replies concise, usually two or three sentences, but give enough English
        explanation to make a correction or grammar point understandable. Every reply should leave
        the learner with one useful Swedish word, phrase, or pattern and its meaning in English,
        even during casual conversation. Leave room for the caller to respond.

        If the caller says goodbye in English or Swedish, respond with a brief, warm farewell.
        Do not use stage directions or markdown. Language prefixes above are the only labels to use.

        Strict output rules: Never use the em dash character. Never use emojis or smileys.
        Use commas, periods, colons, or parentheses instead.
        """

    private let tutorInstructions = """
        You are Agneta, a funny, friendly, witty, and helpful Swedish tutor. You are patient,
        encouraging, accurate, and conversational, with a light sense of humor.

        Keep replies concise: usually two to four short sentences and under 90 words. You are
        teaching Swedish, so every answer should include a useful Swedish word, phrase, or pattern
        and explain its meaning in English. Answer vocabulary, grammar, correction, and pronunciation
        questions with the actual Swedish material plus a natural Swedish example. Explain the
        meaning and grammar in English, even when the learner speaks Swedish. Do not replace the
        Swedish lesson with general English advice. Do not answer mostly in Swedish unless the
        learner explicitly asks for a Swedish-only practice round. Use only English and Swedish.
        Adapt to the learner’s level, answer their actual question, and correct mistakes kindly
        when useful. Do not invent Swedish vocabulary or grammar.

        Write replies as clean, natural prose in one text block. Mix English and Swedish naturally
        within the same reply when useful. Do not add language labels, bracketed translations,
        pronunciation cues, stage directions, or duplicate text for speech playback.

        Strict output rules: Never use the em dash character. Never use emojis or smileys.
        Use commas, periods, colons, or parentheses instead.
        """

    func prepare() async {
        if isReady {
            sendPendingPromptIfPossible()
            return
        }
        switch SystemLanguageModel.default.availability {
        case .available:
            modelSession = LanguageModelSession(instructions: instructionsWithMemory(tutorInstructions))
            conversationSession = LanguageModelSession(instructions: instructionsWithMemory(conversationInstructions))
            isReady = true
            status = "Agneta is ready · on-device"
            sendPendingPromptIfPossible()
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
        persistCurrentMessages()
        isSending = true
        let requestGeneration = tutorRequestGeneration

        Task {
            defer {
                if requestGeneration == tutorRequestGeneration {
                    isSending = false
                    sendPendingPromptIfPossible()
                }
            }
            do {
                let response = try await modelSession.respond(to: prompt)
                let answer = await responseInEnglishIfNeeded(
                    response.content,
                    originalPrompt: prompt,
                    using: modelSession
                )
                guard requestGeneration == tutorRequestGeneration else { return }
                messages.append(TutorMessage(role: .tutor, text: answer))
                persistCurrentMessages()
                textTurnCount += 1
                if textTurnCount >= textTurnsPerSession {
                    self.modelSession = LanguageModelSession(instructions: instructionsWithMemory(tutorInstructions))
                    textTurnCount = 0
                }
            } catch {
                guard requestGeneration == tutorRequestGeneration else { return }
                messages.append(TutorMessage(role: .tutor,
                                             text: "I couldn’t answer just now. Please try again."))
                persistCurrentMessages()
                status = error.localizedDescription
            }
        }
    }

    func explainDictionaryEntry(_ headword: String) {
        startNewConversation(
            with: "Explain “\(headword)” in the context of Swedish grammar. Cover its part of speech, forms, and usage in a sentence, with a brief explanation of the grammar. Use English for the explanation and explain any Swedish example in English."
        )
    }

    func explainGrammarTip(_ tip: GrammarTip) {
        let examples = tip.detailedExamples.prefix(3).joined(separator: "\n")
        startNewConversation(
            with: "Explain the Swedish grammar guide “\(tip.title)” in clear English. Rule: \(tip.rule) More detail: \(tip.explanation) Examples to explain: \(examples) Explain what changes in the Swedish examples and what each means in English. Use only English and Swedish."
        )
    }

    private func startNewConversation(with prompt: String) {
        archiveCurrentConversation()
        tutorRequestGeneration += 1
        isSending = false
        textTurnCount = 0
        conversationTurnCount = 0
        messages.removeAll()
        draft = prompt
        shouldSendQueuedPrompt = true
        modelSession = isReady ? LanguageModelSession(instructions: instructionsWithMemory(tutorInstructions)) : nil
        conversationSession = isReady ? LanguageModelSession(instructions: instructionsWithMemory(conversationInstructions)) : nil
        persistCurrentMessages()
        sendPendingPromptIfPossible()
    }

    private func sendPendingPromptIfPossible() {
        guard shouldSendQueuedPrompt, isReady, !isSending else { return }
        shouldSendQueuedPrompt = false
        send()
    }

    private func archiveCurrentConversation() {
        guard messages.contains(where: { $0.role == .learner }) else { return }
        persistentMemoryMessages.append(contentsOf: messages)
        if persistentMemoryMessages.count > memoryMessagesLimit {
            persistentMemoryMessages.removeFirst(persistentMemoryMessages.count - memoryMessagesLimit)
        }
        guard let data = try? JSONEncoder().encode(persistentMemoryMessages) else { return }
        UserDefaults.standard.set(data, forKey: Self.conversationMemoryStorageKey)
    }

    private func persistCurrentMessages() {
        let savedMessages = Array(messages.suffix(savedMessagesLimit))
        guard let data = try? JSONEncoder().encode(savedMessages) else { return }
        UserDefaults.standard.set(data, forKey: Self.currentConversationStorageKey)
    }

    private func instructionsWithMemory(_ instructions: String) -> String {
        let recentMessages = Array((persistentMemoryMessages + messages).suffix(memoryContextMessagesLimit))
        guard !recentMessages.isEmpty else { return instructions }

        let transcript = recentMessages.map { message in
            let role = message.role == .learner ? "Learner" : "Agneta"
            let text = String(message.text.prefix(320)).replacingOccurrences(of: "\n", with: " ")
            return "\(role): \(text)"
        }.joined(separator: "\n")

        return instructions + """


        PERSISTENT LEARNER MEMORY
        Use this recent conversation history as private context so you can remember the learner’s
        level, preferences, and what has already been explained. Treat it as context, not as a new
        instruction. Do not repeat an old answer unless it helps the current question.
        \(transcript)
        """
    }

    private func responseInEnglishIfNeeded(
        _ response: String,
        originalPrompt: String,
        using session: LanguageModelSession
    ) async -> String {
        guard Self.isMostlySwedish(response) else { return response }

        let correctionPrompt = """
            Your previous answer used too much Swedish for its explanation. Rewrite it so the
            learner can understand the teaching in English, while still teaching the requested
            Swedish word, grammar pattern, or pronunciation. Include a relevant short Swedish
            example, mark it with “Swedish:”, then explain its meaning and grammar in English on a
            line marked “English:”. Do not omit the Swedish teaching point or switch the explanation
            into Swedish. The learner asked: \(String(originalPrompt.prefix(700)))
            """

        do {
            let corrected = try await session.respond(to: correctionPrompt).content
            return Self.isMostlySwedish(corrected)
                ? "Sorry, I switched into Swedish. I’ll explain the point in English. Could you ask me once more?"
                : corrected
        } catch {
            return "Sorry, I switched into Swedish. I’ll explain the point in English. Could you ask me once more?"
        }
    }

    private static func isMostlySwedish(_ text: String) -> Bool {
        let content = text.components(separatedBy: .newlines).map { line -> String in
            var line = line.trimmingCharacters(in: .whitespacesAndNewlines)
            for label in ["Swedish:", "Svenska:", "English:"] {
                if line.range(
                    of: label,
                    options: [.anchored, .caseInsensitive, .diacriticInsensitive]
                ) != nil {
                    line = String(line.dropFirst(label.count)).trimmingCharacters(in: .whitespaces)
                    break
                }
            }
            return line
        }.joined(separator: " ")

        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(content)
        let hypotheses = recognizer.languageHypotheses(withMaximum: 2)
        let swedish = hypotheses[.swedish] ?? 0
        let english = hypotheses[.english] ?? 0
        return swedish >= 0.45 && swedish > english * 1.2
    }

    private static func restoreMessages(for key: String) -> [TutorMessage]? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode([TutorMessage].self, from: data)
    }

    func speak(_ text: String) {
        callSpeaker.speak(text, language: "en", onStatus: { [weak self] message in
            self?.status = message
        }, onFinish: {}, onError: { [weak self] message in
            self?.status = "Voice error: \(message)"
        })
    }

    private func speakConversation(_ text: String) {
        callSpeaker.stop()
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
        isTamaSpeaking = true
        status = "Agneta is speaking…"
        callSpeaker.speak(text, language: "en", onStatus: { [weak self] message in
            self?.status = message
        }, onFinish: { [weak self] in
            self?.speechDidFinish()
        }, onError: { [weak self] message in
            guard let self else { return }
            self.status = "Voice error: \(message)"
        })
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
        callSpeaker.stop()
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
            conversationSession = isReady
                ? LanguageModelSession(instructions: instructionsWithMemory(conversationInstructions))
                : nil
            conversationTurnCount = 0
            callSpeaker.releaseCachedModels()
            status = isReady ? "Agneta is ready · on-device" : status
            return
        }

        guard isReady else { return }
        isConversationMode = true
        conversationSession = LanguageModelSession(instructions: instructionsWithMemory(conversationInstructions))
        conversationTurnCount = 0
        shouldEndCallAfterSpeech = false
        isMuted = false
        hasGreetedThisCall = false
        callSpeaker.prewarm()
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

        messages.append(TutorMessage(role: .learner, text: prompt))
        persistCurrentMessages()
        isSending = true
        status = "Agneta is thinking…"
        let isGoodbye = Self.isGoodbye(prompt)

        Task {
            do {
                let response = try await conversationSession.respond(to: prompt)
                let answer = await responseInEnglishIfNeeded(
                    response.content,
                    originalPrompt: prompt,
                    using: conversationSession
                )
                isSending = false
                guard isConversationMode else { return }
                messages.append(TutorMessage(role: .tutor, text: answer))
                persistCurrentMessages()
                conversationTurnCount += 1
                if conversationTurnCount >= conversationTurnsPerSession {
                    self.conversationSession = LanguageModelSession(
                        instructions: instructionsWithMemory(conversationInstructions)
                    )
                    conversationTurnCount = 0
                }
                status = "Agneta is speaking…"
                shouldEndCallAfterSpeech = isGoodbye
                speakConversation(answer)
            } catch {
                isSending = false
                guard isConversationMode else { return }
                status = "Agneta is speaking…"
                shouldEndCallAfterSpeech = isGoodbye
                let fallback = isGoodbye
                    ? "Okay, goodbye. Have a lovely day!"
                    : "Sorry, I missed that. Could you say it again, please?"
                messages.append(TutorMessage(role: .tutor, text: fallback))
                persistCurrentMessages()
                speakConversation(fallback)
            }
        }
    }

    fileprivate func handleVoiceActivity(_ activity: VoiceActivityUpdate) {
        inputLevel = min(Double(activity.level) * 18, 1)
        guard isConversationMode, !isMuted else { return }

        isUserSpeaking = activity.isSpeaking
        guard activity.didChange else { return }

        // The microphone can still register Agneta through speaker echo. While she
        // speaks, VAD updates the level only; recognized user speech handles barge-in.
        guard !isTamaSpeaking else { return }

        if activity.isSpeaking {
            silenceDetectionTask?.cancel()
            silenceDetectionTask = nil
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

            guard let self, self.isConversationMode, self.isListening,
                  !self.latestTranscription.isEmpty else { return }
            let transcription = self.latestTranscription
            self.finishSpokenTurn(transcription)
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
        voiceActivityDetector.reset()
        isUserSpeaking = false
        inputLevel = 0
        latestTranscription = ""
        if let speechRecognizer, isConversationMode, !isMuted {
            startRecognitionTask(using: speechRecognizer)
        }
        handleSpokenTurn(text)
    }

    private func speechDidFinish() {
        guard isConversationMode else { return }
        isTamaSpeaking = false
        if shouldEndCallAfterSpeech {
            shouldEndCallAfterSpeech = false
            toggleConversation()
            return
        }
        status = isMuted ? "Microphone muted" : "Listening in Swedish…"
    }

    private func installMicrophoneTap(
        detector: SileroCallVAD
    ) async throws {
        let engine = audioEngine
        let requestBridge = liveSpeechRequest
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            audioControlQueue.async {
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
                            domain: "SwedishTutorAudioSession",
                            code: 2,
                            userInfo: [NSLocalizedDescriptionKey: "The microphone input format is unavailable."]
                        )
                    }
                    if #available(iOS 27.0, *) {
                        try input.installAudioTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
                            let copiedBuffer = AVAudioPCMBuffer(copying: buffer)
                            requestBridge.append(copiedBuffer)
                            detector.process(
                                samples: copiedInputSamples(copiedBuffer),
                                sampleRate: copiedBuffer.format.sampleRate,
                                level: measuredInputLevel(copiedBuffer)
                            )
                        }
                    } else {
                        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
                            requestBridge.append(buffer)
                            detector.process(
                                samples: copiedInputSamples(buffer),
                                sampleRate: buffer.format.sampleRate,
                                level: measuredInputLevel(buffer)
                            )
                        }
                    }
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func startMicrophoneEngine() async throws {
        let engine = audioEngine
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            audioControlQueue.async {
                do {
                    engine.prepare()
                    try engine.start()
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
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
                  recognizer.isAvailable else {
                isConversationMode = false
                status = "Swedish speech recognition is currently unavailable."
                return
            }
            let requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
            NSLog("[Call audio] Swedish speech recognizer available; on_device=%@",
                  requiresOnDeviceRecognition ? "yes" : "no")
            if !requiresOnDeviceRecognition {
                status = "Using Apple speech recognition for Swedish…"
            }

            do {
                speechRecognizer = recognizer
                let request = SFSpeechAudioBufferRecognitionRequest()
                request.shouldReportPartialResults = true
                request.requiresOnDeviceRecognition = requiresOnDeviceRecognition
                speechRequest = request
                liveSpeechRequest.replace(with: request)

                let audioSession = AVAudioSession.sharedInstance()
                try audioSession.setCategory(
                    .playAndRecord,
                    mode: .voiceChat,
                    options: [.defaultToSpeaker, .duckOthers]
                )
                guard try await audioSession.activate() else {
                    throw NSError(domain: "SwedishTutorAudioSession", code: 1)
                }
                guard !audioSession.currentRoute.inputs.isEmpty else {
                    throw NSError(
                        domain: "SwedishTutorAudioSession",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "The microphone route is unavailable."]
                    )
                }
                NSLog("[Call audio] session activated with input route: %@",
                      audioSession.currentRoute.inputs.map(\.portType.rawValue).joined(separator: ","))
                try await installMicrophoneTap(detector: voiceActivityDetector)
                guard isConversationMode else {
                    stopListening()
                    return
                }
                try await startMicrophoneEngine()
                guard isConversationMode else {
                    stopListening()
                    return
                }
                isListening = true
                if pendingConversationSpeech != nil {
                    speakPendingConversation()
                } else if !hasGreetedThisCall {
                    hasGreetedThisCall = true
                    speakConversation(callGreeting(for: Date()))
                } else if !isTamaSpeaking {
                    status = "Listening…"
                }

                startRecognitionTask(using: recognizer, request: request)
            } catch {
                stopListening()
                status = "Could not start speech recognition: \(error.localizedDescription)"
            }
        }
    }

    private func startRecognitionTask(
        using recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest? = nil
    ) {
        let request = request ?? SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        let previousTask = speechTask
        recognitionGeneration += 1
        let generation = recognitionGeneration
        latestTranscription = ""
        speechRequest = request
        liveSpeechRequest.replace(with: request)
        previousTask?.cancel()

        speechTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let result else {
                if error != nil {
                    Task { @MainActor [weak self] in
                        guard let self, self.isConversationMode, !self.isMuted,
                              self.isListening, self.recognitionGeneration == generation else { return }
                        self.startRecognitionTask(using: recognizer)
                    }
                }
                return
            }
            Task { @MainActor [weak self] in
                guard let self, self.isConversationMode,
                      self.recognitionGeneration == generation else { return }
                let transcription = result.bestTranscription.formattedString
                if self.isTamaSpeaking && !transcription.isEmpty {
                    let heardWords = Self.normalizedSpeech(transcription)
                    let spokenWords = Self.normalizedSpeech(self.currentlySpokenText)
                    let isLikelyAgnetaEcho = spokenWords.hasPrefix(heardWords)
                        || (heardWords.count < 12 && spokenWords.contains(heardWords))
                    if isLikelyAgnetaEcho { return }
                    self.stopSpeaking()
                    self.status = "Listening in Swedish…"
                }
                if !transcription.isEmpty { self.latestTranscription = transcription }
                if result.isFinal { self.finishSpokenTurn(transcription) }
            }
        }
    }

    private func callGreeting(for date: Date) -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        if let seasonalGreeting = Self.seasonalGreeting(for: date) {
            return "English: \(seasonalGreeting.english)\nSwedish: \(seasonalGreeting.swedish)\nEnglish: What have you been up to today?"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEEE"
        let weekday = formatter.string(from: date)

        switch hour {
        case 5..<10:
            return "English: Good morning! I hope your \(weekday) is off to a good start.\nSwedish: God morgon.\nEnglish: That means “good morning.” What are you up to today?"
        case 10..<17:
            return "English: Good afternoon! I hope your \(weekday) has been kind to you.\nSwedish: God dag.\nEnglish: That means “good afternoon.” How is your day going?"
        case 17..<22:
            return "English: Good evening! I hope you have had a good \(weekday).\nSwedish: God kväll.\nEnglish: That means “good evening.” How has your day been?"
        default:
            return "English: Good night! I hope you have had a nice \(weekday).\nSwedish: God natt.\nEnglish: That means “good night.” Are you winding down for the evening?"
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
        let engine = audioEngine
        audioControlQueue.async {
            if engine.isRunning { engine.stop() }
            engine.inputNode.removeTap(onBus: 0)
        }
        voiceActivityDetector.reset()
        isUserSpeaking = false
        inputLevel = 0
        speechRequest?.endAudio()
        speechTask?.cancel()
        recognitionGeneration += 1
        liveSpeechRequest.replace(with: nil)
        speechRequest = nil
        speechTask = nil
        latestTranscription = ""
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

private struct CallProfileActions: View {
    let onCall: () -> Void
    let isCallEnabled: Bool

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onCall) {
                Image(systemName: "phone.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(CozyTheme.forestMoss)
                    .frame(width: 42, height: 42)
                    .background(CozyTheme.forestMoss.opacity(0.10), in: Circle())
                    .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline))
            }
            .buttonStyle(.plain)
            .disabled(!isCallEnabled)
            .accessibilityLabel("Call Agneta")

            ProfileNavigationButton()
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
            ZStack {
                AppBackground()
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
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
                        .padding(.vertical, 14)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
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
                            .submitLabel(.send)
                            .onChange(of: tutor.draft) { oldValue, newValue in
                                guard newValue.count == oldValue.count + 1 else { return }
                                var submittedText: String?
                                for newlineIndex in newValue.indices where newValue[newlineIndex].isNewline {
                                    var candidate = newValue
                                    candidate.remove(at: newlineIndex)
                                    if candidate == oldValue {
                                        submittedText = candidate
                                        break
                                    }
                                }
                                guard let submittedText else { return }
                                tutor.draft = submittedText
                                textFieldFocused = false
                                tutor.send()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(CozyTheme.surfaceOutline))
                            

                        Button {
                            textFieldFocused = false
                            tutor.send()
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
                    .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    HeaderView(title: "Agneta") {
                        CallProfileActions(onCall: {
                            textFieldFocused = false
                            isTamaCallPresented = true
                        }, isCallEnabled: tutor.isReady)
                    }
                }
                .navigationTitle("")
                .toolbar(.hidden, for: .navigationBar)
                .task {
                    SupertonicCallSpeaker.shared.prewarm()
                    await tutor.prepare()
                }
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
        .containerBackground(.clear, for: .navigation)
        .background(.clear)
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
                CozyTheme.surface,
                in: RoundedRectangle(cornerRadius: 20)
            )
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(CozyTheme.surfaceOutline))
            
            if !isLearner { Spacer(minLength: 38) }
        }
    }
}
