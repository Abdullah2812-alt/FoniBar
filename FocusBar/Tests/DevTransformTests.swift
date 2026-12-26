//
//  DevTransformTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Alat developer clipboard")
struct DevTransformTests {
    static let jwt = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0IiwibmFtZSI6IllhbmRhIiwiaWF0IjoxNzk4MjcwMDAwLCJleHAiOjE3OTgyNzM2MDB9.sig_abc-123"

    @Test("Alat yang ditawarkan sesuai isi")
    func availability() {
        #expect(DevTransform.available(for: #"{"a":1}"#).prefix(3) == [.formatJSON, .minifyJSON, .jsonToSwift])
        #expect(DevTransform.available(for: Self.jwt).first == .decodeJWT)
        #expect(!DevTransform.available(for: Self.jwt).contains(.base64Decode))
        #expect(DevTransform.available(for: "1798272000").first == .timestampToDate)
        #expect(DevTransform.available(for: "a%20b%2Fc").contains(.urlDecode))
        #expect(DevTransform.available(for: "SGFsbyBkdW5pYQ==").first == .base64Decode)
        // Kata biasa bukan Base64 / JSON / timestamp.
        let plain = DevTransform.available(for: "halo")
        #expect(plain == [.base64Encode])
        #expect(!DevTransform.available(for: "[1, 2").contains(.formatJSON))
        #expect(!DevTransform.available(for: "[1, 2]").contains(.jsonToSwift))
    }

    @Test("JSON dirapikan dan dipadatkan")
    func json() {
        #expect(DevTransform.minifyJSON.apply(to: "{ \"b\": 2,\n \"a\": \"x/y\" }")?.count == #"{"b":2,"a":"x/y"}"#.count)
        #expect(DevTransform.formatJSON.apply(to: #"{"b":2,"a":1}"#) == "{\n  \"a\" : 1,\n  \"b\" : 2\n}")
    }

    @Test("JWT: header, payload, dan waktu kedaluwarsa")
    func jwt() throws {
        let now = Date(timeIntervalSince1970: 1_798_271_000)
        let text = try #require(DevTransform.decodeJWT.apply(to: Self.jwt, now: now))
        #expect(text.contains("\"alg\" : \"HS256\""))
        #expect(text.contains("\"name\" : \"Yanda\""))
        #expect(text.contains("// Kedaluwarsa (exp): "))
        #expect(text.contains("tidak diverifikasi"))
    }

    @Test("Base64, URL, dan timestamp")
    func conversions() {
        #expect(DevTransform.base64Decode.apply(to: "SGFsbyBkdW5pYQ") == "Halo dunia") // tanpa padding
        #expect(DevTransform.base64Encode.apply(to: "Halo dunia") == "SGFsbyBkdW5pYQ==")
        #expect(DevTransform.urlDecode.apply(to: "nama%20saya%26kamu") == "nama saya&kamu")
        #expect(DevTransform.urlEncode.apply(to: "a b&c=d") == "a%20b%26c%3Dd")
        #expect(DevTransformer.timestamp("1798272000000") == Date(timeIntervalSince1970: 1_798_272_000))
        #expect(DevTransformer.timestamp("1234567890123456") == nil)
        #expect(DevTransformer.timestamp("0000000001") == nil)
        let text = DevTransformer.describe(date: Date(timeIntervalSince1970: 0), now: .now, timeZone: TimeZone(identifier: "Asia/Jakarta")!)
        #expect(text.hasPrefix("1970-01-01T07:00:00+07:00"))
    }

    @Test("Nama properti Swift dari key JSON")
    func names() {
        #expect(SwiftNames.property("user_id") == "userID")
        #expect(SwiftNames.property("avatar-url") == "avatarURL")
        #expect(SwiftNames.property("ID") == "id")
        #expect(SwiftNames.property("2fa_enabled") == "_2faEnabled")
        #expect(SwiftNames.escaped("default") == "`default`")
        #expect(SwiftNames.singular("categories") == "category")
        #expect(SwiftNames.singular("addresses") == "address")
        #expect(SwiftNames.singular("data") == "dataItem")
    }

    @Test("JSON → Swift Codable: nested, array, optional, CodingKeys")
    func codable() throws {
        let json = #"""
        {"id": 7, "full_name": "Yanda", "rating": 4.5, "is_active": true, "nickname": null,
         "address": {"city": "Jakarta", "zip_code": "12345"},
         "tags": ["ios", "swift"],
         "orders": [{"order_id": 1, "total": 10}, {"order_id": 2, "total": 12.5, "note": "cepat"}]}
        """#
        let swift = try #require(DevTransform.jsonToSwift.apply(to: json))
        try swift.write(toFile: "/private/tmp/claude-501/s/007097442492/scratchpad/codable.swift", atomically: true, encoding: .utf8)
        #expect(swift.hasPrefix("struct Response: Codable {"))
        #expect(swift.contains("    let fullName: String\n"))
        #expect(swift.contains("    let rating: Double\n"))
        #expect(swift.contains("    let isActive: Bool\n"))
        #expect(swift.contains("    let nickname: String?\n"))
        #expect(swift.contains("    let address: Address\n"))
        #expect(swift.contains("    let tags: [String]\n"))
        #expect(swift.contains("    let orders: [Order]\n"))
        #expect(swift.contains("case fullName = \"full_name\""))
        #expect(swift.contains("struct Order: Codable {"))
        #expect(swift.contains("    let note: String?\n"))   // tidak ada di semua item
        #expect(swift.contains("    let total: Double\n"))   // 10 dan 12.5
        #expect(swift.contains("    let orderID: Int\n"))
        // Struct tanpa key snake_case tidak butuh CodingKeys.
        #expect(swift.components(separatedBy: "enum CodingKeys").count == 4)
    }

    @Test("Array JSON di level atas")
    func topLevelArray() throws {
        let swift = try #require(SwiftCodableGenerator.generate(from: [["a": 1], ["a": 2, "b": "x"]]))
        #expect(swift.hasPrefix("// JSON berupa array"))
        #expect(swift.contains("let b: String?"))
    }
}
