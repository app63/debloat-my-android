#!/bin/bash

# restore.sh - Android Phone Restore
# Usage: ./tools/restore.sh [--manifest <file>] [--package <pkg>] [device_id/ip]

set -u

usage() {
    echo "Usage: $0 [--manifest <file>] [--package <pkg>] [device_id/ip]"
}

MANIFEST=""
PACKAGE=""
TARGET=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --manifest)
            if [ "$#" -lt 2 ] || [ -z "$2" ]; then
                echo "Error: --manifest requires a file path." >&2
                usage >&2
                exit 1
            fi
            MANIFEST=$2
            shift 2
            ;;
        --package)
            if [ "$#" -lt 2 ] || [ -z "$2" ]; then
                echo "Error: --package requires a package name." >&2
                usage >&2
                exit 1
            fi
            PACKAGE=$2
            shift 2
            ;;
        -*)
            echo "Error: Unknown option '$1'" >&2
            usage >&2
            exit 1
            ;;
        *)
            if [ -n "$TARGET" ]; then
                usage >&2
                exit 1
            fi
            TARGET=$1
            shift
            ;;
    esac
done

if [ -n "$MANIFEST" ] && [ -n "$PACKAGE" ]; then
    echo "Error: --manifest and --package cannot be combined." >&2
    exit 1
fi

if [ -n "$MANIFEST" ] && [ ! -r "$MANIFEST" ]; then
    echo "Error: Manifest file '$MANIFEST' not found or not readable." >&2
    exit 1
fi

if [ -n "$TARGET" ]; then
    if [[ "$TARGET" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(:[0-9]+)?$ ]]; then
        echo "Connecting to $TARGET..."
        adb connect "$TARGET" > /dev/null 2>&1 || true
    fi
    ADB_CMD=(adb -s "$TARGET")
else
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

if ! RAW_MODEL=$("${ADB_CMD[@]}" shell getprop ro.product.model 2>/dev/null); then
    echo "Error: Could not connect to device. Make sure USB debugging is enabled and the device is authorized." >&2
    exit 1
fi
MODEL=$(printf '%s' "$RAW_MODEL" | tr -d '\r')
echo "Connected to ${MODEL:-Android Device}"

restore_package() {
    local action=$1
    local pkg=$2
    echo "Restoring $pkg ($action)..."
    if [ "$action" = "disable" ]; then
        if ! "${ADB_CMD[@]}" shell pm enable "$pkg" < /dev/null > /dev/null 2>&1; then
            echo "Warning: Failed to re-enable $pkg" >&2
            return 1
        fi
    else
        if ! "${ADB_CMD[@]}" shell cmd package install-existing "$pkg" < /dev/null > /dev/null 2>&1; then
            if ! "${ADB_CMD[@]}" shell pm enable "$pkg" < /dev/null > /dev/null 2>&1; then
                echo "Warning: Failed to restore $pkg" >&2
                return 1
            fi
        fi
    fi
    return 0
}

echo "Starting restoration process..."

if [ -n "$PACKAGE" ]; then
    restore_package "uninstall" "$PACKAGE"
elif [ -n "$MANIFEST" ]; then
    FAILURES=0
    while IFS=' ' read -r COL1 COL2 _; do
        [ -z "$COL1" ] && continue
        case "$COL1" in
            \#*) continue ;;
            uninstall|disable)
                [ -z "$COL2" ] && continue
                restore_package "$COL1" "$COL2" || FAILURES=$((FAILURES + 1))
                ;;
            *)
                restore_package "uninstall" "$COL1" || FAILURES=$((FAILURES + 1))
                ;;
        esac
    done < "$MANIFEST"
    if [ "$FAILURES" -gt 0 ]; then
        echo "Restore completed with $FAILURES warning(s)." >&2
        exit 1
    fi
else
    echo "To restore a specific package, use: ./tools/restore.sh --package <package_name> [device_id/ip]"
    echo "Or via ADB directly: adb shell cmd package install-existing <package_name>"
    LOG_DIR="${DEBLOAT_LOG_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/debloat-my-android}"
    if [ -d "$LOG_DIR" ]; then
        LATEST_MANIFEST=""
        for CANDIDATE in "$LOG_DIR"/removed_*.log; do
            [ -f "$CANDIDATE" ] && LATEST_MANIFEST="$CANDIDATE"
        done
        if [ -n "$LATEST_MANIFEST" ]; then
            echo "Latest debloat manifest found: $LATEST_MANIFEST"
            echo "To restore all packages from that run: ./tools/restore.sh --manifest \"$LATEST_MANIFEST\" [device_id/ip]"
        fi
    fi
fi

echo "Restore process finished."
