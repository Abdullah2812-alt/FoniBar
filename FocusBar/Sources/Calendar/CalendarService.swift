//
//  CalendarService.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import EventKit
import SwiftUI
import Observation

struct MeetingInfo: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let color: Color
    let joinURL: URL?

    var isOngoing: Bool { start <= .now && end > .now }

    /// "25m lagi", "1j 10m lagi", atau "sedang berlangsung".
    var relativeText: String {
        if isOngoing { return String(localized: "sedang berlangsung") }
        let seconds = max(0, start.timeIntervalSinceNow)
        return String(localized: "\(seconds.shortDuration) lagi")
    }
}

@Observable
final class CalendarService {
    enum Access { case notDetermined, granted, denied }

    private(set) var access: Access = CalendarService.currentAccess()
    /// Event non-all-day dalam 24 jam ke depan yang belum selesai, urut waktu mulai.
    private(set) var upcoming: [MeetingInfo] = []
    private(set) var calendars: [EKCalendar] = []

    @ObservationIgnored var onReminder: ((MeetingInfo) -> Void)?

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var reminded: Set<String> = []
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var observer: NSObjectProtocol?

    var current: MeetingInfo? { upcoming.first(where: \.isOngoing) }
    var next: MeetingInfo? { upcoming.first { $0.start > .now } }
    var highlighted: MeetingInfo? { current ?? next }

    func start() {
        // Dipicu saat event berubah di app Kalender atau hasil sinkronisasi.
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                self?.refresh()
                self?.checkReminders()
                try? await Task.sleep(for: .seconds(30), tolerance: .seconds(10))
            }
        }
    }

    func requestAccess() async {
        _ = try? await store.requestFullAccessToEvents()
        access = Self.currentAccess()
        refresh()
    }

    func refresh() {
        access = Self.currentAccess()
        guard Preferences.calendarEnabled, access == .granted else {
            upcoming = []
            return
        }
        calendars = store.calendars(for: .event)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }

        let selectedIDs = Set(Preferences.calendarIDs)
        let selected = calendars.filter { selectedIDs.contains($0.calendarIdentifier) }
        // Kalau pilihan lama sudah tidak ada (kalender dihapus), pakai semua.
        let source: [EKCalendar]? = selected.isEmpty ? nil : selected

        let now = Date.now
        let predicate = store.predicateForEvents(
            withStart: now.addingTimeInterval(-6 * 3600),
            end: now.addingTimeInterval(24 * 3600),
            calendars: source
        )
        upcoming = store.events(matching: predicate)
            .filter { event in
                !event.isAllDay
                    && event.endDate > now
                    && event.status != .canceled
                    && !Self.isDeclined(event)
            }
            .sorted { $0.startDate < $1.startDate }
            .map(Self.makeInfo)
    }

    /// Detik sampai meeting berikutnya, untuk menyesuaikan durasi fokus.
    func secondsUntilNextMeeting() -> TimeInterval? {
        next?.start.timeIntervalSinceNow
    }

    private func checkReminders() {
        let minutes = Preferences.meetingReminderMinutes
        guard minutes > 0 else { return }
        let window = TimeInterval(minutes * 60)
        for meeting in upcoming where !reminded.contains(meeting.id) {
            let seconds = meeting.start.timeIntervalSinceNow
            guard seconds > 0, seconds <= window else { continue }
            reminded.insert(meeting.id)
            onReminder?(meeting)
        }
    }

    private static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    private static func isDeclined(_ event: EKEvent) -> Bool {
        event.attendees?.first(where: \.isCurrentUser)?.participantStatus == .declined
    }

    private static func makeInfo(_ event: EKEvent) -> MeetingInfo {
        MeetingInfo(
            // Event berulang punya identifier sama, jadi tambahkan waktu mulainya.
            id: "\(event.eventIdentifier ?? UUID().uuidString)-\(event.startDate.timeIntervalSince1970)",
            title: event.title?.isEmpty == false ? event.title : String(localized: "(Tanpa judul)"),
            start: event.startDate,
            end: event.endDate,
            color: event.calendar.map { Color(cgColor: $0.cgColor) } ?? .accentColor,
            joinURL: joinURL(for: event)
        )
    }

    /// Cari link meeting di URL, lokasi, atau catatan event.
    private static func joinURL(for event: EKEvent) -> URL? {
        let knownHosts = [
            "zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com",
            "webex.com", "whereby.com", "facetime.apple.com", "slack.com",
        ]
        var candidates: [URL] = []
        if let url = event.url { candidates.append(url) }
        let text = [event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        if !text.isEmpty,
           let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let range = NSRange(text.startIndex..., in: text)
            candidates += detector.matches(in: text, range: range).compactMap(\.url)
        }
        return candidates.first { url in
            guard let host = url.host()?.lowercased() else { return false }
            return knownHosts.contains { host == $0 || host.hasSuffix("." + $0) }
        }
    }
}
