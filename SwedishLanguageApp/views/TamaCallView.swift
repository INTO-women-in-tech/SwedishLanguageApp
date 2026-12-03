import AVFoundation
import SwiftUI

private final class CallRingtonePlayer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "app.tama.call-ringtone", qos: .userInitiated)
    private var player: AVAudioPlayer?

    func start() {
        queue.async { [weak self] in
            guard let self, self.player == nil, let data = self.makeRingtoneWave() else { return }
            do {
                let audioSession = AVAudioSession.sharedInstance()
                try audioSession.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .duckOthers])
                try audioSession.setActive(true)
                let ringtone = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue)
                ringtone.numberOfLoops = -1
                ringtone.volume = 0.45
                ringtone.prepareToPlay()
                ringtone.play()
                self.player = ringtone
            } catch {
                self.player = nil
            }
        }
    }

    func stop() {
        queue.async { [weak self] in
            self?.player?.stop()
            self?.player = nil
        }
    }

    private func makeRingtoneWave() -> Data? {
        let sampleRate = 22_050
        let duration = 2.0
        let sampleCount = Int(Double(sampleRate) * duration)
        var pcm = Data(capacity: sampleCount * 2)

        for sample in 0..<sampleCount {
            let time = Double(sample) / Double(sampleRate)
            let phase = time.truncatingRemainder(dividingBy: duration)
            let isRinging = phase < 0.42 || (phase >= 0.62 && phase < 1.04)
            let sampleValue: Int16
            if isRinging {
                let localPhase = phase < 0.42 ? phase : phase - 0.62
                let edge = min(localPhase, 0.42 - localPhase, 0.01) / 0.01
                let envelope = max(0, min(edge, 1))
                let tone = sin(2 * Double.pi * 440 * time) + sin(2 * Double.pi * 480 * time)
                sampleValue = Int16(max(-1, min(1, tone * 0.22 * envelope)) * Double(Int16.max))
            } else {
                sampleValue = 0
            }
            let bits = UInt16(bitPattern: sampleValue)
            pcm.append(UInt8(bits & 0x00ff))
            pcm.append(UInt8((bits >> 8) & 0x00ff))
        }

        var wave = Data()
        wave.append(contentsOf: Array("RIFF".utf8))
        appendUInt32(UInt32(36 + pcm.count), to: &wave)
        wave.append(contentsOf: Array("WAVEfmt ".utf8))
        appendUInt32(16, to: &wave)
        appendUInt16(1, to: &wave)
        appendUInt16(1, to: &wave)
        appendUInt32(UInt32(sampleRate), to: &wave)
        appendUInt32(UInt32(sampleRate * 2), to: &wave)
        appendUInt16(2, to: &wave)
        appendUInt16(16, to: &wave)
        wave.append(contentsOf: Array("data".utf8))
        appendUInt32(UInt32(pcm.count), to: &wave)
        wave.append(pcm)
        return wave
    }

    private func appendUInt16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0x00ff))
        data.append(UInt8((value >> 8) & 0x00ff))
    }

    private func appendUInt32(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0x000000ff))
        data.append(UInt8((value >> 8) & 0x000000ff))
        data.append(UInt8((value >> 16) & 0x000000ff))
        data.append(UInt8((value >> 24) & 0x000000ff))
    }
}

struct TamaCallView: View {
    @Environment(\.dismiss) private var dismiss
    let tutor: SwedishTutorModel

    @State private var isConnecting = true
    @State private var isPulsing = false
    @State private var ringtone = CallRingtonePlayer()
    @State private var connectedAt: Date?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.20, blue: 0.16), Color(red: 0.07, green: 0.11, blue: 0.09)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.caption.weight(.semibold))
                    Text("SVENSKT SAMTAL")
                        .font(.caption.weight(.semibold))
                        .tracking(1.5)
                }
                .foregroundStyle(.white.opacity(0.72))
                .padding(.top, 24)

                Spacer()

                ZStack {
                    Circle()
                        .fill(Color.white.opacity(isConnecting ? 0.08 : 0.04))
                        .frame(width: 190, height: 190)
                        .scaleEffect(
                            isConnecting && isPulsing
                                ? 1.12
                                : tutor.isTamaSpeaking
                                    ? 1.08
                                    : 1 + min(tutor.inputLevel * 0.16, 0.08)
                        )
                        .animation(.easeInOut(duration: 0.65).repeatForever(autoreverses: true), value: tutor.isTamaSpeaking)
                    Circle()
                        .fill(Color.white.opacity(tutor.isUserSpeaking ? 0.15 : tutor.isTamaSpeaking ? 0.11 : 0.07))
                        .frame(width: 148, height: 148)
                    Image(systemName: "person.fill")
                        .font(.system(size: 64, weight: .regular, design: .default))
                        .foregroundStyle(Color(red: 0.88, green: 0.78, blue: 0.61))
                }
                .animation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: isPulsing)
                .accessibilityHidden(true)

                Text("Agneta")
                    .font(.system(size: 34, weight: .semibold, design: .default))
                    .foregroundStyle(.white)
                    .padding(.top, 26)

                VStack(spacing: 8) {
                    if let connectedAt {
                        TimelineView(.periodic(from: .now, by: 1)) { timeline in
                            Text(durationString(from: connectedAt, to: timeline.date))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.68))
                                .accessibilityLabel("Call duration \(durationString(from: connectedAt, to: timeline.date))")
                        }
                    }
                    Text(isConnecting ? "Ringer Agneta…" : tutor.status)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.78))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 24)
                        .accessibilityLabel(isConnecting ? "Ringer Agneta" : tutor.status)
                }
                .padding(.top, 8)

                Spacer()

                HStack(spacing: 48) {
                    callControl(
                        symbol: tutor.isMuted ? "mic.slash.fill" : "mic.fill",
                        title: tutor.isMuted ? "Muted" : "Mute",
                        color: tutor.isMuted ? Color(red: 0.82, green: 0.25, blue: 0.22) : .white.opacity(0.14)
                    ) {
                        tutor.toggleMute()
                    }
                    .accessibilityLabel(tutor.isMuted ? "Unmute microphone" : "Mute microphone")

                    callControl(
                        symbol: "phone.down.fill",
                        title: "End",
                        color: Color(red: 0.82, green: 0.25, blue: 0.22)
                    ) {
                        tutor.toggleConversation()
                        dismiss()
                    }
                    .accessibilityLabel("Avsluta samtal med Agneta")
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 30)
            }
            .padding(.horizontal, 24)
        }
        .preferredColorScheme(.dark)
        .task {
            withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
            ringtone.start()
            if !tutor.isConversationMode {
                tutor.toggleConversation()
            }
        }
        .onChange(of: tutor.isListening) { _, listening in
            guard listening, connectedAt == nil else { return }
            connectedAt = Date()
            ringtone.stop()
            withAnimation(.easeOut(duration: 0.25)) {
                isConnecting = false
                isPulsing = false
            }
        }
        .onChange(of: tutor.isConversationMode) { _, active in
            if !active {
                ringtone.stop()
                isConnecting = false
                isPulsing = false
                dismiss()
            }
        }
        .onDisappear {
            ringtone.stop()
            if tutor.isConversationMode { tutor.toggleConversation() }
        }
    }

    private func callControl(
        symbol: String,
        title: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .medium, design: .default))
                    .frame(width: 64, height: 64)
                    .background(color, in: Circle())
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .foregroundStyle(.white)
            .frame(width: 88)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func durationString(from start: Date, to now: Date) -> String {
        let elapsedSeconds = max(0, Int(now.timeIntervalSince(start)))
        return String(format: "%02d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
    }
}
