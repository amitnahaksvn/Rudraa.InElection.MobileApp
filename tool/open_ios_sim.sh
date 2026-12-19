#!/bin/zsh
# Boots the iOS simulator and opens it in Xcode's DeviceHub.
SIM_ID="${1:-7E79460D-3F82-459F-8536-17E128641F1C}" # iPhone 17 Pro
xcrun simctl boot "$SIM_ID" 2>/dev/null || true
xcrun simctl bootstatus "$SIM_ID" -b
open -a /Applications/Xcode.app/Contents/Applications/DeviceHub.app
