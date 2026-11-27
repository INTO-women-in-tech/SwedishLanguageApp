# Supertonic 3 iPhone migration

## Integration

The active TTS implementation is `SwedishLanguageApp/SupertonicCallAudio.swift`.
The tutor and Swedish pronunciation buttons both call it. Chatterbox's Swift
file, bundled voice asset, package reference, and link product have been
removed. The existing Sherpa-ONNX 2.0.3 package remains.

The app bundles the Sherpa-ONNX int8 Supertonic 3 pack in
`SwedishLanguageApp/Resources/Supertonic3`. It is a shared multilingual model;
the app sends only `sv` and `en`. The fixed voice is speaker ID 0 (F1, female).
The code uses two inference threads, six denoising steps, sentence level
language detection, progress callback audio chunks, a 15 second phrase cache,
and model prewarming when Agneta opens. While a first load is in progress, the
app shows “Preparing Supertonic voice…” and waits. Apple AVSpeechSynthesizer is
used only if Supertonic cannot initialize, generation fails before audio, or
the device is under serious thermal pressure. The fallback prefers a female
system voice where one is available.

Memory warnings and the end of conversation mode release the model and phrase
cache. Serious or critical thermal state skips Supertonic inference. This is a
simple protection policy; it does not establish safe peak memory or sustained
thermal behavior across iPhone models.

## iPhone measurement

Measured with the Xcode build running on an iPhone 16 Plus with iOS 27.3:

| Measurement | Observed |
| --- | ---: |
| F1 model initialization | 248 ms |
| First audio queued after warm-up | 496 ms |
| Same greeting replay, cached | 460 ms |
| First greeting total through playback completion | 9.69 s |
| Cached greeting total through playback completion | 2.30 s |
| Xcode process memory gauge after warm-up and playback | about 340 MB |
| Bundled Supertonic 3 resource folder | about 139 MiB |

These are single-device observations. The memory figure is a snapshot, not the
peak during inference. The greeting is Swedish and English mixed; a native
Swedish speaker still needs to assess pronunciation, prosody, and the F1 voice
before release. The migration has not been benchmarked across iPhone
generations or extended thermal runs.

## Commercial distribution checks

The weight license is OpenRAIL-M; the runtime has a separate MIT license. The
full texts are included beside the model. OpenRAIL-M permits royalty-free
commercial use subject to its use restrictions. When distributing the model,
the license requires the restrictions to appear in an enforceable agreement
governing model use and requires recipients to receive the license copy. The
app currently has no user agreement covering those restrictions, so that
agreement and its acceptance flow must be reviewed and added before commercial
distribution. The bundled NOTICE alone does not satisfy that condition.

The upstream Supertonic repository was archived on September 9, 2026; it is
read-only and no longer receives upstream fixes or security updates. Plan to
maintain a fork or pin and audit the bundled model/runtime versions.

## Upstream references

- Model card and language list: <https://huggingface.co/Supertone/supertonic-3>
- OpenRAIL-M model license: <https://huggingface.co/Supertone/supertonic-3/blob/main/LICENSE>
- Supertonic archive notice: <https://github.com/supertone-oss-archive/supertonic>
- Sherpa-ONNX Supertonic integration guide: <https://k2-fsa.github.io/sherpa/onnx/tts/supertonic.html>
