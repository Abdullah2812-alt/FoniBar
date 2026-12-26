#!/bin/bash
#
#  install.sh
#  FocusBar
#
#  Created by Yanda on 26/12/26.
#
#  Build Release, tutup Fonibar yang sedang jalan, pasang ke /Applications, lalu buka.
#  Pemakaian: scripts/install.sh
#
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/release.sh

APP="build/release/Build/Products/Release/Fonibar.app"
TARGET="/Applications/Fonibar.app"
# Versi sebelum ganti nama. Bundle ID-nya sama, jadi jangan dibiarkan berdampingan.
OLD_APPS=("/Applications/FocusBar.app" "/Applications/Brim.app")
BUNDLE_ID="app.focusbar.FocusBar"

running() { pgrep -xq Fonibar || pgrep -xq Brim || pgrep -xq FocusBar; }

if running; then
    echo "▸ Menutup Fonibar yang sedang jalan"
    # Minta keluar dengan sopan (seperti ⌘Q), bukan dipaksa mati.
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" > /dev/null 2>&1 || true
    for _ in {1..20}; do
        running || break
        sleep 0.25
    done
    if running; then
        echo "✘ Fonibar masih jalan (mungkin dari Xcode). Hentikan dulu, lalu jalankan skrip ini lagi."
        exit 1
    fi
fi

for OLD in "${OLD_APPS[@]}"; do
    [ -d "$OLD" ] || continue
    NAME=$(basename "$OLD" .app)
    echo "▸ Memindahkan $NAME.app lama ke Tempat Sampah (data & pengaturan tetap aman)"
    mv "$OLD" "$HOME/.Trash/$NAME $(date +%Y%m%d-%H%M%S).app"
done

echo "▸ Pasang ke $TARGET"
rm -rf "$TARGET"
ditto "$APP" "$TARGET"

open "$TARGET"
echo "✔ Terpasang. Kalau 'Buka saat login' sebelumnya menyala, matikan lalu nyalakan lagi dari Pengaturan Fonibar."
