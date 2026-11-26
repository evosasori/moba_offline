#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLIENT_DIR="${ROOT_DIR}/client"
APK_PATH="${ROOT_DIR}/build/moba-offline-debug.apk"
PKG_NAME="com.tyr.moba.offline"

if ! command -v godot >/dev/null 2>&1; then
  echo "ERROR: 'godot' is not installed on PATH."
  echo "Install it on Arch Linux with:"
  echo "  sudo pacman -S godot"
  exit 1
fi

if ! command -v adb >/dev/null 2>&1; then
  echo "ERROR: 'adb' not found on PATH."
  exit 1
fi

DEVICES=$(adb devices | awk 'NR>1 && $2=="device" {print $1}')
if [ -z "${DEVICES}" ]; then
  echo "ERROR: No authorized Android phone detected over ADB."
  echo "Connect your phone via USB, enable Developer Options + USB Debugging, and accept the RSA prompt."
  exit 1
fi

GODOT_VER=$(godot --version | sed 's/\.stable.*//' | tr -d '\r')
TPL_DIR="${HOME}/.local/share/godot/export_templates"
if [ ! -d "${TPL_DIR}" ] || [ -z "$(ls -A "${TPL_DIR}" 2>/dev/null)" ]; then
  echo "ERROR: Godot Android export templates not found in ${TPL_DIR}."
  echo "Open Godot Editor once -> Editor -> Manage Export Templates -> Download and Install (version matching ${GODOT_VER})."
  echo "Also configure Editor -> Editor Settings -> Export -> Android:"
  echo "  Java SDK Path: /usr/lib/jvm/java-17-openjdk"
  echo "  Android SDK Path: ${HOME}/Android/Sdk"
  exit 1
fi

"${ROOT_DIR}/scripts/sync_data.sh"
mkdir -p "${ROOT_DIR}/build"

echo "Importing Godot project resources (headless)..."
godot --headless --path "${CLIENT_DIR}" --import --quit

echo "Exporting Android debug APK..."
godot --headless --path "${CLIENT_DIR}" --export-debug "Android" "${APK_PATH}"

echo "Installing APK onto connected device..."
adb wait-for-device
adb install -r "${APK_PATH}"

echo "Setting up optional local Go backend reverse tunnel (tcp:8080)..."
adb reverse tcp:8080 tcp:8080 || true

echo "Launching ${PKG_NAME}..."
adb shell monkey -p "${PKG_NAME}" -c android.intent.category.LAUNCHER 1
echo "Done! Tip: if Go server is running on laptop (scripts/start_server.sh), the phone syncs via 127.0.0.1:8080; otherwise it runs 100% standalone offline."
