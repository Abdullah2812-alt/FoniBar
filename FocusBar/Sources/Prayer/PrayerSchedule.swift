//
//  PrayerSchedule.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Adhan
import Foundation

/// Lima waktu shalat ditambah terbit (batas akhir Subuh, tanpa pengingat).
nonisolated enum PrayerName: String, CaseIterable, Codable, Sendable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha

    var title: String {
        switch self {
        case .fajr: String(localized: "Subuh")
        case .sunrise: "Terbit"
        case .dhuhr: "Dzuhur"
        case .asr: "Ashar"
        case .maghrib: "Maghrib" 
        case .isha: String(localized: "Isya")
        }
    }

    var symbol: String {
        switch self {
        case .fajr: "sun.horizon"
        case .sunrise: "sunrise"
        case .dhuhr: "sun.max"
        case .asr: "sun.min"
        case .maghrib: "sunset"
        case .isha: "moon.stars"
        }
    }

    var isPrayer: Bool { self != .sunrise }

    static let prayers: [PrayerName] = allCases.filter(\.isPrayer)

    fileprivate var adhan: Prayer {
        switch self {
        case .fajr: .fajr
        case .sunrise: .sunrise
        case .dhuhr: .dhuhr
        case .asr: .asr
        case .maghrib: .maghrib
        case .isha: .isha
        }
    }
}

nonisolated struct PrayerTime: Identifiable, Equatable, Sendable {
    let name: PrayerName
    let date: Date
    var id: String { "\(name.rawValue)-\(date.timeIntervalSince1970)" }
}

/// Metode perhitungan. Default Kemenag: Subuh −20°, Isya −18°, plus ihtiyat.
nonisolated enum PrayerMethod: String, CaseIterable, Identifiable, Sendable {
    case kemenag, singapore, muslimWorldLeague, ummAlQura, egyptian, karachi, northAmerica, turkey

    var id: Self { self }

    var title: String {
        switch self {
        case .kemenag: String(localized: "Kemenag RI (Indonesia)")
        case .singapore: "MUIS (Singapura)"
        case .muslimWorldLeague: "Muslim World League"
        case .ummAlQura: "Umm al-Qura (Makkah)"
        case .egyptian: "Mesir"
        case .karachi: "Karachi"
        case .northAmerica: String(localized: "ISNA (Amerika Utara)")
        case .turkey: "Diyanet (Turki)"
        }
    }

    fileprivate var parameters: CalculationParameters {
        switch self {
        case .kemenag:
            // Sama dengan metode `.indonesia` di Adhan versi terbaru (belum dirilis): sudut Kemenag,
            // ihtiyat +2 menit (Dzuhur +3 sesuai jadwal terbitan Kemenag), dibulatkan ke atas.
            var params = CalculationMethod.other.params
            params.fajrAngle = 20
            params.ishaAngle = 18
            params.maghribAngle = 1
            params.rounding = .up
            params.adjustments = PrayerAdjustments(fajr: 2, sunrise: -4, dhuhr: 3, asr: 2, maghrib: 2, isha: 2)
            return params
        case .singapore: return CalculationMethod.singapore.params
        case .muslimWorldLeague: return CalculationMethod.muslimWorldLeague.params
        case .ummAlQura: return CalculationMethod.ummAlQura.params
        case .egyptian: return CalculationMethod.egyptian.params
        case .karachi: return CalculationMethod.karachi.params
        case .northAmerica: return CalculationMethod.northAmerica.params
        case .turkey: return CalculationMethod.turkey.params
        }
    }
}

nonisolated struct PrayerLocation: Codable, Equatable, Hashable, Sendable, Identifiable {
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZoneID: String
    /// "Tangerang Selatan, Banten" untuk lokasi dari pencarian; nil untuk kota bawaan.
    var detail: String? = nil

    var id: String { name }
    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }
}

nonisolated enum PrayerCalculator {
    /// Jadwal satu hari (tanggal menurut zona waktu lokasi).
    static func times(
        on day: Date,
        location: PrayerLocation,
        method: PrayerMethod,
        hanafiAsr: Bool = false,
        offsets: [PrayerName: Int] = [:]
    ) -> [PrayerTime] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = location.timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: day)

        var params = method.parameters
        params.madhab = hanafiAsr ? .hanafi : .shafi
        // Koreksi pengguna ditambahkan di atas koreksi metode.
        params.adjustments.fajr += offsets[.fajr] ?? 0
        params.adjustments.sunrise += offsets[.sunrise] ?? 0
        params.adjustments.dhuhr += offsets[.dhuhr] ?? 0
        params.adjustments.asr += offsets[.asr] ?? 0
        params.adjustments.maghrib += offsets[.maghrib] ?? 0
        params.adjustments.isha += offsets[.isha] ?? 0

        let coordinates = Coordinates(latitude: location.latitude, longitude: location.longitude)
        guard let times = PrayerTimes(coordinates: coordinates, date: components, calculationParameters: params) else { return [] }
        return PrayerName.allCases.map { PrayerTime(name: $0, date: times.time(for: $0.adhan)) }
    }

    /// Shalat berikutnya setelah `now` (bisa Subuh besok). Terbit dilewati.
    static func next(after now: Date, in schedule: [PrayerTime]) -> PrayerTime? {
        schedule.filter { $0.name.isPrayer && $0.date > now }.min { $0.date < $1.date }
    }

    /// Shalat yang waktunya sedang berjalan (sejak masuk sampai waktu berikutnya / terbit).
    static func current(at now: Date, in schedule: [PrayerTime]) -> PrayerTime? {
        let passed = schedule.filter { $0.date <= now }.max { $0.date < $1.date }
        guard let passed, passed.name.isPrayer else { return nil }
        return passed
    }

    /// Arah kiblat dalam derajat dari utara.
    static func qibla(for location: PrayerLocation) -> Double {
        Qibla(coordinates: Coordinates(latitude: location.latitude, longitude: location.longitude)).direction
    }
}

// MARK: - Kota

extension PrayerLocation {
    /// Hanya untuk pratinjau pengingat saat lokasi belum dipilih.
    static let preview = PrayerLocation(name: String(localized: "Jakarta"), latitude: -6.1751, longitude: 106.8272, timeZoneID: "Asia/Jakarta")
}
