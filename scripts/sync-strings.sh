#!/bin/bash
# Memasukkan teks baru dari kode ke String Catalog. xcodebuild hanya menulis .stringsdata;
# Xcode melakukan sinkronisasi ini sendiri saat build di IDE.
set -euo pipefail
cd "$(dirname "$0")/.."
OBJ=build/Build/Intermediates.noindex/FocusBar.build/Debug
sync() {
    local catalog=$1 dir=$2
    local files=("$dir"/*.stringsdata)
    xcrun xcstringstool sync "$catalog" --stringsdata "${files[@]}"
}
sync FocusBar/Resources/Localizable.xcstrings "$OBJ/FocusBar.build/Objects-normal/arm64"
sync FocusBar/WidgetResources/Localizable.xcstrings "$OBJ/FocusBarWidget.build/Objects-normal/arm64"
python3 - <<'PY'
import json
for f in ["FocusBar/Resources/Localizable.xcstrings", "FocusBar/WidgetResources/Localizable.xcstrings"]:
    strings = json.load(open(f))["strings"]
    missing = [k for k, v in strings.items() if "en" not in v.get("localizations", {}) and v.get("shouldTranslate", True)]
    print(f"{f}: {len(strings)} teks, {len(missing)} belum diterjemahkan")
PY
