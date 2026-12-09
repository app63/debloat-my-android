#!/bin/bash

# debloat.sh - Android Phone Debloater
# Usage: ./tools/debloat.sh [--trackers-only] [device_id/ip]
# If no argument is provided, it attempts to use the only connected device.

set -u

usage() {
    echo "Usage: $0 [--trackers-only] [device_id/ip]"
}

TRACKERS_ONLY=false
TARGET=""

for ARG in "$@"; do
    case "$ARG" in
        -h|--help)
            usage
            exit 0
            ;;
        --trackers-only)
            TRACKERS_ONLY=true
            ;;
        -*)
            echo "Error: Unknown option '$ARG'" >&2
            usage >&2
            exit 1
            ;;
        *)
            if [ -n "$TARGET" ]; then
                usage >&2
                exit 1
            fi
            TARGET=$ARG
            ;;
    esac
done

if [ -n "$TARGET" ]; then
    # If target looks like an IPv4 address (with optional :port), connect first
    if [[ "$TARGET" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(:[0-9]+)?$ ]]; then
        echo "Connecting to $TARGET..."
        adb connect "$TARGET" > /dev/null 2>&1 || true
    fi
    ADB_CMD=(adb -s "$TARGET")
else
    # Check if exactly one ready device is connected
    DEVICE_COUNT=$(adb devices | tr -d '\r' | awk '$2 == "device" { count++ } END { print count + 0 }')
    if [ "$DEVICE_COUNT" -eq 1 ]; then
        echo "No target specified. Using the only connected device..."
        ADB_CMD=(adb)
    else
        echo "Error: Please specify a device ID or IP address when multiple (or no) devices are connected." >&2
        usage >&2
        exit 1
    fi
fi

# Verify connection
if ! RAW_MODEL=$("${ADB_CMD[@]}" shell getprop ro.product.model 2>/dev/null); then
    echo "Error: Could not connect to device. Make sure USB debugging is enabled and the device is authorized." >&2
    exit 1
fi
MODEL=$(printf '%s' "$RAW_MODEL" | tr -d '\r')
echo "Connected to ${MODEL:-Android Device}"

# List of packages to PROTECT (Never delete/disable)
# 1. Google Play Store & Play Services
# 2. Core Android OS / UI / Telephony / WebView / Input / Package Installer
# 3. Dynamically detected default launcher (added below)
PROTECTED_PACKAGES=(
    "com.android.vending"
    "com.google.android.gms"
    "android"
    "com.android.systemui"
    "com.android.settings"
    "com.android.phone"
    "com.android.server.telecom"
    "com.android.shell"
    "com.android.keychain"
    "com.android.externalstorage"
    "com.android.providers.settings"
    "com.android.providers.telephony"
    "com.android.providers.contacts"
    "com.android.providers.media"
    "com.android.packageinstaller"
    "com.google.android.packageinstaller"
    "com.android.permissioncontroller"
    "com.google.android.permissioncontroller"
    "com.android.webview"
    "com.google.android.webview"
    "com.android.inputmethod.latin"
    "com.google.android.inputmethod.latin"
    "com.android.networkstack"
    "com.google.android.networkstack"
)

detect_launcher() {
    local launcher=""

    # Prefer the configured default HOME activity when supported by the device
    launcher=$(
        "${ADB_CMD[@]}" shell cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN 2>/dev/null \
            | tr -d '\r' \
            | sed -n 's/^[[:space:]]*\([A-Za-z0-9_.]*\)\/.*$/\1/p' \
            | head -n 1
    )

    if [ -n "$launcher" ]; then
        echo "$launcher"
        return 0
    fi

    # Fallback to dumpsys window (supports both package=<pkg>/<act> and Window{... u0 <pkg>/<act>})
    local window_lines
    window_lines=$(
        "${ADB_CMD[@]}" shell dumpsys window 2>/dev/null \
            | tr -d '\r' \
            | grep -E 'mCurrentFocus|mFocusedApp' || true
    )

    launcher=$(
        printf '%s\n' "$window_lines" \
            | sed -n 's/.*package=\([A-Za-z0-9_.]*\)\/.*/\1/p' \
            | head -n 1
    )

    if [ -z "$launcher" ]; then
        launcher=$(
            printf '%s\n' "$window_lines" \
                | sed -n 's/.*[[:space:]]\([A-Za-z0-9_.]*\)\/[^[:space:]]*.*/\1/p' \
                | head -n 1
        )
    fi

    echo "$launcher"
}

# Dynamically find the current default launcher to protect it; abort if undetected
CURRENT_LAUNCHER=$(detect_launcher)
if [ -z "$CURRENT_LAUNCHER" ]; then
    echo "Error: Could not detect current default launcher; aborting to prevent bricking the device." >&2
    exit 1
fi

PROTECTED_PACKAGES+=("$CURRENT_LAUNCHER")
echo "Protecting current launcher: $CURRENT_LAUNCHER"

# Explicit tracker package names. These are not inferred from app labels or SDK
# signatures and are separate from Android Play Services, which remains protected.
TRACKER_PACKAGES=(
    "com.facebook.katana"
    "com.facebook.orca"
    "com.instagram.android"
    "com.snapchat.android"
    "com.twitter.android"
    "com.zhiliaoapp.musically"
    "com.google.mainline.go.telemetry"
)

LOG_DIR="${DEBLOAT_LOG_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/debloat-my-android}"
MANIFEST_FILE=""
if mkdir -p "$LOG_DIR" 2>/dev/null; then
    MANIFEST_FILE=$(mktemp "$LOG_DIR/removed_$(date +%Y%m%d_%H%M%S)_XXXXXX.log")
fi

log_action() {
    local action=$1
    local pkg=$2
    if [ -n "$MANIFEST_FILE" ]; then
        printf '%s %s\n' "$action" "$pkg" >> "$MANIFEST_FILE"
    fi
}

if [ "$TRACKERS_ONLY" = true ]; then
    echo "Running in tracker-only mode..."
fi

echo "Starting debloat process..."

# Get all installed packages
ALL_PACKAGES=$("${ADB_CMD[@]}" shell pm list packages -u 2>/dev/null | tr -d '\r')

for PKG in $ALL_PACKAGES; do
    PKG=${PKG#package:}
    [ -z "$PKG" ] && continue

    if [ "$TRACKERS_ONLY" = true ]; then
        IS_TRACKER=false
        for TRACKER in "${TRACKER_PACKAGES[@]}"; do
            if [ "$PKG" == "$TRACKER" ]; then
                IS_TRACKER=true
                break
            fi
        done
        if [ "$IS_TRACKER" = false ]; then
            continue
        fi
    fi

    # Skip protected packages
    SKIP=false
    for PROTECTED in "${PROTECTED_PACKAGES[@]}"; do
        if [ "$PKG" == "$PROTECTED" ]; then
            SKIP=true
            break
        fi
    done

    if [ "$SKIP" = true ]; then
        echo "Skipping protected package: $PKG"
        continue
    fi

    echo "Removing $PKG..."
    # Attempt to uninstall for user 0
    if "${ADB_CMD[@]}" shell pm uninstall -k --user 0 "$PKG" > /dev/null 2>&1; then
        log_action "uninstall" "$PKG"
    else
        echo "Could not uninstall $PKG, attempting to disable..."
        if "${ADB_CMD[@]}" shell pm disable-user --user 0 "$PKG" > /dev/null 2>&1; then
            log_action "disable" "$PKG"
        else
            echo "Warning: Failed to uninstall or disable $PKG" >&2
        fi
    fi
done

if [ -n "$MANIFEST_FILE" ]; then
    if [ -s "$MANIFEST_FILE" ]; then
        echo "Saved removal manifest to: $MANIFEST_FILE"
    else
        rm -f "$MANIFEST_FILE"
    fi
fi

echo "Debloat complete!"
