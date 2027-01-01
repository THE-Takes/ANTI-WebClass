#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT="${REMINDERS_BUILD_DIR:-$ROOT/build}"
mkdir -p "$OUTPUT/module-cache"
bash "$ROOT/scripts/build-icons.sh"
for ARCH in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -parse-as-library -target "$ARCH-apple-macos14.0" \
        -module-cache-path "$OUTPUT/module-cache" -O \
        "$ROOT/Sources/NativeError.swift" "$ROOT/Sources/Protocol.swift" "$ROOT/Sources/ReminderMetadata.swift" "$ROOT/Sources/ListSelection.swift" "$ROOT/Sources/ListPicker.swift" "$ROOT/Sources/ListCreation.swift" "$ROOT/Sources/ReminderService.swift" "$ROOT/Sources/HelperConfirmation.swift" "$ROOT/Sources/ConfirmationTextView.swift" "$ROOT/Sources/ConfirmationDialog.swift" "$ROOT/Sources/ReminderStore.swift" "$ROOT/Sources/BrowserTarget.swift" "$ROOT/Sources/NativeHostRegistration.swift" "$ROOT/Sources/Host.swift" \
        -o "$OUTPUT/ANTI-WebClassReminders-$ARCH"
done
PRODUCT_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$ROOT/Info.plist")"
for BROWSER in 'Google Chrome' Dia Firefox; do
    APP="$OUTPUT/ANTI-WebClass Reminders $BROWSER.app"
    mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
    cp "$OUTPUT/icons/Reminders.icns" "$APP/Contents/Resources/Reminders.icns"
    cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(tr -d '\n' < "$ROOT/VERSION")" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $(tr -d '\n' < "$ROOT/VERSION")" "$APP/Contents/Info.plist"
    case "$BROWSER" in
        'Google Chrome') BROWSER_ID=chrome ;;
        Dia) BROWSER_ID=dia ;;
        Firefox) BROWSER_ID=firefox ;;
    esac
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.ignavum.anti-webclass.reminders.$BROWSER_ID" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleName $PRODUCT_NAME $BROWSER" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName $PRODUCT_NAME $BROWSER" "$APP/Contents/Info.plist"
    lipo -create "$OUTPUT/ANTI-WebClassReminders-arm64" "$OUTPUT/ANTI-WebClassReminders-x86_64" -output "$APP/Contents/MacOS/ANTI-WebClassReminders"
    SIGN_OPTIONS=(--force --options runtime --entitlements "$ROOT/Reminders.entitlements" --sign "${REMINDERS_SIGN_IDENTITY:--}")
    if [[ "${REMINDERS_SIGN_IDENTITY:--}" != "-" ]]; then SIGN_OPTIONS+=(--timestamp); fi
    codesign "${SIGN_OPTIONS[@]}" "$APP"
    echo "$APP"
done
