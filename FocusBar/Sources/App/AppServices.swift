//
//  AppServices.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftData

final class AppServices {
    static let shared = AppServices()

    let container: ModelContainer
    let timer = FocusTimer()
    let quickCapture = QuickCaptureController()
    let tray = TrayStore()
    let notch = NotchController()
    let distractionGuard: DistractionGuard
    let calendar = CalendarService()
    let idleMonitor: IdleMonitor
    let ambient = AmbientPlayer()
    let xcodeStorage = XcodeStorage()
    let simulators = SimulatorService()
    let builds: BuildWatcher
    let dashboardRouter = DashboardRouter()
    let git = GitService()
    let focusFilter = FocusFilterState()
    let permissions = PermissionCenter()
    let nowPlaying = NowPlayingMonitor()
    let power = PowerMonitor()
    let clipboard = ClipboardHistory()
    let keepAwake = KeepAwake()
    let doctor = EnvironmentDoctor()
    let profiles = ProfileLibrary()
    let projects = ProjectLibrary()
    let prayer = PrayerService()
    let ports = PortMonitor()
    let snippets = SnippetLibrary()
    let updates = UpdateChecker()

    func perform(_ action: AwakeAction) {
        switch action {
        case .on(let duration): keepAwake.start(for: duration)
        case .off: keepAwake.stop()
        }
    }

    func updateKeepAwake() {
        let focusing = timer.state == .running && timer.phase == .focus
        keepAwake.setFocusHold(focusing && UserDefaults.standard.bool(forKey: Preferences.awakeDuringFocusKey))
    }
    private(set) lazy var widgetSync = WidgetSync(timer: timer, container: container)

    var windowOpener: ((String) -> Void)?
    var settingsOpener: (() -> Void)?

    func openSettings() {
        NSApp.activate()
        settingsOpener?()
    }

    func openDashboard(_ section: DashboardView.Section? = nil) {
        if let section { dashboardRouter.section = section }
        NSApp.activate()
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix(WindowID.dashboard) == true }),
           window.isVisible || window.isMiniaturized {
            window.deminiaturize(nil)
            window.makeKeyAndOrderFront(nil)
            return
        }
        windowOpener?(WindowID.dashboard)
    }
    private var isPreviewingAmbient = false
    private var hotKey: GlobalHotKey?

    private init() {
        do {
            let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            container = try ModelContainer(
                for: FocusSession.self, TaskItem.self, BuildRecord.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: isTesting)
            )
        } catch {
            fatalError("Gagal membuka database: \(error)")
        }
        idleMonitor = IdleMonitor(timer: timer)
        builds = BuildWatcher(container: container)
        distractionGuard = DistractionGuard(timer: timer)
        idleMonitor.onReturn = { [weak self] away in
            self?.welcomeBack(away: away)
        }
        distractionGuard.onDistraction = { [weak self] alert in
            self?.distracted(alert)
        }
        builds.onBuildFinished = { [weak self] build in
            self?.buildFinished(build)
        }
        calendar.onReminder = { [weak self] meeting in
            self?.meetingSoon(meeting)
        }
        timer.focusLimit = { [weak self] in
            guard Preferences.fitFocusToMeetings,
                  let seconds = self?.calendar.secondsUntilNextMeeting() else { return nil }
            return (seconds / 60).rounded(.down) * 60 - 60
        }
        timer.onPhaseFinished = { [weak self] phase, startedAt, duration in
            self?.phaseFinished(phase, startedAt: startedAt, duration: duration)
        }
    }

    func start() {
        registerHotKey()
        Task { await projects.load() }
        prayer.onEvent = { [weak self] event in self?.prayerEvent(event) }
        prayer.start()
        notch.setEnabled(Preferences.showNotch)
        distractionGuard.start()
        calendar.start()
        idleMonitor.start()
        builds.start()
        git.start()
        observeTimer()
        restoreFocusFilter()
        widgetSync.start()
        nowPlaying.start()
        clipboard.start()
        updates.onAvailable = { [weak self] release in self?.updateAvailable(release) }
        updates.start()
        power.onPluggedIn = { [weak self] _ in self?.pluggedIn() }
        power.onLowBattery = { [weak self] _ in self?.lowBattery() }
        power.start()
    }

    // MARK: - Daya

    private func pluggedIn() {
        guard Preferences.chargingAlert, notch.isActive, !notch.model.isExpanded else { return }
        notch.flash(.charging)
    }

    private func lowBattery() {
        guard Preferences.lowBatteryAlert, notch.isActive else { return }
        notch.flash(.lowBattery)
    }

    // MARK: - Pembaruan

    private func updateAvailable(_ release: ReleaseInfo) {
        if notch.isActive {
            notch.present(.update(release))
        } else {
            Notifier.updateAvailable(version: release.version)
        }
    }

    // MARK: - Focus Filter

    func applyFocusFilter(_ config: FocusFilterConfig, allowAutoStart: Bool) {
        let shouldStart = focusFilter.apply(config, allowAutoStart: allowAutoStart, timerIsIdle: timer.state == .idle)
        if shouldStart {
            timer.startFocus(minutes: config.minutes)
        }
        updateAmbient()
    }

    private func restoreFocusFilter() {
        Task {
            guard let current = try? await FocusBarFocusFilter.current else { return }
            applyFocusFilter(current.config, allowAutoStart: false)
        }
    }

    var guardEnabled: Bool {
        focusFilter.config.guardEnabled(preference: Preferences.guardEnabled)
    }

    private var ambientSound: AmbientSound {
        focusFilter.config.ambientSound(preference: Preferences.ambientSound)
    }

    // MARK: - Build Xcode

    private static let xcodeBundleID = "com.apple.dt.Xcode"

    private func buildFinished(_ build: BuildEvent) {
        guard Preferences.buildAlerts,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier != Self.xcodeBundleID,
              build.status == .failed || build.duration >= Double(Preferences.buildAlertMinSeconds)
        else { return }

        NSSound(named: build.status == .failed ? "Basso" : "Tink")?.play()
        if notch.isActive {
            notch.present(.build(build))
        } else {
            Notifier.buildFinished(build)
        }
    }

    func activateXcode() {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.xcodeBundleID).first?.activate()
    }

    func todayBuildSeconds() -> TimeInterval {
        let start = Calendar.current.startOfDay(for: .now)
        let descriptor = FetchDescriptor<BuildRecord>(predicate: #Predicate { $0.startedAt >= start })
        let records = (try? container.mainContext.fetch(descriptor)) ?? []
        return records.reduce(0) { $0 + $1.duration }
    }

    private func welcomeBack(away: TimeInterval) {
        if notch.isActive {
            notch.present(.welcomeBack(away: away))
        } else {
            Notifier.welcomeBack(away: away)
        }
    }

    // MARK: - Suara latar

    private func observeTimer() {
        withObservationTracking {
            _ = timer.state
            _ = timer.phase
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.updateAmbient()
                self?.updateKeepAwake()
                self?.observeTimer()
            }
        }
    }

    func updateAmbient() {
        guard !isPreviewingAmbient else { return }
        if timer.state == .running && timer.phase == .focus {
            ambient.play(ambientSound, volume: Preferences.ambientVolume)
        } else {
            ambient.stop()
        }
    }

    func previewAmbient() {
        isPreviewingAmbient = true
        ambient.play(Preferences.ambientSound, volume: Preferences.ambientVolume)
        Task {
            try? await Task.sleep(for: .seconds(3))
            isPreviewingAmbient = false
            updateAmbient()
        }
    }

    func previewPrayer(arrived: Bool) {
        let name = prayer.next?.name ?? .dhuhr
        let lead = TimeInterval(max(Preferences.prayerReminderMinutes, 10) * 60)
        let time = PrayerTime(name: name, date: arrived ? .now : .now + lead)
        if notch.isActive {
            notch.present(.prayer(PrayerAlert(time: time, arrived: arrived)))
        } else {
            Notifier.prayer(time, arrived: arrived, pausedFocus: false)
        }
    }

    private func prayerEvent(_ event: PrayerEvents.Event) {
        switch event {
        case .reminder(let time):
            if notch.isActive {
                notch.present(.prayer(PrayerAlert(time: time, arrived: false)))
            } else {
                Notifier.prayer(time, arrived: false, pausedFocus: false)
            }
        case .arrived(let time):
            let pause = Preferences.prayerPauseFocus && timer.state == .running && timer.phase == .focus
            if pause { timer.pause() }
            Notifier.prayer(time, arrived: true, pausedFocus: pause)
            if notch.isActive {
                notch.present(.prayer(PrayerAlert(time: time, arrived: true, pausedFocus: pause)))
            }
        }
    }

    private func meetingSoon(_ meeting: MeetingInfo) {
        if notch.isActive {
            notch.present(.meeting(meeting))
        } else {
            Notifier.meetingSoon(meeting)
        }
    }

    private func distracted(_ alert: DistractionAlert) {
        if notch.isActive {
            notch.present(.distraction(alert))
        } else {
            Notifier.distraction(appName: alert.site ?? alert.appName, remaining: timer.formattedRemaining)
        }
    }

    func registerHotKey() {
        hotKey = nil
        let combo = Preferences.hotKey
        hotKey = GlobalHotKey(keyCode: combo.keyCode, modifiers: combo.modifiers) { [weak self] in
            self?.quickCapture.toggle()
        }
    }

    func suspendHotKey() {
        hotKey = nil
    }

    private func todayFocusSeconds(in context: ModelContext) -> TimeInterval {
        let start = Calendar.current.startOfDay(for: .now)
        let descriptor = FetchDescriptor<FocusSession>(predicate: #Predicate { $0.startedAt >= start })
        let sessions = (try? context.fetch(descriptor)) ?? []
        return sessions.reduce(0) { $0 + $1.duration }
    }

    private func phaseFinished(_ phase: TimerPhase, startedAt: Date, duration: TimeInterval) {
        if phase == .focus {
            let context = container.mainContext
            let goal = TimeInterval(Preferences.dailyGoalMinutes * 60)
            let before = todayFocusSeconds(in: context)

            let task = timer.focusTask
            context.insert(FocusSession(
                startedAt: startedAt,
                duration: duration,
                taskTitle: task?.title,
                distractions: timer.distractions,
                branch: git.status?.branch
            ))
            task?.focusSeconds += duration
            try? context.save()

            if before < goal, before + duration >= goal {
                Notifier.goalReached(minutes: Preferences.dailyGoalMinutes)
            }
        }
        NSSound(named: "Glass")?.play()
        Notifier.phaseFinished(phase, repo: git.status)
    }
}
