//
//  ClipboardTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Riwayat clipboard")
struct ClipboardTests {
    @Test("Warna hex dikenali, angka biasa tidak")
    func colors() {
        guard case .color(let r, let g, let b) = ClipClassifier.kind(for: "#FF8000") else {
            Issue.record("bukan warna"); return
        }
        #expect(r == 1 && b == 0)
        #expect(abs(g - 128.0 / 255) < 0.001)
        if case .color = ClipClassifier.kind(for: "#F80") {} else { Issue.record("#F80 harus warna") }
        #expect(ClipClassifier.kind(for: "123456") == .text)
        #expect(ClipClassifier.kind(for: "#GGHHII") == .text)
    }

    @Test("URL http/https dikenali; kalimat berisi URL tetap teks")
    func urls() {
        #expect(ClipClassifier.kind(for: "https://github.com/apple/swift") == .url(URL(string: "https://github.com/apple/swift")!))
        #expect(ClipClassifier.kind(for: "  https://x.com/a  \n") == .url(URL(string: "https://x.com/a")!))
        #expect(ClipClassifier.kind(for: "lihat https://x.com ya") == .text)
        #expect(ClipClassifier.kind(for: "ftp://server/file") == .text)
    }

    @Test("Potongan kode dikenali")
    func code() {
        #expect(ClipClassifier.kind(for: "func hello() {\n    print(\"hi\")\n}") == .code)
        #expect(ClipClassifier.kind(for: "let x = 1;") == .code)
        #expect(ClipClassifier.kind(for: "Rapat jam 3 sore\nbawa laptop") == .text)
        #expect(ClipClassifier.kind(for: "Halo, apa kabar?") == .text)
    }

    @Test("Pengelola sandi dan penanda rahasia dilewati")
    func privacy() {
        #expect(ClipClassifier.shouldIgnore(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"], sourceBundleID: "com.apple.Safari"))
        #expect(ClipClassifier.shouldIgnore(types: ["public.utf8-plain-text"], sourceBundleID: "com.1password.1password"))
        #expect(ClipClassifier.shouldIgnore(types: ["public.utf8-plain-text"], sourceBundleID: "com.apple.Passwords"))
        #expect(!ClipClassifier.shouldIgnore(types: ["public.utf8-plain-text"], sourceBundleID: "com.apple.dt.Xcode"))
    }

    @Test("Item sama tidak diduplikasi, dinaikkan ke atas; jumlah dibatasi")
    func inserting() {
        func item(_ text: String) -> ClipItem { ClipItem(text: text, kind: .text, date: .now, sourceBundleID: nil) }
        var items = [item("a"), item("b"), item("c")]
        items = ClipClassifier.inserting(item("b"), into: items, limit: 30)
        #expect(items.map(\.text) == ["b", "a", "c"])
        items = ClipClassifier.inserting(item("d"), into: items, limit: 3)
        #expect(items.map(\.text) == ["d", "b", "a"])
    }

    @Test("Pratinjau merapatkan spasi dan memotong teks panjang")
    func preview() {
        #expect(ClipClassifier.preview("halo\n\n   dunia\tini") == "halo dunia ini")
        let long = String(repeating: "a", count: 200)
        #expect(ClipClassifier.preview(long).count == 121)
    }
}

@MainActor @Suite struct ClipboardRemoveTests {
    private func item(_ text: String) -> ClipItem {
        ClipItem(text: text, kind: .text, date: .now, sourceBundleID: nil)
    }

    @Test("Menghapus satu item tidak menyentuh item lain")
    func removeOne() {
        let items = ["satu", "dua", "tiga"].map(item)
        let history = ClipboardHistory(items: items)
        history.remove(items[1])
        #expect(history.items.map(\.text) == ["satu", "tiga"])
    }

    @Test("Item yang dinaikkan lewat salin ulang tetap bisa dihapus sendiri")
    func removeAfterReinsert() {
        let items = ["satu", "dua"].map(item)
        var moved = items[1]
        moved.date = .now
        let history = ClipboardHistory(items: ClipClassifier.inserting(moved, into: items, limit: 30))
        history.remove(moved)
        #expect(history.items.map(\.text) == ["satu"])
    }
}
