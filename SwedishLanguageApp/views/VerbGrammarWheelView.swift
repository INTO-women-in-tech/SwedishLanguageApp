import AVFoundation
import SwiftUI
import UIKit

// MARK: - SOUND & HAPTIC FEEDBACK ENGINE

private final class WheelAudioPlayerStore: @unchecked Sendable {
    private let audioQueue = DispatchQueue(label: "app.tama.verb-wheel-audio", qos: .userInteractive)
    private var tickPlayers: [AVAudioPlayer] = []
    private var tickPlayerIndex = 0
    private var snapPlayer: AVAudioPlayer?
    private var chimePlayer: AVAudioPlayer?
    private var isPrepared = false

    func prepare(tickWave: Data, snapWave: Data, chimeWave: Data) {
        audioQueue.async { [weak self] in
            guard let self, !self.isPrepared else { return }
            self.isPrepared = true
            Self.configureAmbientSessionIfSafe()

            var preparedTicks: [AVAudioPlayer] = []
            for _ in 0..<4 {
                if let player = try? AVAudioPlayer(data: tickWave, fileTypeHint: AVFileType.wav.rawValue) {
                    player.volume = 0.42
                    player.prepareToPlay()
                    preparedTicks.append(player)
                }
            }
            self.tickPlayers = preparedTicks

            if let snap = try? AVAudioPlayer(data: snapWave, fileTypeHint: AVFileType.wav.rawValue) {
                snap.volume = 0.46
                snap.prepareToPlay()
                self.snapPlayer = snap
            }

            if let chime = try? AVAudioPlayer(data: chimeWave, fileTypeHint: AVFileType.wav.rawValue) {
                chime.volume = 0.48
                chime.prepareToPlay()
                self.chimePlayer = chime
            }
        }
    }

    func playTick() {
        audioQueue.async { [weak self] in
            guard let self, !self.tickPlayers.isEmpty else { return }
            let player = self.tickPlayers[self.tickPlayerIndex % self.tickPlayers.count]
            self.tickPlayerIndex += 1
            player.currentTime = 0
            player.play()
        }
    }

    func playSnap() {
        audioQueue.async { [weak self] in
            guard let self, let player = self.snapPlayer else { return }
            player.currentTime = 0
            player.play()
        }
    }

    func playChime() {
        audioQueue.async { [weak self] in
            guard let self, let player = self.chimePlayer else { return }
            player.currentTime = 0
            player.play()
        }
    }

    private static func configureAmbientSessionIfSafe() {
        let session = AVAudioSession.sharedInstance()
        guard session.category != .playAndRecord else { return }
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }
}

@MainActor
final class VerbWheelFeedbackEngine {
    static let shared = VerbWheelFeedbackEngine()

    private let audioStore = WheelAudioPlayerStore()
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let notificationFeedback = UINotificationFeedbackGenerator()
    private var didPrepareAudio = false

    private init() {}

    func prepare() {
        lightImpact.prepare()
        mediumImpact.prepare()
        notificationFeedback.prepare()

        guard !didPrepareAudio else { return }
        didPrepareAudio = true
        audioStore.prepare(
            tickWave: Self.makeWoodenTickWave(),
            snapWave: Self.makeWarmSnapWave(),
            chimeWave: Self.makeAddVerbChimeWave()
        )
    }

    func playNotchTick(soundEnabled: Bool) {
        lightImpact.impactOccurred(intensity: 0.72)
        lightImpact.prepare()
        // Tapping sound removed - haptic feedback only
    }

    func playSettleSnap(soundEnabled: Bool) {
        mediumImpact.impactOccurred(intensity: 0.65)
        mediumImpact.prepare()
        // Tapping sound removed - haptic feedback only
    }

    func playVerbAdded(soundEnabled: Bool) {
        notificationFeedback.notificationOccurred(.success)
        notificationFeedback.prepare()
        guard soundEnabled else { return }
        audioStore.playChime()
    }

    nonisolated private static func makeWoodenTickWave() -> Data {
        let sampleRate = 22_050
        let duration = 0.024
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)

        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let attack = min(1.0, t / 0.0012)
            let decay = exp(-t * 175.0)
            let body = sin(2.0 * .pi * 920.0 * t) * 0.65
                + sin(2.0 * .pi * 1_680.0 * t) * 0.35
                + sin(2.0 * .pi * 2_450.0 * t) * 0.15
            let val = max(-1.0, min(1.0, body * attack * decay * 0.52))
            samples[i] = Int16(val * Double(Int16.max))
        }
        return encodePCM16Wave(samples: samples, sampleRate: sampleRate)
    }

    nonisolated private static func makeWarmSnapWave() -> Data {
        let sampleRate = 22_050
        let duration = 0.075
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)

        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let attack = min(1.0, t / 0.003)
            let decay = exp(-t * 52.0)
            let tone = sin(2.0 * .pi * 523.25 * t) * 0.65 + sin(2.0 * .pi * 783.99 * t) * 0.35
            let val = max(-1.0, min(1.0, tone * attack * decay * 0.42))
            samples[i] = Int16(val * Double(Int16.max))
        }
        return encodePCM16Wave(samples: samples, sampleRate: sampleRate)
    }

    nonisolated private static func makeAddVerbChimeWave() -> Data {
        let sampleRate = 22_050
        let duration = 0.24
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)

        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let note1Env = min(1.0, t / 0.006) * exp(-t * 16.0)
            let note2T = max(0.0, t - 0.075)
            let note2Env = t >= 0.075 ? min(1.0, note2T / 0.006) * exp(-note2T * 14.0) : 0.0
            let tone = sin(2.0 * .pi * 587.33 * t) * note1Env * 0.5
                + sin(2.0 * .pi * 880.0 * note2T) * note2Env * 0.5
            let val = max(-1.0, min(1.0, tone * 0.45))
            samples[i] = Int16(val * Double(Int16.max))
        }
        return encodePCM16Wave(samples: samples, sampleRate: sampleRate)
    }

    nonisolated private static func encodePCM16Wave(samples: [Int16], sampleRate: Int) -> Data {
        var pcm = Data(capacity: samples.count * 2)
        for sample in samples {
            let bits = UInt16(bitPattern: sample)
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

    nonisolated private static func appendUInt16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0x00ff))
        data.append(UInt8((value >> 8) & 0x00ff))
    }

    nonisolated private static func appendUInt32(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0x00ff))
        data.append(UInt8((value >> 8) & 0x00ff))
        data.append(UInt8((value >> 16) & 0x00ff))
        data.append(UInt8((value >> 24) & 0x00ff))
    }
}

// MARK: - LEARN PAGE SECTION (EMBEDDED CHART + NAVIGATION)

struct LearnVerbWheelSection: View {
    @State private var store = VerbWheelStore.shared
    @State private var selectedTense: VerbTense = .presens
    @State private var previewRotation: Double = -60
    @State private var showingAddVerb = false
    @AppStorage("verbWheel.soundEnabled") private var soundEnabled = true

    private var activeVerb: VerbWheelEntry { store.selectedVerb }

    private var quickVerbs: [VerbWheelEntry] {
        Array(store.allVerbs.prefix(6))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("SWEDISH VERB WHEEL")
                        .font(.caption.bold())
                        .tracking(1.1)
                        .foregroundStyle(CozyTheme.warmTerracotta)
                    Text("Spin to look up all 6 tenses.")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                Spacer()
                Button {
                    showingAddVerb = true
                } label: {
                    Label("Add verb", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.forestMoss)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(CozyTheme.forestMoss.opacity(0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(CozyTheme.forestMoss.opacity(0.22)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add a custom Swedish verb")
            }

            VStack(spacing: 16) {
                // Quick verb pills right inside the Learn page section
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(quickVerbs) { verb in
                            let isSelected = verb.id == activeVerb.id
                            Button {
                                VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
                                withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                                    store.selectedVerbID = verb.id
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(verb.regularity == .regular ? CozyTheme.forestMoss : CozyTheme.warmTerracotta)
                                        .frame(width: 6, height: 6)
                                    Text(verb.infinitiv)
                                        .font(.subheadline.weight(.semibold))
                                }
                                .foregroundStyle(isSelected ? CozyTheme.linenCream : CozyTheme.espressoBrown)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    isSelected ? CozyTheme.forestMoss : CozyTheme.warmOat,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        isSelected ? CozyTheme.forestMoss : CozyTheme.surfaceOutline
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 2)
                }

                // Animated preview chart + live conjugation summary
                HStack(spacing: 16) {
                    NavigationLink {
                        VerbGrammarWheelView()
                    } label: {
                        VerbWheelMiniChart(
                            verb: activeVerb,
                            rotationDegrees: previewRotation,
                            selectedTense: selectedTense
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open interactive verb grammar wheel for \(activeVerb.infinitiv)")

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Text(activeVerb.regularity.title.uppercased())
                                .font(.caption2.bold())
                                .tracking(0.8)
                                .foregroundStyle(
                                    activeVerb.regularity == .regular
                                        ? CozyTheme.forestMoss
                                        : CozyTheme.warmTerracotta
                                )
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    (activeVerb.regularity == .regular
                                        ? CozyTheme.forestMoss
                                        : CozyTheme.warmTerracotta).opacity(0.12),
                                    in: Capsule()
                                )
                            Spacer(minLength: 0)
                            SpeakButton(text: activeVerb.spokenForm(for: selectedTense))
                                .scaleEffect(0.84)
                        }

                        Text(selectedTense.swedishTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CozyTheme.mutedCocoa)

                        Text(activeVerb.form(for: selectedTense))
                            .font(.system(size: 24, weight: .bold, design: .default))
                            .foregroundStyle(CozyTheme.espressoBrown)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .contentTransition(.numericText())

                        Text(activeVerb.english)
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                            .lineLimit(1)

                        Button {
                            rotatePreviewToNextTense()
                        } label: {
                            Label("Spin step", systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CozyTheme.forestMoss)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(CozyTheme.forestMoss.opacity(0.10), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Tappable 6-tense reference strip synced with the animated wheel
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(VerbTense.allCases) { tense in
                        let isSelected = tense == selectedTense
                        Button {
                            rotatePreview(to: tense)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tense.shortWheelTitle)
                                    .font(.caption2.bold())
                                    .foregroundStyle(isSelected ? CozyTheme.linenCream.opacity(0.88) : CozyTheme.warmTerracotta)
                                Text(activeVerb.form(for: tense))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(isSelected ? CozyTheme.linenCream : CozyTheme.espressoBrown)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? tense.wedgeColor : CozyTheme.warmOat.opacity(0.85),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(isSelected ? tense.wedgeColor : CozyTheme.surfaceOutline)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                NavigationLink {
                    VerbGrammarWheelView()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "dial.high.fill")
                            .font(.subheadline.weight(.semibold))
                        Text("Open Interactive Verb Wheel")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(store.allVerbs.count) verbs")
                            .font(.caption.weight(.medium))
                            .opacity(0.85)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .background(CozyTheme.forestMoss, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 23))
            .overlay(RoundedRectangle(cornerRadius: 23).strokeBorder(CozyTheme.surfaceOutline))
            .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 10, x: 0, y: 4)
        }
        .onAppear {
            VerbWheelFeedbackEngine.shared.prepare()
            previewRotation = -Double(selectedTense.index) * 60.0
        }
        .sheet(isPresented: $showingAddVerb) {
            AddCustomVerbSheet { _ in
                rotatePreview(to: .infinitiv)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    private func rotatePreviewToNextTense() {
        let nextIndex = (selectedTense.index + 1) % VerbTense.allCases.count
        let nextTense = VerbTense.allCases[nextIndex]
        VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
            selectedTense = nextTense
            previewRotation -= 60.0
        }
    }

    private func rotatePreview(to tense: VerbTense) {
        let target = shortestRotation(from: previewRotation, toTenseIndex: tense.index)
        VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
        withAnimation(.spring(response: 0.48, dampingFraction: 0.76)) {
            selectedTense = tense
            previewRotation = target
        }
    }
}

private struct VerbWheelMiniChart: View {
    let verb: VerbWheelEntry
    let rotationDegrees: Double
    let selectedTense: VerbTense

    var body: some View {
        ZStack(alignment: .top) {
            ZStack {
                Circle()
                    .fill(CozyTheme.toastedAlmond.opacity(0.55))
                    .frame(width: 132, height: 132)
                    .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline, lineWidth: 1.5))

                ZStack {
                    ForEach(VerbTense.allCases) { tense in
                        let startAngle = Double(tense.index) * 60.0 - 30.0
                        let endAngle = startAngle + 60.0
                        VerbWedgeShape(
                            startAngle: startAngle,
                            endAngle: endAngle,
                            innerRadiusRatio: 0.34
                        )
                        .fill(tense.wedgeColor.opacity(tense == selectedTense ? 0.92 : 0.56))
                        .overlay(
                            VerbWedgeShape(
                                startAngle: startAngle,
                                endAngle: endAngle,
                                innerRadiusRatio: 0.34
                            )
                            .stroke(CozyTheme.linenCream, lineWidth: 1.8)
                        )
                    }
                }
                .frame(width: 118, height: 118)
                .rotationEffect(.degrees(rotationDegrees))

                Circle()
                    .fill(CozyTheme.linenCream)
                    .frame(width: 48, height: 48)
                    .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline, lineWidth: 1.5))
                    .shadow(color: CozyTheme.espressoBrown.opacity(0.12), radius: 4, x: 0, y: 2)

                Text(verb.infinitiv)
                    .font(.system(size: 11, weight: .bold, design: .default))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .frame(width: 40)
            }
            .frame(width: 132, height: 132)

            WheelPointerNeedle()
                .frame(width: 16, height: 16)
                .offset(y: -4)
        }
        .frame(width: 132, height: 136)
    }
}

// MARK: - FULL INTERACTIVE VERB GRAMMAR WHEEL VIEW

private enum VerbFilterMode: String, CaseIterable, Identifiable {
    case all = "All"
    case regular = "Regular"
    case irregular = "Irregular"
    case custom = "My Verbs"

    var id: String { rawValue }
}

struct VerbGrammarWheelView: View {
    @State private var store = VerbWheelStore.shared
    @State private var filterMode: VerbFilterMode = .all
    @State private var searchText = ""
    @State private var rotationDegrees: Double = 0
    @State private var dragStartAngle: Double?
    @State private var lastDragSampleAngle: Double?
    @State private var lastStepIndex: Int = 0
    @State private var pointerKickDegrees: Double = 0
    @State private var showingAddVerb = false
    @AppStorage("verbWheel.soundEnabled") private var soundEnabled = true

    private var activeVerb: VerbWheelEntry { store.selectedVerb }

    private var activeTense: VerbTense {
        let index = tenseIndex(for: rotationDegrees)
        return VerbTense.allCases[index]
    }

    private var filteredVerbs: [VerbWheelEntry] {
        let base: [VerbWheelEntry]
        switch filterMode {
        case .all:
            base = store.allVerbs
        case .regular:
            base = store.allVerbs.filter { $0.regularity == .regular }
        case .irregular:
            base = store.allVerbs.filter { $0.regularity == .irregular }
        case .custom:
            base = store.customVerbs
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return base }
        return base.filter {
            $0.infinitiv.localizedCaseInsensitiveContains(query)
                || $0.english.localizedCaseInsensitiveContains(query)
                || $0.presens.localizedCaseInsensitiveContains(query)
                || $0.preteritum.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 18) {
                    verbFilterAndPickerBar

                    wheelStageCard

                    activeTenseDetailCard

                    allFormsQuickChart
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 34)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Verb Grammar Wheel")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 12) {
                    Button {
                        soundEnabled.toggle()
                        if soundEnabled {
                            VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: true)
                        }
                    } label: {
                        Image(systemName: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .foregroundStyle(soundEnabled ? CozyTheme.forestMoss : CozyTheme.mutedCocoa)
                    }
                    .accessibilityLabel(soundEnabled ? "Mute wheel sound effects" : "Enable wheel sound effects")

                    Button {
                        showingAddVerb = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(CozyTheme.forestMoss)
                    }
                    .accessibilityLabel("Add custom verb")
                }
            }
        }
        .onAppear {
            VerbWheelFeedbackEngine.shared.prepare()
            lastStepIndex = notchStepIndex(for: rotationDegrees)
        }
        .sheet(isPresented: $showingAddVerb) {
            AddCustomVerbSheet { _ in
                spinToTense(.infinitiv, playSnap: false)
                VerbWheelFeedbackEngine.shared.playVerbAdded(soundEnabled: soundEnabled)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Filter & Verb Picker

    private var verbFilterAndPickerBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.forestMoss)
                    TextField("Search Swedish or English verb…", text: $searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.subheadline)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(CozyTheme.mutedCocoa)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(CozyTheme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(VerbFilterMode.allCases) { mode in
                        let selected = filterMode == mode
                        Button {
                            VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                filterMode = mode
                            }
                        } label: {
                            Text(mode == .custom ? "\(mode.rawValue) (\(store.customVerbs.count))" : mode.rawValue)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selected ? .white : CozyTheme.espressoBrown)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    selected ? CozyTheme.warmTerracotta : CozyTheme.surface,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        selected ? CozyTheme.warmTerracotta : CozyTheme.surfaceOutline
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if filteredVerbs.isEmpty {
                HStack(spacing: 10) {
                    Text(filterMode == .custom ? "You haven’t added any custom verbs yet." : "No matching verbs found.")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Spacer()
                    if filterMode == .custom {
                        Button("Add verb") {
                            showingAddVerb = true
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.forestMoss)
                    }
                }
                .padding(12)
                .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(CozyTheme.surfaceOutline))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filteredVerbs) { verb in
                            let isSelected = verb.id == activeVerb.id
                            Button {
                                VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.8)) {
                                    store.selectedVerbID = verb.id
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(
                                            verb.regularity == .regular
                                                ? CozyTheme.forestMoss
                                                : CozyTheme.warmTerracotta
                                        )
                                        .frame(width: 7, height: 7)
                                    Text(verb.infinitiv)
                                        .font(.subheadline.weight(.bold))
                                    Text("· \(verb.english)")
                                        .font(.caption)
                                        .opacity(isSelected ? 0.88 : 0.72)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(isSelected ? CozyTheme.linenCream : CozyTheme.espressoBrown)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? CozyTheme.forestMoss : CozyTheme.linenCream,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        isSelected ? CozyTheme.forestMoss : CozyTheme.surfaceOutline
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if verb.isCustom {
                                    Button(role: .destructive) {
                                        store.deleteCustomVerb(id: verb.id)
                                    } label: {
                                        Label("Delete custom verb", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Physical Rotating Wheel Stage

    private var wheelStageCard: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(activeVerb.groupHint)
                        .font(.caption.bold())
                        .tracking(0.8)
                        .foregroundStyle(
                            activeVerb.regularity == .regular
                                ? CozyTheme.forestMoss
                                : CozyTheme.warmTerracotta
                        )
                    Text("Drag the wheel with your finger")
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                Spacer()
                if activeVerb.isCustom {
                    Button(role: .destructive) {
                        store.deleteCustomVerb(id: activeVerb.id)
                    } label: {
                        Label("Delete", systemImage: "trash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CozyTheme.warmTerracotta)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(CozyTheme.warmTerracotta.opacity(0.10), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            interactiveWheel
                .padding(.top, 4)

            HStack(spacing: 14) {
                Button {
                    stepTense(by: -1)
                } label: {
                    Label("Previous", systemImage: "rotate.left")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CozyTheme.warmOat, in: Capsule())
                        .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
                }
                .buttonStyle(.plain)

                Spacer()

                Text(activeTense.swedishTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(activeTense.wedgeColor)
                    .contentTransition(.numericText())

                Spacer()

                Button {
                    stepTense(by: 1)
                } label: {
                    Label("Next", systemImage: "rotate.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CozyTheme.warmOat, in: Capsule())
                        .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(CozyTheme.surfaceOutline))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 14, x: 0, y: 6)
    }

    private var interactiveWheel: some View {
        let outerDiameter: CGFloat = 312
        let wheelDiameter: CGFloat = 280
        let labelRadius: CGFloat = 94
        let hubDiameter: CGFloat = 96

        return ZStack(alignment: .top) {
            ZStack {
                // Outer crafted wooden/almond bezel with 36 precision dial ticks
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [CozyTheme.linenCream, CozyTheme.toastedAlmond.opacity(0.75)],
                            center: .center,
                            startRadius: wheelDiameter * 0.42,
                            endRadius: outerDiameter * 0.5
                        )
                    )
                    .frame(width: outerDiameter, height: outerDiameter)
                    .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline, lineWidth: 1.5))
                    .shadow(color: CozyTheme.espressoBrown.opacity(0.10), radius: 10, x: 0, y: 5)

                ForEach(0..<36, id: \.self) { tick in
                    let isMajor = tick % 6 == 0
                    Capsule()
                        .fill(isMajor ? CozyTheme.warmTerracotta.opacity(0.8) : CozyTheme.mutedCocoa.opacity(0.32))
                        .frame(width: isMajor ? 2.5 : 1.5, height: isMajor ? 9 : 5)
                        .offset(y: -(outerDiameter * 0.5 - 8))
                        .rotationEffect(.degrees(Double(tick) * 10.0))
                }

                // Rotating 6-wedge tense dial
                ZStack {
                    ForEach(VerbTense.allCases) { tense in
                        let startAngle = Double(tense.index) * 60.0 - 30.0
                        let endAngle = startAngle + 60.0
                        let isSelected = tense == activeTense

                        VerbWedgeShape(
                            startAngle: startAngle,
                            endAngle: endAngle,
                            innerRadiusRatio: 0.32
                        )
                        .fill(
                            tense.wedgeColor.opacity(isSelected ? 0.94 : 0.66)
                        )
                        .overlay(
                            VerbWedgeShape(
                                startAngle: startAngle,
                                endAngle: endAngle,
                                innerRadiusRatio: 0.32
                            )
                            .stroke(CozyTheme.linenCream, lineWidth: 2.5)
                        )
                        .onTapGesture {
                            spinToTense(tense, playSnap: true)
                        }
                    }

                    // Inner accent ring
                    Circle()
                        .strokeBorder(CozyTheme.linenCream.opacity(0.85), lineWidth: 2)
                        .frame(width: wheelDiameter * 0.99, height: wheelDiameter * 0.99)
                        .allowsHitTesting(false)

                    // Counter-rotated wedge labels so text stays readable while spinning
                    ForEach(VerbTense.allCases) { tense in
                        let bisectorRadians = (Double(tense.index) * 60.0 - 90.0) * .pi / 180.0
                        let isSelected = tense == activeTense

                        VStack(spacing: 2) {
                            Text(tense.shortWheelTitle.uppercased())
                                .font(.system(size: 8.5, weight: .bold, design: .default))
                                .tracking(0.5)
                                .foregroundStyle(.white.opacity(isSelected ? 0.96 : 0.84))
                            Text(activeVerb.form(for: tense))
                                .font(.system(size: isSelected ? 12.5 : 11.5, weight: .bold, design: .default))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .frame(width: 78)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(isSelected ? 0.22 : 0.10))
                        )
                        .rotationEffect(.degrees(-rotationDegrees))
                        .offset(
                            x: cos(bisectorRadians) * labelRadius,
                            y: sin(bisectorRadians) * labelRadius
                        )
                        .allowsHitTesting(false)
                    }
                }
                .frame(width: wheelDiameter, height: wheelDiameter)
                .rotationEffect(.degrees(rotationDegrees))
                .contentShape(Circle())
                .highPriorityGesture(wheelDragGesture(diameter: wheelDiameter))

                // Stationary cozy center hub
                Button {
                    VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
                    SwedishSpeechService.shared.speak(activeVerb.infinitiveWithParticle)
                } label: {
                    VStack(spacing: 3) {
                        Text(activeVerb.infinitiv)
                            .font(.system(size: 18, weight: .bold, design: .default))
                            .foregroundStyle(CozyTheme.espressoBrown)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(activeVerb.english)
                            .font(.system(size: 10.5, weight: .medium, design: .default))
                            .foregroundStyle(CozyTheme.mutedCocoa)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 10, weight: .semibold, design: .default))
                            .foregroundStyle(CozyTheme.forestMoss)
                            .padding(.top, 1)
                    }
                    .padding(.horizontal, 10)
                    .frame(width: hubDiameter, height: hubDiameter)
                    .background(CozyTheme.linenCream, in: Circle())
                    .overlay(Circle().strokeBorder(CozyTheme.toastedAlmond, lineWidth: 3))
                    .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline, lineWidth: 1))
                    .shadow(color: CozyTheme.espressoBrown.opacity(0.14), radius: 8, x: 0, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Speak \(activeVerb.infinitiveWithParticle), meaning \(activeVerb.english)")
            }
            .frame(width: outerDiameter, height: outerDiameter)

            // Top pointer needle that kicks slightly when a notch clicks past
            WheelPointerNeedle()
                .frame(width: 26, height: 26)
                .rotationEffect(.degrees(pointerKickDegrees), anchor: .top)
                .offset(y: -8)
                .shadow(color: CozyTheme.espressoBrown.opacity(0.18), radius: 3, x: 0, y: 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: stepTense(by: 1)
            case .decrement: stepTense(by: -1)
            @unknown default: break
            }
        }
    }

    // MARK: - Active Tense Detail Card

    private var activeTenseDetailCard: some View {
        let tense = activeTense
        let form = activeVerb.form(for: tense)
        let example = activeVerb.example(for: tense)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("\(tense.swedishTitle) · \(tense.englishTitle)")
                            .font(.caption.bold())
                            .tracking(0.8)
                            .textCase(.uppercase)
                            .foregroundStyle(tense.wedgeColor)
                    }
                    Text(tense.patternHint)
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                Spacer()
                SpeakButton(text: activeVerb.spokenForm(for: tense))
            }

            Text(form)
                .font(.system(size: 34, weight: .bold, design: .default))
                .foregroundStyle(CozyTheme.espressoBrown)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(tense.explanation)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.warmCharcoal)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(example.swedish)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                    Text(example.english)
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                SpeakButton(text: example.swedish)
                    .scaleEffect(0.86)
            }
            .padding(13)
            .background(CozyTheme.warmOat.opacity(0.85), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CozyTheme.surfaceOutline))
        }
        .padding(18)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 10, x: 0, y: 4)
        .animation(.easeInOut(duration: 0.2), value: tense)
        .animation(.easeInOut(duration: 0.2), value: activeVerb.id)
    }

    // MARK: - Complete 6-Tense Reference Table

    private var allFormsQuickChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ALL TENSES FOR “\(activeVerb.infinitiv.uppercased())”")
                .font(.caption.bold())
                .tracking(1.1)
                .foregroundStyle(CozyTheme.warmTerracotta)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(VerbTense.allCases) { tense in
                    let isSelected = tense == activeTense
                    Button {
                        spinToTense(tense, playSnap: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(tense.swedishTitle)
                                    .font(.caption.bold())
                                    .foregroundStyle(isSelected ? .white.opacity(0.92) : tense.wedgeColor)
                                Spacer()
                                Text(tense.englishTitle)
                                    .font(.caption2)
                                    .foregroundStyle(isSelected ? .white.opacity(0.78) : CozyTheme.mutedCocoa)
                            }
                            Text(activeVerb.form(for: tense))
                                .font(.headline.weight(.bold))
                                .foregroundStyle(isSelected ? .white : CozyTheme.espressoBrown)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            isSelected ? tense.wedgeColor : CozyTheme.surface,
                            in: RoundedRectangle(cornerRadius: 16)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(isSelected ? tense.wedgeColor : CozyTheme.surfaceOutline)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
    }

    // MARK: - Drag & Spin Physics

    private func wheelDragGesture(diameter: CGFloat) -> some Gesture {
        let center = CGPoint(x: diameter / 2, y: diameter / 2)
        return DragGesture(minimumDistance: 6, coordinateSpace: .local)
            .onChanged { value in
                let dx = value.location.x - center.x
                let dy = value.location.y - center.y
                guard hypot(dx, dy) > 22 else { return }

                let currentAngle = polarAngleDegrees(for: value.location, center: center)
                if let previousAngle = dragStartAngle {
                    let delta = wrappedAngleDelta(from: previousAngle, to: currentAngle)
                    rotationDegrees += delta
                    lastDragSampleAngle = previousAngle
                    handleBoundaryCrossingIfNeeded(delta: delta)
                }
                dragStartAngle = currentAngle
            }
            .onEnded { value in
                defer {
                    dragStartAngle = nil
                    lastDragSampleAngle = nil
                }

                let endAngle = polarAngleDegrees(for: value.location, center: center)
                let predictedAngle = polarAngleDegrees(for: value.predictedEndLocation, center: center)
                let throwDelta = wrappedAngleDelta(from: endAngle, to: predictedAngle)
                let recentDelta = lastDragSampleAngle.map { wrappedAngleDelta(from: $0, to: endAngle) } ?? 0

                // Combine recent drag direction with predicted flick inertia for a natural spin
                let momentumDegrees: Double
                if abs(throwDelta) > 6 && (throwDelta * recentDelta >= 0) {
                    momentumDegrees = max(-180, min(180, throwDelta * 0.45))
                } else {
                    momentumDegrees = max(-90, min(90, recentDelta * 2.2))
                }

                let projected = rotationDegrees + momentumDegrees
                let snapped = (projected / 60.0).rounded() * 60.0

                withAnimation(.spring(response: 0.48, dampingFraction: 0.76)) {
                    rotationDegrees = snapped
                }
                lastStepIndex = notchStepIndex(for: snapped)
                VerbWheelFeedbackEngine.shared.playSettleSnap(soundEnabled: soundEnabled)
            }
    }

    private func handleBoundaryCrossingIfNeeded(delta: Double) {
        let step = notchStepIndex(for: rotationDegrees)
        guard step != lastStepIndex else { return }
        lastStepIndex = step
        VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)

        let kickDirection: Double = delta >= 0 ? 9 : -9
        withAnimation(.interactiveSpring(response: 0.14, dampingFraction: 0.5)) {
            pointerKickDegrees = kickDirection
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 75_000_000)
            withAnimation(.spring(response: 0.24, dampingFraction: 0.58)) {
                pointerKickDegrees = 0
            }
        }
    }

    private func spinToTense(_ tense: VerbTense, playSnap: Bool) {
        let target = shortestRotation(from: rotationDegrees, toTenseIndex: tense.index)
        if playSnap {
            VerbWheelFeedbackEngine.shared.playSettleSnap(soundEnabled: soundEnabled)
        }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.76)) {
            rotationDegrees = target
        }
        lastStepIndex = notchStepIndex(for: target)
    }

    private func stepTense(by offset: Int) {
        let nextIndex = (activeTense.index + offset + VerbTense.allCases.count) % VerbTense.allCases.count
        let target = rotationDegrees - Double(offset) * 60.0
        VerbWheelFeedbackEngine.shared.playNotchTick(soundEnabled: soundEnabled)
        withAnimation(.spring(response: 0.44, dampingFraction: 0.74)) {
            rotationDegrees = target
        }
        lastStepIndex = notchStepIndex(for: target)
        _ = nextIndex
    }

    private func polarAngleDegrees(for point: CGPoint, center: CGPoint) -> Double {
        atan2(point.y - center.y, point.x - center.x) * 180.0 / .pi
    }

    private func wrappedAngleDelta(from start: Double, to end: Double) -> Double {
        var delta = end - start
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return delta
    }

    private func tenseIndex(for degrees: Double) -> Int {
        let normalized = ((-degrees).truncatingRemainder(dividingBy: 360.0) + 360.0)
            .truncatingRemainder(dividingBy: 360.0)
        return Int((normalized + 30.0).truncatingRemainder(dividingBy: 360.0) / 60.0) % VerbTense.allCases.count
    }

    private func notchStepIndex(for degrees: Double) -> Int {
        Int(floor((degrees + 30.0) / 60.0))
    }
}

// MARK: - ADD CUSTOM VERB SHEET

struct AddCustomVerbSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var store = VerbWheelStore.shared
    @AppStorage("verbWheel.soundEnabled") private var soundEnabled = true

    @State private var infinitiv = ""
    @State private var english = ""
    @State private var regularity: VerbRegularity = .regular
    @State private var regularPattern: RegularVerbPattern = .group1
    @State private var presens = ""
    @State private var preteritum = ""
    @State private var supinum = ""
    @State private var didManuallyEditForms = false

    let onSave: (VerbWheelEntry) -> Void

    private var cleanedInfinitiv: String {
        VerbWheelEntry.cleanedBaseInfinitive(infinitiv)
    }

    private var canSave: Bool {
        !cleanedInfinitiv.isEmpty
            && !english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !presens.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !preteritum.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !supinum.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var previewPerfekt: String {
        let trimmed = supinum.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "har + supinum" : "har \(trimmed)"
    }

    private var previewPluskvamperfekt: String {
        let trimmed = supinum.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "hade + supinum" : "hade \(trimmed)"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add any regular or irregular Swedish verb to your rotating grammar wheel.")
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("BASE VERB")
                                .font(.caption.bold())
                                .tracking(1.0)
                                .foregroundStyle(CozyTheme.warmTerracotta)

                            TextField("Infinitiv (e.g. baka or att baka)", text: $infinitiv)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .verbFieldStyle()
                                .onChange(of: infinitiv) { _, _ in
                                    applyRegularSuggestionIfNeeded()
                                }

                            TextField("English meaning (e.g. to bake)", text: $english)
                                .textInputAutocapitalization(.never)
                                .verbFieldStyle()
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("VERB TYPE")
                                .font(.caption.bold())
                                .tracking(1.0)
                                .foregroundStyle(CozyTheme.warmTerracotta)

                            Picker("Verb type", selection: $regularity) {
                                ForEach(VerbRegularity.allCases) { type in
                                    Text(type.title).tag(type)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: regularity) { _, newValue in
                                if newValue == .regular {
                                    applyRegularSuggestionIfNeeded()
                                }
                            }

                            if regularity == .regular {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(RegularVerbPattern.allCases) { pattern in
                                            let selected = pattern == regularPattern
                                            Button {
                                                regularPattern = pattern
                                                didManuallyEditForms = false
                                                applyRegularSuggestionIfNeeded()
                                            } label: {
                                                Text(pattern.shortLabel)
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(selected ? .white : CozyTheme.espressoBrown)
                                                    .padding(.horizontal, 11)
                                                    .padding(.vertical, 7)
                                                    .background(
                                                        selected ? CozyTheme.forestMoss : CozyTheme.surface,
                                                        in: Capsule()
                                                    )
                                                    .overlay(
                                                        Capsule().strokeBorder(
                                                            selected ? CozyTheme.forestMoss : CozyTheme.surfaceOutline
                                                        )
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("CONJUGATED FORMS")
                                    .font(.caption.bold())
                                    .tracking(1.0)
                                    .foregroundStyle(CozyTheme.warmTerracotta)
                                Spacer()
                                if regularity == .regular && !cleanedInfinitiv.isEmpty {
                                    Button("Auto-fill endings") {
                                        didManuallyEditForms = false
                                        applyRegularSuggestionIfNeeded()
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(CozyTheme.forestMoss)
                                }
                            }

                            TextField("Presens (e.g. bakar)", text: formBinding(\.presens))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .verbFieldStyle()

                            TextField("Preteritum (e.g. bakade)", text: formBinding(\.preteritum))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .verbFieldStyle()

                            TextField("Supinum (e.g. bakat)", text: formBinding(\.supinum))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .verbFieldStyle()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("COMPOUND TENSES PREVIEW")
                                .font(.caption.bold())
                                .tracking(1.0)
                                .foregroundStyle(CozyTheme.warmTerracotta)
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Perfekt")
                                        .font(.caption)
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                    Text(previewPerfekt)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(CozyTheme.espressoBrown)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("Pluskvamperfekt")
                                        .font(.caption)
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                    Text(previewPluskvamperfekt)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(CozyTheme.espressoBrown)
                                }
                            }
                            .padding(14)
                            .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CozyTheme.surfaceOutline))
                        }

                        Button {
                            saveVerb()
                        } label: {
                            Label("Add to Verb Wheel", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CozyTheme.forestMoss)
                        .disabled(!canSave)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("New Swedish Verb")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(CozyTheme.forestMoss)
                }
            }
        }
    }

    private func formBinding(_ keyPath: ReferenceWritableKeyPath<AddCustomVerbSheet, String>) -> Binding<String> {
        switch keyPath {
        case \.presens:
            Binding(
                get: { presens },
                set: {
                    presens = $0
                    didManuallyEditForms = true
                }
            )
        case \.preteritum:
            Binding(
                get: { preteritum },
                set: {
                    preteritum = $0
                    didManuallyEditForms = true
                }
            )
        default:
            Binding(
                get: { supinum },
                set: {
                    supinum = $0
                    didManuallyEditForms = true
                }
            )
        }
    }

    private func applyRegularSuggestionIfNeeded() {
        guard regularity == .regular, !didManuallyEditForms else { return }
        guard !cleanedInfinitiv.isEmpty else {
            presens = ""
            preteritum = ""
            supinum = ""
            return
        }
        let forms = regularPattern.conjugate(infinitiv: cleanedInfinitiv)
        presens = forms.presens
        preteritum = forms.preteritum
        supinum = forms.supinum
    }

    private func saveVerb() {
        let hint = regularity == .regular
            ? "Custom · \(regularPattern.shortLabel)"
            : "Custom · Irregular"
        let entry = store.addCustomVerb(
            infinitiv: cleanedInfinitiv,
            english: english,
            presens: presens,
            preteritum: preteritum,
            supinum: supinum,
            regularity: regularity,
            groupHint: hint
        )
        VerbWheelFeedbackEngine.shared.playVerbAdded(soundEnabled: soundEnabled)
        onSave(entry)
        dismiss()
    }
}

private extension View {
    func verbFieldStyle() -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CozyTheme.surfaceOutline))
    }
}

// MARK: - GEOMETRY HELPERS & SHAPES

private func shortestRotation(from currentDegrees: Double, toTenseIndex index: Int) -> Double {
    let desired = -Double(index) * 60.0
    var delta = (desired - currentDegrees).truncatingRemainder(dividingBy: 360.0)
    if delta > 180 { delta -= 360 }
    if delta < -180 { delta += 360 }
    return currentDegrees + delta
}

private struct VerbWedgeShape: Shape {
    let startAngle: Double
    let endAngle: Double
    let innerRadiusRatio: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerRadius = min(rect.width, rect.height) * 0.5
        let innerRadius = outerRadius * innerRadiusRatio

        // Offset by -90° so 0° sits at 12 o'clock
        let start = Angle.degrees(startAngle - 90)
        let end = Angle.degrees(endAngle - 90)

        var path = Path()
        path.addArc(center: center, radius: outerRadius, startAngle: start, endAngle: end, clockwise: false)
        path.addArc(center: center, radius: innerRadius, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}

private struct WheelPointerNeedle: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height

            ZStack(alignment: .top) {
                Path { path in
                    path.move(to: CGPoint(x: w * 0.5, y: h))
                    path.addLine(to: CGPoint(x: w * 0.14, y: h * 0.24))
                    path.addQuadCurve(
                        to: CGPoint(x: w * 0.86, y: h * 0.24),
                        control: CGPoint(x: w * 0.5, y: 0)
                    )
                    path.closeSubpath()
                }
                .fill(CozyTheme.warmTerracotta)
                .overlay(
                    Path { path in
                        path.move(to: CGPoint(x: w * 0.5, y: h))
                        path.addLine(to: CGPoint(x: w * 0.14, y: h * 0.24))
                        path.addQuadCurve(
                            to: CGPoint(x: w * 0.86, y: h * 0.24),
                            control: CGPoint(x: w * 0.5, y: 0)
                        )
                        path.closeSubpath()
                    }
                    .stroke(CozyTheme.linenCream, lineWidth: 1.8)
                )

                Circle()
                    .fill(CozyTheme.linenCream)
                    .frame(width: w * 0.26, height: w * 0.26)
                    .offset(y: h * 0.24)
            }
        }
    }
}
