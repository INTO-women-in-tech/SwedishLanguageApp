import AVFoundation
import Foundation
import NaturalLanguage
import SherpaOnnx
import SherpaOnnxC
import UIKit

/// Owns the single shared Supertonic model. All access is confined to the
/// speaker's serial generation queue, so the large ONNX sessions stay warm
/// across utterances without keeping a second copy in memory.
private final class SupertonicModelStore: @unchecked Sendable {
    private var cachedModel: SherpaOnnxOfflineTtsWrapper?

    func model() throws -> SherpaOnnxOfflineTtsWrapper {
        if let cachedModel { return cachedModel }

        let fileManager = FileManager.default
        let requiredFiles = [
            "duration_predictor.int8.onnx",
            "text_encoder.int8.onnx",
            "vector_estimator.int8.onnx",
            "vocoder.int8.onnx",
            "tts.json",
            "unicode_indexer.bin",
            "voice.bin"
        ]
        let resourceRoot = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        let candidates = [
            resourceRoot.appendingPathComponent("Supertonic3", isDirectory: true),
            Bundle.main.bundleURL.appendingPathComponent("Supertonic3", isDirectory: true),
            resourceRoot,
            Bundle.main.bundleURL
        ]
        guard let modelDirectory = candidates.first(where: { directory in
            requiredFiles.allSatisfy({
                fileManager.fileExists(atPath: directory.appendingPathComponent($0).path)
            })
        }) else {
            let rootFiles = (try? fileManager.contentsOfDirectory(atPath: resourceRoot.path)) ?? []
            NSLog("Supertonic assets not found in %@; bundle resource entries: %@",
                  resourceRoot.path, rootFiles.joined(separator: ", "))
            throw SupertonicAudioError.missingModelFiles
        }

        let config = sherpaOnnxOfflineTtsSupertonicModelConfig(
            durationPredictor: modelDirectory.appendingPathComponent("duration_predictor.int8.onnx").path,
            textEncoder: modelDirectory.appendingPathComponent("text_encoder.int8.onnx").path,
            vectorEstimator: modelDirectory.appendingPathComponent("vector_estimator.int8.onnx").path,
            vocoder: modelDirectory.appendingPathComponent("vocoder.int8.onnx").path,
            ttsJson: modelDirectory.appendingPathComponent("tts.json").path,
            unicodeIndexer: modelDirectory.appendingPathComponent("unicode_indexer.bin").path,
            voiceStyle: modelDirectory.appendingPathComponent("voice.bin").path
        )
        let modelConfig = sherpaOnnxOfflineTtsModelConfig(numThreads: 2, supertonic: config)
        var ttsConfig = sherpaOnnxOfflineTtsConfig(model: modelConfig)
        ttsConfig.model.debug = 0

        let loaded = SherpaOnnxOfflineTtsWrapper(config: &ttsConfig)
        guard loaded.tts != nil else { throw SupertonicAudioError.modelUnavailable }
        cachedModel = loaded
        return loaded
    }

    func release() {
        cachedModel = nil
    }
}

private final class SupertonicRequestGate: @unchecked Sendable {
    private let lock = NSLock()
    private var activeID = UUID()

    func activate(_ id: UUID) {
        lock.lock()
        activeID = id
        lock.unlock()
    }

    func invalidate() {
        lock.lock()
        activeID = UUID()
        lock.unlock()
    }

    func contains(_ id: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeID == id
    }
}

private final class SupertonicRequestState: @unchecked Sendable {
    let id: UUID
    let startedAt: TimeInterval
    private let lock = NSLock()
    private var pendingBuffers = 0
    private var generationIsFinished = false
    private var completionWasDelivered = false
    private var firstAudioWasQueued = false
    private var generatedAudio = false
    private var cancelled = false
    private let onReadyToFinish: @MainActor (UUID) -> Void

    init(id: UUID, startedAt: TimeInterval, onReadyToFinish: @escaping @MainActor (UUID) -> Void) {
        self.id = id
        self.startedAt = startedAt
        self.onReadyToFinish = onReadyToFinish
    }

    var hasGeneratedAudio: Bool {
        lock.lock()
        defer { lock.unlock() }
        return generatedAudio
    }

    func markGeneratedAudio() {
        lock.lock()
        generatedAudio = true
        lock.unlock()
    }

    func reserveBuffer() {
        lock.lock()
        pendingBuffers += 1
        lock.unlock()
    }

    func audioWasQueued() {
        lock.lock()
        let shouldLog = !firstAudioWasQueued
        firstAudioWasQueued = true
        lock.unlock()

        if shouldLog {
            let elapsedMS = (Date.timeIntervalSinceReferenceDate - startedAt) * 1_000
            NSLog("[TTS benchmark] backend=Supertonic3 voice=F1 time_to_first_audio_queued_ms=%.1f", elapsedMS)
        }
    }

    func bufferFinished() {
        lock.lock()
        pendingBuffers = max(0, pendingBuffers - 1)
        let shouldFinish = takeCompletionIfReady()
        lock.unlock()
        if shouldFinish { deliverCompletion() }
    }

    func generationFinished() {
        lock.lock()
        generationIsFinished = true
        let shouldFinish = takeCompletionIfReady()
        lock.unlock()
        if shouldFinish { deliverCompletion() }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    private func takeCompletionIfReady() -> Bool {
        guard !cancelled, !completionWasDelivered, generationIsFinished, pendingBuffers == 0 else {
            return false
        }
        completionWasDelivered = true
        return true
    }

    private func deliverCompletion() {
        let id = id
        let callback = onReadyToFinish
        Task { @MainActor in callback(id) }
    }
}

private final class SupertonicStreamContext: @unchecked Sendable {
    private let gate: SupertonicRequestGate
    private let requestState: SupertonicRequestState
    private weak var speaker: SupertonicCallSpeaker?
    private let sampleRate: Int
    private let lock = NSLock()
    private var didReceiveAudio = false

    init(
        gate: SupertonicRequestGate,
        requestState: SupertonicRequestState,
        speaker: SupertonicCallSpeaker,
        sampleRate: Int
    ) {
        self.gate = gate
        self.requestState = requestState
        self.speaker = speaker
        self.sampleRate = sampleRate
    }

    func receive(samples: UnsafePointer<Float>?, count: Int32) -> Int32 {
        guard gate.contains(requestState.id) else { return 0 }
        guard let samples, count > 0 else { return 1 }

        // The C callback's sample pointer is only valid until it returns.
        // Copy the small chunk before handing it to the main-thread audio path.
        let copiedSamples = Array(UnsafeBufferPointer(start: samples, count: Int(count)))
        lock.lock()
        didReceiveAudio = true
        lock.unlock()
        requestState.markGeneratedAudio()
        requestState.reserveBuffer()
        let requestState = self.requestState
        let sampleRate = self.sampleRate
        let speaker = self.speaker
        DispatchQueue.main.async { [weak speaker, requestState, sampleRate] in
            guard let speaker, speaker.isActive(requestState.id) else {
                requestState.bufferFinished()
                return
            }
            speaker.enqueueAudio(copiedSamples, sampleRate: sampleRate, requestState: requestState)
        }
        return gate.contains(requestState.id) ? 1 : 0
    }

    var receivedAudio: Bool {
        lock.lock()
        defer { lock.unlock() }
        return didReceiveAudio
    }

    func resetSegment() {
        lock.lock()
        didReceiveAudio = false
        lock.unlock()
    }
}

private let supertonicProgressCallback: TtsProgressCallbackWithArg = {
    samples, count, _, rawArgument in
    guard let rawArgument else { return 0 }
    let context = Unmanaged<SupertonicStreamContext>.fromOpaque(rawArgument).takeUnretainedValue()
    return context.receive(samples: samples, count: count)
}

private final class SupertonicPhraseCache: @unchecked Sendable {
    private struct Entry {
        let samples: [Float]
        var lastAccess: UInt64
    }

    private let lock = NSLock()
    private let maximumSamples = 44_100 * 15
    private var entries: [String: Entry] = [:]
    private var sampleCount = 0
    private var accessCounter: UInt64 = 0

    func samples(for key: String) -> [Float]? {
        lock.lock()
        defer { lock.unlock() }
        guard var entry = entries[key] else { return nil }
        accessCounter &+= 1
        entry.lastAccess = accessCounter
        entries[key] = entry
        return entry.samples
    }

    func insert(_ samples: [Float], for key: String) {
        guard !samples.isEmpty, samples.count <= maximumSamples else { return }
        lock.lock()
        defer { lock.unlock() }

        if let existing = entries.removeValue(forKey: key) {
            sampleCount -= existing.samples.count
        }
        accessCounter &+= 1
        entries[key] = Entry(samples: samples, lastAccess: accessCounter)
        sampleCount += samples.count

        while sampleCount > maximumSamples,
              let oldest = entries.min(by: { $0.value.lastAccess < $1.value.lastAccess }) {
            sampleCount -= oldest.value.samples.count
            entries.removeValue(forKey: oldest.key)
        }
    }

    func removeAll() {
        lock.lock()
        entries.removeAll(keepingCapacity: false)
        sampleCount = 0
        lock.unlock()
    }
}

@MainActor
final class SupertonicCallSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SupertonicCallSpeaker()

    private let generationQueue = DispatchQueue(label: "app.tama.supertonic-generation", qos: .userInitiated)
    private let modelStore = SupertonicModelStore()
    private let requestGate = SupertonicRequestGate()
    private let phraseCache = SupertonicPhraseCache()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let fallbackSynthesizer = AVSpeechSynthesizer()

    private var isAttached = false
    private var modelIsReady = false
    private var modelLoadStarted = false
    private var activeRequestID = UUID()
    private var requestStartedAt: TimeInterval = 0
    private var activeRequestState: SupertonicRequestState?
    private var modelReadyWaiters: [@MainActor (Bool) -> Void] = []
    private var firstAudioStarted = false
    private var pendingPlaybackBuffers = 0
    private var playbackStarted = false
    private var playbackFinished: (@MainActor () -> Void)?
    private var playbackError: (@MainActor (String) -> Void)?
    private var fallbackUtterances: [ObjectIdentifier: UUID] = [:]
    private var fallbackUtteranceCount = 0

    private override init() {
        super.init()
        fallbackSynthesizer.delegate = self
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    /// Start loading the bundled int8 model while the learner is preparing to speak.
    func prewarm(onReady: @escaping @MainActor (Bool) -> Void = { _ in }) {
        if modelIsReady {
            onReady(true)
            return
        }
        modelReadyWaiters.append(onReady)
        guard !modelLoadStarted else { return }
        guard ProcessInfo.processInfo.thermalState != .serious,
              ProcessInfo.processInfo.thermalState != .critical else {
            completeModelLoad(success: false)
            return
        }
        modelLoadStarted = true
        let startedAt = Date.timeIntervalSinceReferenceDate
        let modelStore = self.modelStore

        generationQueue.async { [weak self, modelStore] in
            do {
                _ = try modelStore.model()
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    let elapsedMS = (Date.timeIntervalSinceReferenceDate - startedAt) * 1_000
                    NSLog("[TTS benchmark] backend=Supertonic3 voice=F1 model_load_ms=%.1f", elapsedMS)
                    self.completeModelLoad(success: true)
                }
            } catch {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    NSLog("Supertonic model load failed; AVSpeechSynthesizer remains available: %@", error.localizedDescription)
                    self.completeModelLoad(success: false)
                }
            }
        }
    }

    private func completeModelLoad(success: Bool) {
        modelIsReady = success
        modelLoadStarted = false
        let waiters = modelReadyWaiters
        modelReadyWaiters.removeAll(keepingCapacity: true)
        waiters.forEach { $0(success) }
    }

    func speak(_ text: String, language: String = "sv") {
        speak(text, language: language, onStatus: { _ in }, onFinish: {}, onError: { message in
            NSLog("Supertonic TTS failed: %@", message)
        })
    }

    func speak(
        _ text: String,
        language: String = "sv",
        onStatus: @escaping @MainActor (String) -> Void,
        onFinish: @escaping @MainActor () -> Void,
        onError: @escaping @MainActor (String) -> Void
    ) {
        stop()
        let requestID = UUID()
        activeRequestID = requestID
        requestGate.activate(requestID)
        let speechText = Self.cleanSpeechText(text)
        guard !speechText.isEmpty else {
            onFinish()
            return
        }

        requestStartedAt = Date.timeIntervalSinceReferenceDate
        firstAudioStarted = false
        pendingPlaybackBuffers = 0
        playbackStarted = false
        playbackFinished = onFinish
        playbackError = onError
        let segments = Self.speechSegments(in: speechText, fallback: language)
        let generationSegments = segments.map { segment in
            let languageCode = Self.supportedLanguage(segment.language)
            return (
                text: segment.text,
                language: languageCode,
                cacheKey: Self.audioCacheKey(text: segment.text, language: languageCode),
                seed: Int(Self.stableSeed(text: segment.text, language: languageCode) % UInt64(Int32.max))
            )
        }
        let beginGeneration: @MainActor (Bool) -> Void = { [weak self] loaded in
            guard let self, self.isActive(requestID) else { return }
            guard loaded else {
                self.speakWithSystemFallback(segments, requestID: requestID, onStatus: onStatus)
                return
            }
            self.startSupertonicGeneration(
                generationSegments: generationSegments,
                fallbackSegments: segments,
                requestID: requestID,
                onStatus: onStatus
            )
        }

        if ProcessInfo.processInfo.thermalState == .serious ||
            ProcessInfo.processInfo.thermalState == .critical {
            speakWithSystemFallback(segments, requestID: requestID, onStatus: onStatus)
        } else if modelIsReady {
            startSupertonicGeneration(
                generationSegments: generationSegments,
                fallbackSegments: segments,
                requestID: requestID,
                onStatus: onStatus
            )
        } else {
            onStatus("Preparing Supertonic voice…")
            prewarm(onReady: beginGeneration)
        }
    }

    private func startSupertonicGeneration(
        generationSegments: [(text: String, language: String, cacheKey: String, seed: Int)],
        fallbackSegments: [(text: String, language: String)],
        requestID: UUID,
        onStatus: @escaping @MainActor (String) -> Void
    ) {
        onStatus("Agneta is speaking…")
        let speakerID = Self.speakerID
        let denoisingSteps = Self.denoisingSteps
        let maximumModelChunkLength = Self.maximumModelChunkLength
        let silenceSamples = Self.silenceSamples
        let startedAt = requestStartedAt
        let modelStore = self.modelStore
        let requestGate = self.requestGate
        let phraseCache = self.phraseCache
        let requestState = SupertonicRequestState(
            id: requestID,
            startedAt: startedAt,
            onReadyToFinish: { [weak self] id in self?.finishPlayback(requestID: id) }
        )
        activeRequestState = requestState
        let requestContext = SupertonicStreamContext(
            gate: requestGate,
            requestState: requestState,
            speaker: self,
            sampleRate: 44_100
        )
        let streamArgument = UInt(bitPattern: Unmanaged.passUnretained(requestContext).toOpaque())

        generationQueue.async { [weak self, modelStore, requestGate, phraseCache, requestContext] in
            do {
                let tts = try modelStore.model()
                for (index, segment) in generationSegments.enumerated() {
                    guard requestGate.contains(requestID) else { return }

                    if let cached = phraseCache.samples(for: segment.cacheKey) {
                        requestState.markGeneratedAudio()
                        requestState.reserveBuffer()
                        DispatchQueue.main.async { [weak self] in
                            guard let self, self.isActive(requestID) else {
                                requestState.bufferFinished()
                                return
                            }
                            self.enqueueAudio(cached, sampleRate: 44_100, requestState: requestState)
                        }
                    } else {
                        requestContext.resetSegment()
                        let generationConfig = SherpaOnnxGenerationConfigSwift(
                            speed: 1.0,
                            sid: speakerID,
                            numSteps: denoisingSteps,
                            extra: [
                                "lang": segment.language,
                                "max_len": maximumModelChunkLength,
                                "silence_duration": 0.12,
                                "seed": segment.seed
                            ]
                        )
                        let generated = tts.generateWithConfig(
                            text: segment.text,
                            config: generationConfig,
                            callback: supertonicProgressCallback,
                            arg: UnsafeMutableRawPointer(bitPattern: streamArgument)!
                        )
                        guard generated.n > 0 else { throw SupertonicAudioError.emptyAudio }

                        if !requestContext.receivedAudio {
                            let samples = generated.samples
                            requestState.markGeneratedAudio()
                            requestState.reserveBuffer()
                            DispatchQueue.main.async { [weak self] in
                                guard let self, self.isActive(requestID) else {
                                    requestState.bufferFinished()
                                    return
                                }
                                self.enqueueAudio(samples, sampleRate: Int(generated.sampleRate), requestState: requestState)
                            }
                        }

                        phraseCache.insert(generated.samples, for: segment.cacheKey)
                    }

                    if index < generationSegments.count - 1 {
                        let silence = Array(repeating: Float.zero, count: silenceSamples)
                        requestState.reserveBuffer()
                        DispatchQueue.main.async { [weak self] in
                            guard let self, self.isActive(requestID) else {
                                requestState.bufferFinished()
                                return
                            }
                            self.enqueueAudio(silence, sampleRate: 44_100, requestState: requestState)
                        }
                    }
                }

                guard requestGate.contains(requestID) else { return }
                requestState.generationFinished()
            } catch {
                guard requestGate.contains(requestID) else { return }
                let hadGeneratedAudio = requestState.hasGeneratedAudio
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.isActive(requestID) else { return }
                    self.stopPlaybackForFailure()
                    if !hadGeneratedAudio {
                        NSLog("Supertonic failed before first audio; using AVSpeechSynthesizer: %@", error.localizedDescription)
                        self.speakWithSystemFallback(fallbackSegments, requestID: requestID, onStatus: onStatus)
                    } else {
                        self.playbackError?(error.localizedDescription)
                        let onFinish = self.playbackFinished
                        self.playbackFinished = nil
                        self.playbackError = nil
                        self.activeRequestState = nil
                        onFinish?()
                    }
                }
            }
        }
    }

    func stop() {
        requestGate.invalidate()
        activeRequestID = UUID()
        activeRequestState?.cancel()
        activeRequestState = nil
        fallbackSynthesizer.stopSpeaking(at: .immediate)
        fallbackUtterances.removeAll(keepingCapacity: true)
        fallbackUtteranceCount = 0
        player.stop()
        if engine.isRunning { engine.stop() }
        pendingPlaybackBuffers = 0
        playbackStarted = false
        playbackFinished = nil
        playbackError = nil
    }

    func releaseCachedModels() {
        stop()
        modelIsReady = false
        modelLoadStarted = false
        phraseCache.removeAll()
        let modelStore = self.modelStore
        generationQueue.async { [weak self, modelStore] in
            modelStore.release()
            DispatchQueue.main.async { [weak self] in
                self?.modelIsReady = false
            }
        }
    }

    @objc private func handleMemoryWarning() {
        releaseCachedModels()
    }

    private func speakWithSystemFallback(
        _ segments: [(text: String, language: String)],
        requestID: UUID,
        onStatus: @escaping @MainActor (String) -> Void
    ) {
        guard isActive(requestID) else { return }
        onStatus("Using Apple’s built-in voice because Supertonic is unavailable…")
        fallbackUtteranceCount = segments.count

        for segment in segments {
            let utterance = AVSpeechUtterance(string: segment.text)
            utterance.voice = Self.systemVoice(for: segment.language)
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
            fallbackUtterances[ObjectIdentifier(utterance)] = requestID
            fallbackSynthesizer.speak(utterance)
        }
    }

    fileprivate func enqueueAudio(
        _ samples: [Float],
        sampleRate: Int,
        requestState: SupertonicRequestState
    ) {
        guard isActive(requestState.id), !samples.isEmpty, sampleRate > 0,
              let format = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: Double(sampleRate),
                channels: 1,
                interleaved: false
              ),
              let buffer = AVAudioPCMBuffer(
                pcmFormat: format,
                frameCapacity: AVAudioFrameCount(samples.count)
              ),
              let channel = buffer.floatChannelData?[0] else {
            requestState.bufferFinished()
            return
        }

        buffer.frameLength = AVAudioFrameCount(samples.count)
        for index in samples.indices { channel[index] = samples[index] }

        if !isAttached {
            engine.attach(player)
            if #available(iOS 27.0, *) {
                do {
                    try engine.connectNode(player, to: engine.mainMixerNode, format: format)
                } catch {
                    handlePlaybackFailure(error, requestState: requestState)
                    return
                }
            } else {
                engine.connect(player, to: engine.mainMixerNode, format: format)
            }
            isAttached = true
        }

        pendingPlaybackBuffers += 1
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.pendingPlaybackBuffers = max(0, self.pendingPlaybackBuffers - 1)
                requestState.bufferFinished()
            }
        }

        if !engine.isRunning {
            engine.prepare()
            do {
                try engine.start()
            } catch {
                requestState.bufferFinished()
                pendingPlaybackBuffers = max(0, pendingPlaybackBuffers - 1)
                self.handlePlaybackFailure(error, requestState: requestState)
                return
            }
        }

        if !playbackStarted {
            do {
                if #available(iOS 27.0, *) {
                    try player.playAudio()
                } else {
                    player.play()
                }
            } catch {
                handlePlaybackFailure(error, requestState: requestState)
                return
            }
            playbackStarted = true
            firstAudioStarted = true
            requestState.audioWasQueued()
        }
    }

    private func finishPlayback(requestID: UUID) {
        guard isActive(requestID) else { return }
        guard let onFinish = playbackFinished else { return }
        playbackFinished = nil
        activeRequestState = nil
        playbackStarted = false
        let elapsedMS = (Date.timeIntervalSinceReferenceDate - requestStartedAt) * 1_000
        NSLog("[TTS benchmark] backend=Supertonic3 total_playback_ms=%.1f", elapsedMS)
        onFinish()
    }

    private func stopPlaybackForFailure() {
        player.stop()
        if engine.isRunning { engine.stop() }
        pendingPlaybackBuffers = 0
        activeRequestState?.cancel()
        activeRequestState = nil
        playbackStarted = false
    }

    private func handlePlaybackFailure(_ error: Error, requestState: SupertonicRequestState) {
        guard isActive(requestState.id) else { return }
        let message = error.localizedDescription
        player.stop()
        if engine.isRunning { engine.stop() }
        pendingPlaybackBuffers = 0
        requestState.cancel()
        requestGate.invalidate()
        activeRequestID = UUID()
        let onError = playbackError
        let onFinish = playbackFinished
        playbackFinished = nil
        playbackError = nil
        activeRequestState = nil
        onError?(message)
        onFinish?()
    }

    fileprivate func isActive(_ requestID: UUID) -> Bool {
        activeRequestID == requestID && requestGate.contains(requestID)
    }

    // Supertonic preset IDs 0...4 are F1...F5; ship F1 as Agneta's voice.
    private static let speakerID = 0
    private static let denoisingSteps = 6
    private static let maximumModelChunkLength = 220
    private static let silenceSamples = Int(44_100 * 0.12)

    private static func systemVoice(for language: String) -> AVSpeechSynthesisVoice? {
        let code = supportedLanguage(language) == "sv" ? "sv-SE" : "en-US"
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let matching = voices.filter { $0.language.caseInsensitiveCompare(code) == .orderedSame }
        if let female = matching.first(where: { $0.gender == .female }) {
            return female
        }
        if let exact = matching.first {
            return exact
        }
        return AVSpeechSynthesisVoice(language: code)
    }

    private static func supportedLanguage(_ language: String) -> String {
        language.lowercased() == "en" ? "en" : "sv"
    }

    private static func audioCacheKey(text: String, language: String) -> String {
        "\(supportedLanguage(language))|\(text.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    private static func stableSeed(text: String, language: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in audioCacheKey(text: text, language: language).utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }

    private static func cleanSpeechText(_ text: String) -> String {
        text.components(separatedBy: .newlines)
            .map { line in
                line.replacingOccurrences(of: "\\[[^\\]]*\\]", with: "", options: .regularExpression)
                    .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private static func speechSegments(in text: String, fallback: String) -> [(text: String, language: String)] {
        guard let expression = try? NSRegularExpression(pattern: #"[^.!?]+[.!?]*"#) else {
            return [(text, supportedLanguage(fallback))]
        }
        var segments: [(text: String, language: String)] = []

        for line in text.components(separatedBy: .newlines) {
            var content = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !content.isEmpty else { continue }

            var explicitLanguage: String?
            for (label, language) in [("Swedish:", "sv"), ("Svenska:", "sv"), ("English:", "en")] {
                if content.range(
                    of: label,
                    options: [.anchored, .caseInsensitive, .diacriticInsensitive]
                ) != nil {
                    content = String(content.dropFirst(label.count)).trimmingCharacters(in: .whitespaces)
                    explicitLanguage = language
                    break
                }
            }

            let nsLine = content as NSString
            let matches = expression.matches(in: content, range: NSRange(location: 0, length: nsLine.length))
            for match in matches {
                let sentence = nsLine.substring(with: match.range).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !sentence.isEmpty else { continue }

                let detected: String
                if let explicitLanguage {
                    detected = explicitLanguage
                } else {
                    let recognizer = NLLanguageRecognizer()
                    recognizer.processString(sentence)
                    let hypotheses = recognizer.languageHypotheses(withMaximum: 3)
                    let swedish = hypotheses[.swedish] ?? 0
                    let english = hypotheses[.english] ?? 0
                    if max(swedish, english) >= 0.35 {
                        detected = swedish >= english ? "sv" : "en"
                    } else {
                        detected = supportedLanguage(fallback)
                    }
                }
                segments.append((sentence, detected))
            }
        }
        return segments.isEmpty ? [(text, supportedLanguage(fallback))] : segments
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let utteranceID = ObjectIdentifier(utterance)
        let voiceLanguage = utterance.voice?.language ?? "system-default"
        Task { @MainActor [weak self] in
            guard let self,
                  self.fallbackUtterances[utteranceID] == self.activeRequestID,
                  !self.firstAudioStarted else { return }
            self.firstAudioStarted = true
            let elapsedMS = (Date.timeIntervalSinceReferenceDate - self.requestStartedAt) * 1_000
            NSLog("[TTS benchmark] backend=AVSpeech fallback language=%@ time_to_first_speech_ms=%.1f",
                  voiceLanguage, elapsedMS)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finishFallbackUtterance(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finishFallbackUtterance(utterance)
    }

    private nonisolated func finishFallbackUtterance(_ utterance: AVSpeechUtterance) {
        let utteranceID = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            guard let self,
                  self.fallbackUtterances.removeValue(forKey: utteranceID) == self.activeRequestID else { return }
            self.fallbackUtteranceCount = max(0, self.fallbackUtteranceCount - 1)
            guard self.fallbackUtteranceCount == 0,
                  let onFinish = self.playbackFinished else { return }
            self.playbackFinished = nil
            let elapsedMS = (Date.timeIntervalSinceReferenceDate - self.requestStartedAt) * 1_000
            NSLog("[TTS benchmark] backend=AVSpeech fallback total_playback_ms=%.1f", elapsedMS)
            onFinish()
        }
    }
}

private enum SupertonicAudioError: LocalizedError {
    case missingModelFiles
    case modelUnavailable
    case emptyAudio

    var errorDescription: String? {
        switch self {
        case .missingModelFiles:
            "The Supertonic 3 voice files are not available in the app."
        case .modelUnavailable:
            "Supertonic 3 could not be initialized on this iPhone."
        case .emptyAudio:
            "Supertonic 3 did not return any audio."
        }
    }
}

