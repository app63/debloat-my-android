# Agent Guidance: debloat-my-android

## Core Logic & Constraints
- **Safety First**: Never modify `tools/debloat.sh` to remove protections for the Google Play Store (`com.android.vending`), Google Play Services (`com.google.android.gms`), core system components, or the dynamically detected default launcher (and abort if launcher detection returns empty). Removing these will brick the device or disable app updates.
- **Removal Strategy**: The repository uses `pm uninstall -k --user 0` for removals. This is a non-root method that allows restoration via `cmd package install-existing`.

## Operational Commands
- **Debloat**: `chmod +x tools/debloat.sh && ./tools/debloat.sh [device_id/ip]` (supports USB serials, IPs, or auto-detection if only one device is connected).
- **Tracker-only debloat**: `./tools/debloat.sh --trackers-only [device_id/ip]` removes only the explicit tracker/telemetry package names in `TRACKER_PACKAGES`; it does not scan or remove SDK code bundled into other apps.
- **Restore**: Run `./tools/restore.sh --manifest <manifest_file> [device_id/ip]` or `./tools/restore.sh --package <package_name> [device_id/ip]`, or per-package via `adb shell cmd package install-existing <package_name>` (or `pm enable <package_name>` if disabled).

## Development Workflow
- **New Scripts**: Place all ADB-related utility scripts in the `tools/` directory.
- **Permissions**: Ensure all scripts in `tools/` are executable (`chmod +x`).
- **Verification**: When adding new package lists or removal logic, verify the `cmd package resolve-activity` and `dumpsys window` launcher detection logic still correctly identifies the default/active launcher to prevent accidental removal.

## Repo Structure
- `tools/`: All executable ADB scripts and logic.
- `README.md`: Primary user documentation and safety warnings.
