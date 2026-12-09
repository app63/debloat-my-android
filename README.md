# Android Phone Debloater Skill

This repository provides a specialized skill for AI agents (like OpenCode and Claude) to debloat Android phones and tablets using ADB (Android Debug Bridge). It removes unnecessary pre-installed apps (bloatware), including Google apps and brand-specific apps, while ensuring the device remains functional.

## 🛠️ Installation as a Skill

To use this as a skill, simply provide the following GitHub URL to your AI agent (OpenCode, Claude, etc.):
`https://github.com/app63/debloat-my-android`

The agent will automatically load the `AGENTS.md` and `README.md` instructions to safely debloat your device.

## 🤖 Agent Instructions

When this repository is loaded as a skill, the agent should:
1. **Verify ADB**: Check if `adb` is available in the environment.
2. **Connect Device**: Use `./tools/debloat.sh` with the provided device ID or IP (with optional `:port`).
3. **Safety Check**: Inform the user that the Google Play Store, Google Play Services, core Android system packages, and the detected default Launcher are protected and will not be removed (and the script aborts if the launcher cannot be detected).
4. **Execution**: Run the debloat script and report the result (including the saved removal manifest path).

## 🚀 Features

- **Comprehensive Removal**: Targets installed non-protected packages while preserving critical system components.
- **Safety First**: 
  - **Protects Google Play Store & Play Services**: Ensures you can still install, update, and run apps.
  - **Protects Core Android Components**: Protects `android`, System UI, Settings, Telephony, WebView, IME, and Package Installer packages.
  - **Protects Default Launcher**: Dynamically detects and protects the default/active launcher (and aborts if it cannot be detected) to prevent bricking the device.
- **Manifest Logging & Restoration**: Logs uninstalled/disabled packages to a manifest file so `tools/restore.sh` can re-install or re-enable them.
- **Fallback Mechanism**: If a package cannot be fully uninstalled, the tool attempts to disable it.
- **ADB Integration**: Works over USB or Wi-Fi.

## 🛠️ Prerequisites

1. **ADB Installed**: Ensure you have `adb` installed on your computer.
2. **USB Debugging Enabled**: 
   - Go to `Settings` $\rightarrow$ `About Phone` $\rightarrow$ Tap `Build Number` 7 times.
   - Go to `Settings` $\rightarrow$ `System` $\rightarrow$ `Developer Options` $\rightarrow$ Enable `USB Debugging`.
3. **Device Connected**: Connect your phone to your computer via USB or Wi-Fi.

## 📖 Usage

### For AI Agents
The agent can simply run:
```bash
chmod +x tools/debloat.sh
./tools/debloat.sh [device_id/ip]
```

### Manual Usage
If you are running this manually:
```bash
chmod +x tools/debloat.sh
./tools/debloat.sh <your_device_id_or_ip>
```

To remove only an explicit list of known tracker and telemetry packages without
touching the broader package inventory:
```bash
./tools/debloat.sh --trackers-only <your_device_id_or_ip>
```
Tracker-only mode always protects Google Play Store, Google Play Services, and the
active launcher. It does not claim to detect or remove third-party SDK code embedded
inside other apps.

### Restoring apps
`tools/debloat.sh` writes a manifest of uninstalled/disabled packages (under `~/.local/share/debloat-my-android/` by default, or `$DEBLOAT_LOG_DIR`). You can restore everything from a run or a single package with `tools/restore.sh`:
```bash
./tools/restore.sh --manifest <path_to_manifest> [device_id/ip]
./tools/restore.sh --package <package_name> [device_id/ip]
```
Or reinstall a single package directly via ADB:
```bash
adb shell cmd package install-existing <package_name>
```

## 📂 Project Structure

- `tools/`: Contains the core scripts for debloating and restoration.
  - `debloat.sh`: The main script to remove bloatware.
  - `restore.sh`: Utility script for restoration guidance.
- `AGENTS.md`: Specific guidance for AI agents operating in this repo.

## ⚠️ Disclaimer

**Use this tool at your own risk.** While we take precautions to protect the launcher and Play Store, removing system apps can sometimes lead to unexpected behavior. Always ensure you have a backup of your important data.
