//
//  LocationSearch.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import MapKit
import Network

nonisolated struct LocationSuggestion: Identifiable, Equatable, Sendable {
    var title: String
    var subtitle: String

    var id: String { "\(title)|\(subtitle)" }
}

nonisolated enum LocationNaming {
    /// "Tangerang Selatan, Banten, Indonesia" → "Tangerang Selatan, Banten".
    static func detail(_ subtitle: String) -> String? {
        var parts = subtitle.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if parts.count > 1, parts.last == "Indonesia" { parts.removeLast() }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    static func location(title: String, subtitle: String, latitude: Double, longitude: Double, timeZone: TimeZone?) -> PrayerLocation? {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude), latitude != 0 || longitude != 0 else { return nil }
        let name = title.trimmingCharacters(in: .whitespaces)
        return PrayerLocation(
            name: name.isEmpty ? (detail(subtitle) ?? "Lokasi") : name,
            latitude: latitude,
            longitude: longitude,
            timeZoneID: (timeZone ?? .current).identifier,
            detail: detail(subtitle)
        )
    }
}

/// Mencari kota/kecamatan lewat MapKit: tanpa API key dan tanpa izin lokasi.
@Observable
final class LocationSearch: NSObject, MKLocalSearchCompleterDelegate {
    var query = "" {
        didSet {
            error = nil
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                suggestions = []
            } else {
                completer.queryFragment = query
            }
        }
    }
    private(set) var suggestions: [LocationSuggestion] = []
    private(set) var isResolving = false
    private(set) var error: String?
    private(set) var isOffline = false

    /// Halaman Wi‑Fi di System Settings.
    static let wifiSettingsURL = URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!

    @ObservationIgnored private let completer = MKLocalSearchCompleter()
    @ObservationIgnored private var completions: [String: MKLocalSearchCompletion] = [:]
    @ObservationIgnored private let pathMonitor = NWPathMonitor()

    override init() {
        super.init()
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let offline = path.status != .satisfied
            Task { @MainActor in self?.connectivityChanged(offline: offline) }
        }
        pathMonitor.start(queue: DispatchQueue(label: "LocationSearch.path"))
        completer.delegate = self
        completer.resultTypes = .address
        // Hanya wilayah (kota, kecamatan, provinsi), bukan nama jalan atau gedung.
        completer.addressFilter = MKAddressFilter(including: [.locality, .subLocality, .administrativeArea, .subAdministrativeArea])
        // Hasil di Indonesia didahulukan, kota di luar negeri tetap bisa dicari.
        completer.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: -2.5, longitude: 118),
            span: MKCoordinateSpan(latitudeDelta: 30, longitudeDelta: 50)
        )
    }

    deinit { pathMonitor.cancel() }

    private func connectivityChanged(offline: Bool) {
        let cameBack = isOffline && !offline
        isOffline = offline
        // Begitu internet kembali, ulangi pencarian yang tadi gagal.
        if cameBack, !query.trimmingCharacters(in: .whitespaces).isEmpty {
            error = nil
            completer.queryFragment = ""
            completer.queryFragment = query
        }
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results.prefix(6)
        completions = Dictionary(results.map { ("\($0.title)|\($0.subtitle)", $0) }, uniquingKeysWith: { first, _ in first })
        suggestions = results.map { LocationSuggestion(title: $0.title, subtitle: $0.subtitle) }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        suggestions = []
        if !isOffline {
            self.error = String(localized: "Pencarian gagal. Coba lagi sebentar lagi.")
        }
    }

    func resolve(_ suggestion: LocationSuggestion) async -> PrayerLocation? {
        guard let completion = completions[suggestion.id] else { return nil }
        isResolving = true
        defer { isResolving = false }
        do {
            let response = try await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start()
            guard let item = response.mapItems.first else { throw CocoaError(.fileNoSuchFile) }
            let coordinate: CLLocationCoordinate2D
            if #available(macOS 26, *) {
                coordinate = item.location.coordinate
            } else {
                coordinate = item.placemark.coordinate
            }
            let location = LocationNaming.location(
                title: suggestion.title, subtitle: suggestion.subtitle,
                latitude: coordinate.latitude, longitude: coordinate.longitude, timeZone: item.timeZone
            )
            if location == nil { error = String(localized: "Koordinat lokasi ini tidak bisa dipakai.") }
            return location
        } catch {
            self.error = String(localized: "Lokasi tidak ditemukan. Periksa koneksi internet, lalu coba lagi.")
            return nil
        }
    }
}
