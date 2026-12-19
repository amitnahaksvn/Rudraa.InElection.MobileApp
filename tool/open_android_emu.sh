#!/bin/zsh
# Boots the Android emulator (if none is running) and waits until it is ready.
SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
AVD="${1:-Small_Nexus5}"
if ! "$SDK/platform-tools/adb" devices | grep -q "^emulator-"; then
  nohup "$SDK/emulator/emulator" -avd "$AVD" >/dev/null 2>&1 &
fi
"$SDK/platform-tools/adb" wait-for-device
until [ "$("$SDK/platform-tools/adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do sleep 2; done
