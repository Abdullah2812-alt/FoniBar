<div align="center">

<img src="docs/icon.png" width="128" alt="Ikon Fonibar">

# Fonibar

**Produktif, langsung dari notch.**

Timer fokus, musik, build Xcode, waktu shalat, status baterai, clipboard developer, dan puluhan alat kecil lain,
semuanya tinggal di notch MacBook-mu. Tersedia dalam bahasa Indonesia dan Inggris.

![macOS](https://img.shields.io/badge/macOS-15%2B-0A84FF?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-AppKit-0A84FF)
![Tuist](https://img.shields.io/badge/Tuist-4-6236FF)
![License](https://img.shields.io/badge/license-MIT-green)

<img src="docs/preview.gif" width="720" alt="Cuplikan iklan Fonibar">

</div>

---

## Kenapa Fonibar?

Notch di MacBook selama ini cuma diam. Fonibar mengubahnya jadi pusat kendali kecil: arahkan kursor ke notch dan semua yang kamu butuh saat bekerja ada di sana, tanpa pindah app.

Tidak punya notch? Fonibar menggambar notch virtual di menu bar monitor eksternal.

## Fitur

<table>
<tr>
<td width="50%"><img src="docs/fokus.jpg" alt="Timer fokus di notch"></td>
<td width="50%"><img src="docs/musik.jpg" alt="Musik yang sedang diputar di notch"></td>
</tr>
<tr>
<td><b>Fokus tanpa pindah app</b><br>Timer Pomodoro, fokus per tugas, target harian, penjaga fokus yang memperingatkan saat membuka app atau situs pengalih, dan jeda otomatis saat kamu meninggalkan Mac.</td>
<td><b>Musik yang ikut bergoyang</b><br>Deteksi Apple Music, Spotify, dan YouTube di browser. Kontrol putar/jeda, cover album, dan animasi yang bisa dipilih (equalizer, gelombang, kucing, burung, piringan hitam).</td>
</tr>
<tr>
<td><img src="docs/developer.jpg" alt="Status build Xcode di notch"></td>
<td><img src="docs/clipboard.jpg" alt="Clipboard JSON jadi Swift Codable"></td>
</tr>
<tr>
<td><b>Dibuat untuk developer</b><br>Notifikasi build Xcode, status git, kontrol simulator, Port Manager, Command Snippets, Project Launcher, pembersih penyimpanan Xcode, Provisioning Profile Inspector, dan Environment Doctor.</td>
<td><b>Dari JSON jadi Codable</b><br>Riwayat clipboard (hanya di memori) dengan alat developer: JSON → Swift Codable, rapikan/padatkan JSON, decode JWT, Base64, timestamp, dan warna hex.</td>
</tr>
<tr>
<td><img src="docs/shalat.jpg" alt="Pengingat waktu shalat di notch"></td>
<td><img src="docs/quick-capture.jpg" alt="Quick Capture"></td>
</tr>
<tr>
<td><b>Tak lewatkan waktu shalat</b><br>Jadwal dihitung offline (metode Kemenag, selisih maksimal 1 menit dari jadwal resmi), lima gaya pengingat, arah kiblat, dan sesi fokus dijeda otomatis saat masuk waktu.</td>
<td><b>Satu hotkey, banyak perintah</b><br>Tekan <kbd>⌃</kbd><kbd>⌥</kbd><kbd>Space</kbd> di mana saja untuk mencatat tugas atau menjalankan perintah.</td>
</tr>
<tr>
<td><img src="docs/baterai.jpg" alt="Notch menampilkan baterai yang sedang diisi"></td>
<td><img src="docs/bahasa.jpg" alt="Fonibar dalam bahasa Inggris"></td>
</tr>
<tr>
<td><b>Baterai di notch</b><br>Colok charger dan notch turun sebentar menampilkan persentase serta animasi pengisian. Saat baterai tinggal 20% dan 10%, notch memperingatkanmu. Keduanya bisa dimatikan di Pengaturan → Notch → Daya.</td>
<td><b>Bahasa Indonesia dan Inggris</b><br>Fonibar mengikuti bahasa Mac-mu. Ingin tetap bahasa Indonesia? Buka <b>System Settings → General → Language &amp; Region → Applications</b>, tambahkan Fonibar, lalu pilih Bahasa Indonesia.</td>
</tr>
</table>

### Lainnya

- **Kartu pintar:** isi notch menyesuaikan keadaan, seperti meeting berikutnya, build terakhir, atau ringkasan hari ini.
- **File Tray:** taruh file sementara di notch, lalu seret keluar ke app lain.
- **Kalender:** meeting berikutnya, pengingat, dan durasi fokus yang dipendekkan supaya tidak bentrok.
- **Keep Awake:** jaga Mac tetap menyala, manual atau selama sesi fokus.
- **Widget, Shortcuts, Siri, dan Focus Filter.**
- **Statistik dan Weekly Review** dengan heatmap jam fokus.
- **Pemberitahuan versi baru** langsung di notch, dengan tombol unduh.
- **Aksesibilitas:** label VoiceOver dan dukungan Kurangi gerakan.
- **Hemat energi:** saat notch tertutup, pengecekan di latar belakang dibuat jarang supaya Mac tidak sering terbangun.

### Perintah Quick Capture

| Ketik | Hasil |
|---|---|
| `Rapikan laporan` | Tugas baru |
| `fokus 25` | Mulai sesi fokus 25 menit |
| `sim dark` | Simulator yang menyala pindah ke mode gelap |
| `port 3000` | Buka `localhost:3000` di browser |
| `proj nama` | Buka project di editor terakhir |
| `snip pod` / `run pod` | Salin atau jalankan snippet di Terminal |
| `awake 2j` | Jaga Mac menyala selama 2 jam |
| `buka build` | Buka halaman Build di Dashboard |

Perintah versi Inggris juga bisa dipakai, misalnya `focus 25`, `open build`, dan `open tasks`.

## Instalasi

### Unduh

[**⬇︎ Unduh Fonibar versi terbaru (DMG)**](https://github.com/Abdullah2812-alt/FoniBar/releases/latest) · macOS 15+ · Universal

1. Buka DMG, seret **Fonibar** ke **Applications**.
2. Fonibar belum dinotarisasi Apple, jadi macOS memblokirnya saat pertama dibuka. Jalankan sekali:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Fonibar.app
   ```
   atau buka **System Settings → Privacy & Security** lalu klik **Open Anyway**.

Semua versi ada di halaman [Releases](https://github.com/Abdullah2812-alt/FoniBar/releases).

### Build dari source

#### Kebutuhan

- macOS 15 atau lebih baru
- Xcode terbaru (dikembangkan dengan Xcode 27)
- [Tuist](https://tuist.dev) 4

#### Build

```bash
git clone https://github.com/Abdullah2812-alt/FoniBar.git
cd FoniBar
tuist generate
```

Lalu tekan <kbd>⌘</kbd><kbd>R</kbd> di Xcode.

> [!NOTE]
> `Project.swift` memakai sertifikat Apple Development milik penulis. Ganti `CODE_SIGN_IDENTITY` dan `DEVELOPMENT_TEAM` di bagian `signing`, serta Team ID di `appGroup`, dengan milikmu sendiri sebelum build.

#### Pasang ke /Applications

```bash
scripts/install.sh
```

Untuk membuat DMG di `dist/`:

```bash
scripts/release.sh
```

## Privasi

- **Tanpa server dan tanpa analitik.** Semua data (sesi, tugas, snippet) disimpan lokal di Mac-mu.
- **Clipboard hanya di memori**, hilang saat app ditutup. Isi dari pengelola sandi tidak direkam.
- **Internet hanya dipakai untuk dua hal:** mencari lokasi shalat lewat MapKit (jadwalnya sendiri dihitung offline), dan mengecek versi baru di halaman rilis GitHub sehari sekali. Pengecekan pembaruan bisa dimatikan di Pengaturan → Umum.
- **Semua izin opsional** (Kalender, Automation, Accessibility) dan hanya diminta saat fiturnya kamu nyalakan.

## Struktur project

```
FocusBar/
├── Sources/      # App: Notch, Timer, Prayer, Developer, Clipboard, Media, Views, …
├── Widget/       # Widget extension
├── Shared/       # Kode bersama app dan widget
├── Tests/        # Swift Testing (180+ tes)
└── Resources/    # Asset catalog, ikon, dan String Catalog (id, en)
Marketing/        # Kode render video iklan, musik, dan ikon
scripts/          # install.sh, release.sh, sync-strings.sh
```

> Nama folder, modul, dan bundle ID masih `FocusBar` (nama lama) supaya data dan izin pengguna lama tidak hilang.

### Terjemahan

Teks di kode ditulis dalam bahasa Indonesia; terjemahan Inggrisnya ada di `FocusBar/Resources/Localizable.xcstrings`. Setelah menambah teks baru, build lalu jalankan:

```bash
scripts/sync-strings.sh
```

Skrip ini memasukkan teks baru ke catalog dan menunjukkan berapa yang belum diterjemahkan.

### Alur branch

Buka PR ke `Dev`. Branch `main` hanya menerima PR dari `Dev`; aturan ini dicek otomatis oleh GitHub Actions.

### Menjalankan tes

```bash
xcodebuild test -project FocusBar.xcodeproj -scheme FocusBar -destination 'platform=macOS'
```

## Lisensi

Fonibar dirilis dengan [lisensi MIT](LICENSE). Komponen pihak ketiga tercantum di [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

<div align="center">
<sub>Dibuat dengan SwiftUI di Indonesia.</sub>
</div>
