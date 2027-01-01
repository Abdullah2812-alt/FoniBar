//
//  DevTransform.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

/// Alat developer untuk isi clipboard. Hanya alat yang cocok dengan isinya yang ditawarkan.
nonisolated enum DevTransform: String, CaseIterable, Identifiable, Sendable {
    case formatJSON
    case minifyJSON
    case jsonToSwift
    case decodeJWT
    case base64Decode
    case urlDecode
    case timestampToDate
    case urlEncode
    case base64Encode

    var id: Self { self }

    var title: String {
        switch self {
        case .formatJSON: "Rapikan JSON"
        case .minifyJSON: "Padatkan JSON"
        case .jsonToSwift: "JSON → Swift Codable"
        case .decodeJWT: "Decode JWT"
        case .base64Decode: "Decode Base64"
        case .base64Encode: "Encode Base64"
        case .urlDecode: "Decode URL (%20 → spasi)"
        case .urlEncode: "Encode URL"
        case .timestampToDate: "Timestamp → tanggal"
        }
    }

    var symbol: String {
        switch self {
        case .formatJSON: "text.alignleft"
        case .minifyJSON: "arrow.right.and.line.vertical.and.arrow.left"
        case .jsonToSwift: "swift"
        case .decodeJWT: "key"
        case .base64Decode, .base64Encode: "textformat.abc"
        case .urlDecode, .urlEncode: "link"
        case .timestampToDate: "calendar"
        }
    }

    /// Alat yang masuk akal untuk teks ini, urut dari yang paling mungkin dicari.
    static func available(for text: String) -> [DevTransform] {
        allCases.filter { $0.applies(to: text) }
    }

    func applies(to text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch self {
        case .formatJSON, .minifyJSON:
            return DevTransformer.jsonObject(trimmed) != nil
        case .jsonToSwift:
            guard let object = DevTransformer.jsonObject(trimmed) else { return false }
            return object is [String: Any] || (object as? [Any])?.contains { $0 is [String: Any] } == true
        case .decodeJWT:
            return DevTransformer.decodeJWT(trimmed) != nil
        case .base64Decode:
            return DevTransformer.base64Decode(trimmed) != nil && DevTransformer.decodeJWT(trimmed) == nil
        case .urlDecode:
            return trimmed.range(of: "%[0-9A-Fa-f]{2}", options: .regularExpression) != nil
                && trimmed.removingPercentEncoding.map { $0 != trimmed } == true
        case .urlEncode:
            return !trimmed.contains("\n") && DevTransformer.urlEncode(trimmed) != trimmed
        case .timestampToDate:
            return DevTransformer.timestamp(trimmed) != nil
        case .base64Encode:
            return !trimmed.isEmpty && trimmed.count <= 10_000
        }
    }

    func apply(to text: String, now: Date = .now) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch self {
        case .formatJSON: return DevTransformer.json(trimmed, pretty: true)
        case .minifyJSON: return DevTransformer.json(trimmed, pretty: false)
        case .jsonToSwift: return DevTransformer.jsonObject(trimmed).flatMap { SwiftCodableGenerator.generate(from: $0) }
        case .decodeJWT: return DevTransformer.decodeJWT(trimmed).map { DevTransformer.describe(jwt: $0, now: now) }
        case .base64Decode: return DevTransformer.base64Decode(trimmed)
        case .base64Encode: return Data(trimmed.utf8).base64EncodedString()
        case .urlDecode: return trimmed.removingPercentEncoding
        case .urlEncode: return DevTransformer.urlEncode(trimmed)
        case .timestampToDate: return DevTransformer.timestamp(trimmed).map { DevTransformer.describe(date: $0, now: now) }
        }
    }
}

nonisolated enum DevTransformer {
    static func jsonObject(_ text: String) -> Any? {
        guard let first = text.first, first == "{" || first == "[" else { return nil }
        return try? JSONSerialization.jsonObject(with: Data(text.utf8))
    }

    static func json(_ text: String, pretty: Bool) -> String? {
        guard let object = jsonObject(text) else { return nil }
        var options: JSONSerialization.WritingOptions = [.withoutEscapingSlashes]
        if pretty { options.formUnion([.prettyPrinted, .sortedKeys]) }
        return (try? JSONSerialization.data(withJSONObject: object, options: options)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Base64 biasa maupun versi URL (- dan _), dengan atau tanpa padding.
    static func base64Data(_ text: String) -> Data? {
        var value = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        guard !value.isEmpty, value.allSatisfy({ $0.isLetter || $0.isNumber || "+/=".contains($0) }), value.allSatisfy(\.isASCII) else { return nil }
        while value.count % 4 != 0 { value += "=" }
        return Data(base64Encoded: value)
    }

    /// Hanya kalau hasilnya teks yang bisa dibaca: kata biasa seperti "Halo" juga Base64 yang sah.
    static func base64Decode(_ text: String) -> String? {
        guard text.count >= 8, !text.contains(" "), let data = base64Data(text),
              let decoded = String(data: data, encoding: .utf8), !decoded.isEmpty else { return nil }
        let readable = decoded.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) || "\n\r\t".unicodeScalars.contains($0) }
        return readable ? decoded : nil
    }

    static func urlEncode(_ text: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#/:")
        return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
    }

    struct JWT {
        let header: [String: Any]
        let payload: [String: Any]
    }

    static func decodeJWT(_ text: String) -> JWT? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].hasPrefix("eyJ"),
              let headerData = base64Data(String(parts[0])), let payloadData = base64Data(String(parts[1])),
              let header = try? JSONSerialization.jsonObject(with: headerData) as? [String: Any], header["alg"] != nil,
              let payload = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any] else { return nil }
        return JWT(header: header, payload: payload)
    }

    static func describe(jwt: JWT, now: Date) -> String {
        func pretty(_ object: [String: Any]) -> String {
            (try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]))
                .map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        }
        var lines = ["// Header", pretty(jwt.header), "", "// Payload", pretty(jwt.payload)]
        let times = [("iat", "Dibuat"), ("nbf", String(localized: "Berlaku mulai")), ("exp", "Kedaluwarsa")]
        let described = times.compactMap { key, label -> String? in
            guard let seconds = (jwt.payload[key] as? NSNumber)?.doubleValue else { return nil }
            return "// \(label) (\(key)): \(describe(date: Date(timeIntervalSince1970: seconds), now: now))"
        }
        if !described.isEmpty { lines += [""] + described }
        lines += ["", String(localized: "// Tanda tangan tidak diverifikasi.")]
        return lines.joined(separator: "\n")
    }

    /// Unix timestamp detik (10 digit) atau milidetik (13 digit) di antara tahun 2000 dan 2100.
    static func timestamp(_ text: String) -> Date? {
        guard text.allSatisfy(\.isNumber), text.count == 10 || text.count == 13, let value = Double(text) else { return nil }
        let seconds = text.count == 13 ? value / 1000 : value
        guard (946_684_800...4_102_444_800).contains(seconds) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    static func describe(date: Date, now: Date, timeZone: TimeZone = .current) -> String {
        let iso = ISO8601DateFormatter()
        iso.timeZone = timeZone
        let relative = RelativeDateTimeFormatter()
        relative.locale = Locale(identifier: "id_ID")
        return "\(iso.string(from: date)) (\(relative.localizedString(for: date, relativeTo: now)))"
    }
}

// MARK: - JSON → Swift

/// Membuat struct Codable dari contoh JSON. Key snake_case jadi camelCase lewat CodingKeys,
/// field yang kadang tidak ada atau null jadi Optional.
nonisolated enum SwiftCodableGenerator {
    static func generate(from json: Any, rootName: String = "Response") -> String? {
        var builder = Builder()
        if let object = json as? [String: Any] {
            _ = builder.makeStruct(named: rootName, from: [object])
            return builder.output()
        }
        if let array = json as? [Any] {
            let objects = array.compactMap { $0 as? [String: Any] }
            guard !objects.isEmpty else { return nil }
            _ = builder.makeStruct(named: rootName, from: objects)
            return "// JSON berupa array: decode sebagai [\(rootName)].self\n\n" + builder.output()
        }
        return nil
    }

    private struct Builder {
        var definitions: [String] = []
        var usedNames: Set<String> = []

        func output() -> String { definitions.joined(separator: "\n\n") }

        mutating func makeStruct(named name: String, from objects: [[String: Any]]) -> String {
            let typeName = uniqueName(SwiftNames.type(name))
            let index = definitions.count
            definitions.append("") // tempat struct ini, supaya induk tertulis sebelum anaknya

            let keys = Set(objects.flatMap(\.keys)).sorted()
            var properties: [String] = []
            var codingKeys: [String] = []
            var needsCodingKeys = false
            for key in keys {
                let samples = objects.compactMap { $0[key] }
                let inferred = type(for: samples, name: key)
                let optional = inferred.optional || samples.count < objects.count
                let property = SwiftNames.property(key)
                properties.append("    let \(SwiftNames.escaped(property)): \(inferred.type)\(optional ? "?" : "")")
                if property == key {
                    codingKeys.append("        case \(SwiftNames.escaped(property))")
                } else {
                    needsCodingKeys = true
                    codingKeys.append("        case \(SwiftNames.escaped(property)) = \"\(key)\"")
                }
            }

            var lines = ["struct \(typeName): Codable {"] + properties
            if needsCodingKeys {
                lines += ["", "    enum CodingKeys: String, CodingKey {"] + codingKeys + ["    }"]
            }
            lines.append("}")
            definitions[index] = lines.joined(separator: "\n")
            return typeName
        }

        mutating func type(for samples: [Any], name: String) -> (type: String, optional: Bool) {
            let values = samples.filter { !($0 is NSNull) }
            let optional = values.count < samples.count
            guard !values.isEmpty else { return ("String", true) } // hanya null: tipe tidak diketahui

            if values.allSatisfy({ $0 is [String: Any] }) {
                return (makeStruct(named: name, from: values.compactMap { $0 as? [String: Any] }), optional)
            }
            if values.allSatisfy({ $0 is [Any] }) {
                let elements = values.compactMap { $0 as? [Any] }.flatMap { $0 }
                guard !elements.isEmpty else { return ("[String]", optional) }
                let element = type(for: elements, name: SwiftNames.singular(name))
                return ("[\(element.type)\(element.optional ? "?" : "")]", optional)
            }
            if values.allSatisfy({ $0 is String }) { return ("String", optional) }
            let numbers = values.compactMap { $0 as? NSNumber }
            if numbers.count == values.count {
                if numbers.allSatisfy({ CFGetTypeID($0) == CFBooleanGetTypeID() }) { return ("Bool", optional) }
                let isDouble = numbers.contains { CFNumberIsFloatType($0) && $0.doubleValue.rounded() != $0.doubleValue }
                return (isDouble ? "Double" : "Int", optional)
            }
            return ("String", optional) // campuran tipe
        }

        mutating func uniqueName(_ name: String) -> String {
            var candidate = name
            var number = 2
            while usedNames.contains(candidate) {
                candidate = "\(name)\(number)"
                number += 1
            }
            usedNames.insert(candidate)
            return candidate
        }
    }
}

nonisolated enum SwiftNames {
    static let keywords: Set = [
        "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import", "init", "inout",
        "internal", "let", "open", "operator", "private", "protocol", "public", "static", "struct", "subscript",
        "typealias", "var", "break", "case", "continue", "default", "defer", "do", "else", "fallthrough", "for",
        "guard", "if", "in", "repeat", "return", "switch", "where", "while", "as", "catch", "false", "is", "nil",
        "rethrows", "super", "self", "throw", "throws", "true", "try", "Type", "Any", "Self",
    ]

    /// "user_id" → "userID", "avatar-url" → "avatarURL", "Name" → "name".
    static func property(_ key: String) -> String {
        let words = key.split { "_- .".contains($0) }.map(String.init).filter { !$0.isEmpty }
        guard let first = words.first else { return "value" }
        var result = lowercasedFirst(first) + words.dropFirst().map { capitalizedFirst($0) }.joined()
        for acronym in ["Id", "Url", "Uuid"] where result.hasSuffix(acronym) && result.count > acronym.count {
            result = String(result.dropLast(acronym.count)) + acronym.uppercased()
        }
        if let initial = result.first, initial.isNumber { result = "_" + result }
        return result
    }

    static func type(_ name: String) -> String {
        let property = property(name)
        return property.hasPrefix("_") ? String(localized: "Item") + property.dropFirst() : capitalizedFirst(property)
    }

    static func escaped(_ name: String) -> String {
        keywords.contains(name) ? "`\(name)`" : name
    }

    /// "categories" → "category", "addresses" → "address", "items" → "item".
    static func singular(_ word: String) -> String {
        let lower = word.lowercased()
        if lower.hasSuffix("ies"), word.count > 3 { return word.dropLast(3) + "y" }
        if lower.hasSuffix("sses") { return String(word.dropLast(2)) }
        if lower.hasSuffix("s"), !lower.hasSuffix("ss"), word.count > 3 { return String(word.dropLast()) }
        return word + String(localized: "Item")
    }

    private static func lowercasedFirst(_ word: String) -> String {
        // "URL" → "url", "ID" → "id", "UserName" → "userName"
        if word == word.uppercased() { return word.lowercased() }
        return word.prefix(1).lowercased() + word.dropFirst()
    }

    private static func capitalizedFirst(_ word: String) -> String {
        word.prefix(1).uppercased() + word.dropFirst()
    }
}
