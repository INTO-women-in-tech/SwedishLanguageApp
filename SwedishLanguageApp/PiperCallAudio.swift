import AVFoundation
import Foundation
import SherpaOnnx
import UIKit

private final class PiperRequestGate: @unchecked Sendable {
    private let lock = NSLock()
    private var activeID = UUID()

    func begin() -> UUID {
        lock.lock()
        defer { lock.unlock() }
        activeID = UUID()
        return activeID
    }

    func invalidate() {
        lock.lock()
        activeID = UUID()
        lock.unlock()
    }

    func contains(_ requestID: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeID == requestID
    }
}

@MainActor
final class PiperCallSpeaker {
    static let shared = PiperCallSpeaker()

    private let generationQueue = DispatchQueue(label: "app.tama.piper-generation", qos: .userInitiated)
    private let audioQueue = DispatchQueue(label: "app.tama.piper-output", qos: .userInitiated)
    private let requestGate = PiperRequestGate()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    // Audio queue and generation queue exclusively own these values.
    nonisolated(unsafe) private var isAttached = false
    nonisolated(unsafe) private var swedishTTSEngine: SherpaOnnxOfflineTtsWrapper?

    private init() {}

    func prewarm() {
        generationQueue.async { [weak self] in
            guard let self else { return }
            _ = try? self.ttsEngine()
        }
    }

    func speak(_ text: String) {
        speak(text, onFinish: {}, onError: { message in
            NSLog("Piper TTS failed: %@", message)
        })
    }

    func speak(
        _ text: String,
        onFinish: @escaping @MainActor () -> Void,
        onError: @escaping @MainActor (String) -> Void
    ) {
        stop()
        let requestID = requestGate.begin()
        let segments = Self.speechSegments(from: text)
        guard !segments.isEmpty else {
            onFinish()
            return
        }

        generationQueue.async { [weak self] in
            guard let self else { return }
            do {
                var combinedSamples: [Float] = []
                var outputRate = 22_050

                for phrase in segments {
                    guard self.requestGate.contains(requestID) else { return }
                    let tts = try self.ttsEngine()
                    let generated = tts.generate(text: phrase, sid: 0, speed: 0.96)
                    guard generated.audio != nil else {
                        throw PiperError.audioGenerationFailed
                    }
                    let sampleRate = Int(generated.sampleRate)
                    let samples = generated.samples
                    guard sampleRate > 0, !samples.isEmpty else {
                        throw PiperError.audioGenerationFailed
                    }
                    outputRate = sampleRate
                    combinedSamples.append(contentsOf: samples)
                    combinedSamples.append(contentsOf: repeatElement(0, count: outputRate / 12))
                }

                guard self.requestGate.contains(requestID),
                      let format = AVAudioFormat(
                        commonFormat: .pcmFormatFloat32,
                        sampleRate: Double(outputRate),
                        channels: 1,
                        interleaved: false
                      ),
                      let buffer = AVAudioPCMBuffer(
                        pcmFormat: format,
                        frameCapacity: AVAudioFrameCount(combinedSamples.count)
                      ),
                      let channel = buffer.floatChannelData?[0] else {
                    guard self.requestGate.contains(requestID) else { return }
                    Task { @MainActor in onError("Could not prepare the generated voice audio.") }
                    return
                }

                buffer.frameLength = AVAudioFrameCount(combinedSamples.count)
                for index in combinedSamples.indices {
                    channel[index] = combinedSamples[index]
                }

                self.audioQueue.async { [weak self] in
                    guard let self, self.requestGate.contains(requestID) else { return }
                    do {
                        if !self.isAttached {
                            self.engine.attach(self.player)
                            if #available(iOS 27.0, *) {
                                try self.engine.connectNode(self.player, to: self.engine.mainMixerNode, format: format)
                            } else {
                                self.engine.connect(self.player, to: self.engine.mainMixerNode, format: format)
                            }
                            self.isAttached = true
                        }
                        self.player.stop()
                        self.player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                            guard let self, self.requestGate.contains(requestID) else { return }
                            Task { @MainActor in onFinish() }
                        }
                        if !self.engine.isRunning {
                            self.engine.prepare()
                            try self.engine.start()
                        }
                        if #available(iOS 27.0, *) {
                            try self.player.playAudio()
                        } else {
                            self.player.play()
                        }
                    } catch {
                        Task { @MainActor in onError(error.localizedDescription) }
                    }
                }
            } catch {
                guard self.requestGate.contains(requestID) else { return }
                Task { @MainActor in
                    onError(error.localizedDescription)
                    onFinish()
                }
            }
        }
    }

    func stop() {
        requestGate.invalidate()
        audioQueue.async { [weak self] in
            guard let self else { return }
            self.player.stop()
            if self.engine.isRunning {
                self.engine.stop()
            }
        }
    }

    func releaseCachedModels() {
        generationQueue.async { [weak self] in
            self?.swedishTTSEngine = nil
        }
    }

    nonisolated private func ttsEngine() throws -> SherpaOnnxOfflineTtsWrapper {
        if let cached = swedishTTSEngine { return cached }

        let modelName = "sv_SE-alma-medium"
        guard let modelURL = Self.modelURL(named: modelName),
              let tokenURL = Bundle.main.url(forResource: modelName + ".tokens", withExtension: "txt"),
              let resourceURL = Bundle.main.resourceURL else {
            throw PiperError.missingAssets
        }

        let cacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("TamaPiperModels-v2", isDirectory: true)
        guard let cacheDirectory else {
            throw PiperError.missingEspeakData
        }
        let espeakURL = try Self.prepareEspeakData(resourceURL: resourceURL, cacheDirectory: cacheDirectory)

        let vits = sherpaOnnxOfflineTtsVitsModelConfig(
            model: modelURL.path,
            tokens: tokenURL.path,
            dataDir: espeakURL.path,
            noiseScale: 0.667,
            noiseScaleW: 0.8,
            lengthScale: 1.0
        )
        let modelConfig = sherpaOnnxOfflineTtsModelConfig(vits: vits)
        var config = sherpaOnnxOfflineTtsConfig(model: modelConfig)
        let engine = SherpaOnnxOfflineTtsWrapper(config: &config)
        swedishTTSEngine = engine
        return engine
    }

    nonisolated private static func prepareEspeakData(resourceURL: URL, cacheDirectory: URL) throws -> URL {
        let fileManager = FileManager.default
        let bundledDirectory = resourceURL.appendingPathComponent("espeak-ng-data", isDirectory: true)
        let requiredRootFiles = [
            "phondata", "phondata-manifest", "phonindex", "phontab",
            "intonations", "sv_dict"
        ]
        let swedishVoiceURL = bundledDirectory.appendingPathComponent("lang/gmq/sv")
        if requiredRootFiles.allSatisfy({
            fileManager.fileExists(atPath: bundledDirectory.appendingPathComponent($0).path)
        }), fileManager.fileExists(atPath: swedishVoiceURL.path) {
            return bundledDirectory
        }

        // Xcode can copy a folder's individual files into the bundle root, losing
        // eSpeak's lang/gmq and lang/gmw directory structure. Rebuild the small
        // directory tree Piper needs from those bundled files.
        let stagedDirectory = cacheDirectory.appendingPathComponent("espeak-ng-data", isDirectory: true)
        try fileManager.createDirectory(at: stagedDirectory, withIntermediateDirectories: true)

        for filename in requiredRootFiles {
            try copyBundledResource(
                filename,
                from: resourceURL,
                to: stagedDirectory.appendingPathComponent(filename)
            )
        }

        let voiceResources: [(source: String, destination: String)] = [
            ("sv", "lang/gmq/sv")
        ]
        for voice in voiceResources {
            try copyBundledResource(
                voice.source,
                from: resourceURL,
                to: stagedDirectory.appendingPathComponent(voice.destination)
            )
        }
        return stagedDirectory
    }

    nonisolated private static func copyBundledResource(_ name: String, from sourceDirectory: URL, to destination: URL) throws {
        let source = sourceDirectory.appendingPathComponent(name)
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: source.path) else {
            throw PiperError.missingEspeakData
        }

        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let sourceSize = (try? fileManager.attributesOfItem(atPath: source.path)[.size]) as? NSNumber
        let destinationSize = (try? fileManager.attributesOfItem(atPath: destination.path)[.size]) as? NSNumber
        guard sourceSize != destinationSize else { return }

        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: source, to: destination)
    }

    nonisolated private static func modelURL(named modelName: String) -> URL? {
        if let bundledURL = Bundle.main.url(forResource: modelName, withExtension: "onnx") {
            return bundledURL
        }
        guard let modelData = NSDataAsset(name: modelName)?.data else { return nil }
        let modelDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TamaPiperModels-v2", isDirectory: true)
        let modelURL = modelDirectory.appendingPathComponent(modelName + ".onnx")
        do {
            try FileManager.default.createDirectory(at: modelDirectory, withIntermediateDirectories: true)
            let cachedSize = (try? FileManager.default.attributesOfItem(atPath: modelURL.path)[.size]) as? NSNumber
            if cachedSize?.intValue != modelData.count {
                try modelData.write(to: modelURL, options: .atomic)
            }
            return modelURL
        } catch {
            NSLog("Could not stage Piper model %@: %@", modelName, error.localizedDescription)
            return nil
        }
    }

    private static func speechSegments(from text: String) -> [String] {
        text.components(separatedBy: .newlines).compactMap { line in
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { return nil }

            let spoken = clean
                .replacingOccurrences(
                    of: "^(Swedish|Svenska):\\s*",
                    with: "",
                    options: [.regularExpression, .caseInsensitive]
                )
                .replacingOccurrences(of: "\\[[^\\]]*\\]", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            guard !spoken.isEmpty else { return nil }
            return spoken
        }
    }

    private enum PiperError: LocalizedError {
        case missingAssets
        case missingEspeakData
        case audioGenerationFailed

        var errorDescription: String? {
            switch self {
            case .missingAssets:
                "The Piper voice model or its token vocabulary is missing from the app bundle."
            case .missingEspeakData:
                "The eSpeak pronunciation data is missing from the app bundle."
            case .audioGenerationFailed:
                "The Swedish Piper model could not generate speech audio."
            }
        }
    }
}

nonisolated final class SileroCallVAD: @unchecked Sendable {
    private let queue = DispatchQueue(label: "app.tama.silero-vad", qos: .userInitiated)
    private var detector: SherpaOnnxVoiceActivityDetectorWrapper?
    private var pendingSamples: [Float] = []
    private var isSpeaking = false
    private var frameCount = 0
    private var onUpdate: (@Sendable (Float, Bool, Bool) -> Void)?

    init() {
        queue.async { [weak self] in
            guard let self,
                  let modelURL = Bundle.main.url(forResource: "silero_vad", withExtension: "onnx") else { return }
            let silero = sherpaOnnxSileroVadModelConfig(
                model: modelURL.path,
                threshold: 0.45,
                minSilenceDuration: 0.30,
                minSpeechDuration: 0.12,
                windowSize: 512,
                maxSpeechDuration: 20
            )
            var config = sherpaOnnxVadModelConfig(
                sileroVad: silero,
                sampleRate: 16_000,
                numThreads: 1,
                provider: "cpu",
                debug: 0
            )
            self.detector = SherpaOnnxVoiceActivityDetectorWrapper(
                config: &config,
                buffer_size_in_seconds: 30
            )
        }
    }

    func setHandler(_ handler: @escaping @Sendable (Float, Bool, Bool) -> Void) {
        queue.async { self.onUpdate = handler }
    }

    func process(samples: [Float], sampleRate: Double, level: Float) {
        guard sampleRate > 0, !samples.isEmpty else { return }
        queue.async { [weak self] in
            guard let self, let detector = self.detector else { return }
            let stride = max(1, Int(sampleRate / 16_000))
            self.pendingSamples.reserveCapacity(self.pendingSamples.count + samples.count / stride + 1)
            for index in Swift.stride(from: 0, to: samples.count, by: stride) {
                self.pendingSamples.append(samples[index])
            }

            while self.pendingSamples.count >= 512 {
                let window = Array(self.pendingSamples.prefix(512))
                self.pendingSamples.removeFirst(512)
                detector.acceptWaveform(samples: window)
                let detected = detector.isSpeechDetected()
                let changed = detected != self.isSpeaking
                self.isSpeaking = detected
                self.frameCount += 1
                if changed || self.frameCount.isMultiple(of: 5) {
                    self.onUpdate?(level, detected, changed)
                }
            }
        }
    }

    func reset() {
        queue.async {
            self.detector?.reset()
            self.pendingSamples.removeAll(keepingCapacity: true)
            self.isSpeaking = false
            self.frameCount = 0
        }
    }
}
