import Foundation
import Combine
import AVFoundation

@MainActor
final class RestTimerStore: ObservableObject {
    @Published private(set) var state: RestTimerState
    @Published private(set) var now = Date()
    @Published private(set) var foregroundOnly = false

    private let scheduler: any TimerScheduler
    private let defaults: UserDefaults
    private var tickerTask: Task<Void, Never>?
    private var updatesTask: Task<Void, Never>?
    private var didLoad = false
    private var lastAnnouncedSecond: Int?
    private var isAppActive = true

    private static let storageKey = "rest-countdown-native-state-v1"

    init(
        scheduler: any TimerScheduler = AlarmKitTimerScheduler(),
        defaults: UserDefaults = .standard
    ) {
        self.scheduler = scheduler
        self.defaults = defaults
        self.state = Self.load(from: defaults)
        tickerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
            }
        }
        updatesTask = Task { [weak self] in
            guard let self else { return }
            let stream = await scheduler.alarmUpdates()
            for await ids in stream {
                await self.reconcile(alarmIDs: ids)
            }
        }
    }

    deinit {
        tickerTask?.cancel()
        updatesTask?.cancel()
    }

    var remainingSeconds: Int { state.remainingSeconds(at: now) }
    var progress: Double { state.progress(at: now) }

    func loadAndReconcile() async {
        guard !didLoad else { return }
        didLoad = true
        await reconcile()
    }

    func start(durationSeconds: Int) async {
        guard state.phase != .running else { return }
        guard RestTimerState.isValidDuration(durationSeconds) else {
            return
        }

        lastAnnouncedSecond = nil
        let startedAt = Date()

        do {
            var scheduled: ScheduledTimer?
            switch await scheduler.authorizationState {
            case .authorized:
                scheduled = try await scheduler.start(
                    durationSeconds: durationSeconds,
                    sets: state.sets + 1,
                    startedAt: startedAt
                )
            case .notDetermined:
                try await scheduler.requestAuthorization()
                scheduled = try await scheduler.start(
                    durationSeconds: durationSeconds,
                    sets: state.sets + 1,
                    startedAt: startedAt
                )
            case .denied:
                throw TimerSchedulerError.authorizationDenied
            }

            state = state.started(
                at: startedAt,
                durationSeconds: durationSeconds,
                alarmID: scheduled?.id
            )
            foregroundOnly = scheduled == nil
            persist()
        } catch {
            // The timer remains useful in the foreground even when system-level
            // alarm authorization is denied or temporarily unavailable.
            state = state.started(at: startedAt, durationSeconds: durationSeconds, alarmID: nil)
            foregroundOnly = true
            persist()
        }
    }

    func cancel() async {
        guard state.phase == .running else { return }
        if let alarmID = state.alarmID {
            try? await scheduler.cancel(id: alarmID)
        }
        state = state.cancelled()
        foregroundOnly = false
        lastAnnouncedSecond = nil
        persist()
    }

    func reset() async {
        if let alarmID = state.alarmID {
            try? await scheduler.cancel(id: alarmID)
        }
        state = state.reset()
        foregroundOnly = false
        lastAnnouncedSecond = nil
        persist()
    }

    func refresh() async {
        await reconcile()
    }

    func setAppActive(_ active: Bool) {
        isAppActive = active
    }

    private func tick() async {
        now = Date()
        guard state.phase == .running, let endsAt = state.endsAt else { return }

        let remaining = state.remainingSeconds(at: now)
        if isAppActive, (1...3).contains(remaining), lastAnnouncedSecond != remaining {
            lastAnnouncedSecond = remaining
            CountdownSoundPlayer.shared.play()
        } else if remaining > 3 {
            lastAnnouncedSecond = nil
        }

        if endsAt <= now, isAppActive, let alarmID = state.alarmID {
            try? await scheduler.cancel(id: alarmID)
        }

        if endsAt <= now, isAppActive {
            if !RestTimerSharedState.consumeDismissed(alarmID: state.alarmID) {
                CountdownSoundPlayer.shared.playCompletion()
            }
        }

        if endsAt <= now, state.alarmID == nil || isAppActive {
            state = state.completed()
            foregroundOnly = false
            persist()
        }
    }

    private func reconcile() async {
        guard state.phase == .running else { return }
        do {
            let ids = try await scheduler.existingAlarmIDs()
            await reconcile(alarmIDs: ids)
        } catch {
            // The timestamp remains the local source of truth if AlarmKit is
            // unavailable during a foreground refresh.
            await tick()
        }
    }

    private func reconcile(alarmIDs: Set<UUID>) async {
        guard state.phase == .running else { return }
        guard let endsAt = state.endsAt else { return }

        let alarmStillScheduled = state.alarmID.map { alarmIDs.contains($0) } ?? false
        if endsAt <= Date(), isAppActive, let alarmID = state.alarmID, alarmStillScheduled {
            try? await scheduler.cancel(id: alarmID)
        }

        // A missing alarm before its end timestamp means it was stopped from
        // the Lock Screen or Dynamic Island, rather than naturally completed.
        if state.alarmID != nil, !alarmStillScheduled, endsAt > Date() {
            RestTimerSharedState.clearDismissed(alarmID: state.alarmID)
            state = state.cancelled()
            foregroundOnly = false
            lastAnnouncedSecond = nil
            persist()
            return
        }

        if isAppActive, endsAt <= Date() {
            if !RestTimerSharedState.consumeDismissed(alarmID: state.alarmID) {
                CountdownSoundPlayer.shared.playCompletion()
            }
            state = state.completed()
            foregroundOnly = false
            persist()
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private static func load(from defaults: UserDefaults) -> RestTimerState {
        guard let data = defaults.data(forKey: storageKey),
              let state = try? JSONDecoder().decode(RestTimerState.self, from: data)
        else { return .initial }
        return state
    }
}

@MainActor
private final class CountdownSoundPlayer {
    static let shared = CountdownSoundPlayer()

    private var player: AVAudioPlayer?

    func play() {
        play(data: Self.countdownToneData)
    }

    func playCompletion() {
        play(data: Self.completionToneData)
    }

    private func play(data: Data) {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)

            let player = try AVAudioPlayer(data: data)
            player.volume = 1
            player.prepareToPlay()
            player.play()
            self.player = player
        } catch {
            // A timer should never fail just because the audio session is unavailable.
        }
    }

    fileprivate static let countdownToneData = makeWAV(
        duration: 0.16,
        tones: [(offset: 0, frequency: 740)],
        toneDuration: 0.14,
        amplitude: 0.14
    )

    private static let completionToneData = makeWAV(
        duration: 0.58,
        tones: [
            (offset: 0.00, frequency: 740),
            (offset: 0.18, frequency: 880),
            (offset: 0.36, frequency: 1_046)
        ],
        toneDuration: 0.14,
        amplitude: 0.18
    )

    private static func makeWAV(
        duration: Double,
        tones: [(offset: Double, frequency: Double)],
        toneDuration: Double,
        amplitude: Double
    ) -> Data {
        let sampleRate: UInt32 = 44_100
        let sampleCount = Int(Double(sampleRate) * duration)
        var samples = Data(capacity: sampleCount * 2)

        for index in 0..<sampleCount {
            let time = Double(index) / Double(sampleRate)
            var value = 0.0
            for tone in tones {
                let elapsed = time - tone.offset
                guard elapsed >= 0, elapsed < toneDuration else { continue }
                let progress = elapsed / toneDuration
                let envelope = min(1, progress * 20) * min(1, (1 - progress) * 20)
                value += sin(2 * .pi * tone.frequency * elapsed) * amplitude * envelope
            }
            let sample = Int16(max(-1, min(1, value)) * Double(Int16.max))
            appendLittleEndian(sample, to: &samples)
        }

        var data = Data()
        data.append(contentsOf: Array("RIFF".utf8))
        appendLittleEndian(UInt32(36 + samples.count), to: &data)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        appendLittleEndian(UInt32(16), to: &data)
        appendLittleEndian(UInt16(1), to: &data)
        appendLittleEndian(UInt16(1), to: &data)
        appendLittleEndian(sampleRate, to: &data)
        appendLittleEndian(sampleRate * 2, to: &data)
        appendLittleEndian(UInt16(2), to: &data)
        appendLittleEndian(UInt16(16), to: &data)
        data.append(contentsOf: Array("data".utf8))
        appendLittleEndian(UInt32(samples.count), to: &data)
        data.append(samples)
        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndianValue = value.littleEndian
        withUnsafeBytes(of: &littleEndianValue) { data.append(contentsOf: $0) }
    }
}
