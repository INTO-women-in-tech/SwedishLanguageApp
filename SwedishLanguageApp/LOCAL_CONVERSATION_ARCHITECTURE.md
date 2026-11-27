# Local Swedish Conversation Architecture

## Save point

The current app source is checkpointed at git commit `fd5999a` (`Checkpoint: cozy Swedish conversation app`).

## Recommended stack

**Kokoro and Piper are separate TTS model families.** A Kokoro model cannot load a Piper voice, but **sherpa-onnx** is a shared on-device runtime that has distinct backends for both Kokoro and Piper, plus Silero VAD, on iOS and Android. Configure its Piper backend for the requested Swedish voice; do not expect a Kokoro voice preset to produce Piper's voice. Piper's original repository lists Swedish `sv_SE` voices, including `lisa` and `nst` at medium quality. Review each voice's model card and license before shipping it. sherpa-onnx's iOS Swift Package exposes a static framework and ONNX Runtime dependency, and its local models run without internet access after installation.

- Speech runtime: [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)
- Piper voice catalog: [Piper voices](https://github.com/rhasspy/piper/blob/master/VOICES.md)
- Swedish options: `sv_SE-lisa-medium` and `sv_SE-nst-medium`; audition both and inspect their model cards before choosing.
- LLM: keep Apple's Foundation Models for this iOS app. It is already used for Agneta's persona and performs inference on-device on supported Apple Intelligence devices. For an Android app, provide a separate local LLM implementation behind the same interface (for example, a quantized llama.cpp model); do not send conversation text or audio to a service.
- Audio playback/capture: AVAudioEngine and AVAudioSession. These provide routing, mixing, buffering, and real-time playback; they do not synthesize the call voice.

The call uses only one bundled Swedish Piper voice for speech output. No English TTS voice or model is included. The bundled voice runs on-device without network access.

## Proposed code structure

```text
Conversation/
  ConversationCoordinator.swift   # owns turn state and connects the pipeline
  ConversationBrain.swift         # on-device Foundation Models adapter
  LocalSpeechRecognizer.swift     # streaming English/Swedish transcription
  SileroVoiceActivityDetector.swift
  PiperSpeechSynthesizer.swift    # sherpa-onnx Swedish Piper adapter
  CallAudioController.swift       # AVAudioSession, mic buffers, player node
  VoiceModelCatalog.swift         # manifest, download/install, checksums
```

Keep the view model and cozy call UI independent of the specific speech backend:

```swift
@MainActor
protocol ConversationBrain {
    func reply(to transcript: String) async throws -> String
}

@MainActor
protocol LocalSpeechSynthesizer {
    func speak(_ text: String, language: ConversationLanguage) async throws
    func stopImmediately()
}

protocol VoiceActivityDetecting: Sendable {
    func process(samples: [Float], sampleRate: Int) -> VoiceActivity
}
```

The existing call coordinator can then use the concrete sherpa-onnx adapters without exposing ONNX objects to SwiftUI. A Kotlin coordinator can implement the same lifecycle for Android using sherpa-onnx's Kotlin API and the selected local LLM runtime.

## Full-duplex turn flow

1. Configure `AVAudioSession` for `playAndRecord` / `voiceChat`, enable voice processing, and stream mic frames to both Silero VAD and streaming ASR.
2. Keep ASR and VAD fed while TTS plays. Run the VAD at its expected 16 kHz input with fixed windows and maintain its recurrent state.
3. On speech onset, cancel the active TTS task, stop the audio player node immediately, and discard queued audio. Mark the UI as Listening.
4. On a VAD-confirmed silence interval, finalize the current ASR segment and send only that transcript to the local LLM. Mark the UI as Thinking.
5. Split the LLM reply into short clauses. Generate Piper audio per clause and schedule buffers as soon as available instead of waiting for a complete long response. Mark the UI as Speaking.
6. If VAD detects the user during playback, cancel generation and playback before the next audio buffer. Continue to listen and recognize the user.
7. Stop microphone capture and release model/audio resources when the call ends.

Use one serial audio-inference queue for VAD and small ASR chunks, a separate cancellable task for LLM generation, and a bounded producer/consumer queue for TTS audio. Never run model inference on the real-time audio callback.

## Latency, battery, and device limits

- Keep Silero's small recurrent model warm during a call; use its voice probability and silence timing, rather than only RMS amplitude, to drive barge-in.
- Use short microphone windows and the model's exact required sampling rate. Resample once before inference.
- Limit ONNX thread count to a small number and benchmark CPU versus available execution providers on target devices. ONNX Runtime's Core ML provider can use Apple hardware acceleration when built and supported, but this does not mean every Piper graph will run on the Neural Engine. Silero is small enough that CPU execution may be faster and lower overhead.
- Keep the LLM context short, cap reply length, and cancel generation on interruption. Foundation Models manages its own device execution; do not assume that an arbitrary Llama 3 model can fit or run efficiently on every iPhone.
- Measure first-audio latency, time-to-interrupt, memory, and energy on physical devices. A successful simulator build does not validate NPU use, model latency, or battery impact.
- Keep model configuration and licenses next to each downloaded asset. Piper voice models have separate license terms; the runtime's license does not grant rights to the model voice.

## Current implementation gap

The current call uses a bundled Swedish Piper model for speech output, Apple's Swedish `SFSpeechRecognizer` for transcription, and Silero VAD. It already uses Foundation Models for Agneta's on-device conversation prompt. English speech synthesis is not included.

The Xcode project is represented in this workspace by a custom `project.xcproj` file, not a standard `project.pbxproj`, and the available Xcode project tools have no Swift Package dependency operation. Therefore the sherpa-onnx package must first be added through a supported Xcode package-integration path before Swift can import its module. Do not replace the working voice path with a nonfunctional placeholder while that package is absent.
