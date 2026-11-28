#!/usr/bin/env bash
# ==============================================================================
# Wireless Debugging Helper Script for Flutter / Android
# ==============================================================================

set -e

ADB_PATH=$(which adb 2>/dev/null || echo "$HOME/Library/Android/sdk/platform-tools/adb")

if [ ! -f "$ADB_PATH" ]; then
  echo "❌ Error: ADB not found. Ensure Android platform-tools is installed."
  exit 1
fi

echo "=========================================================="
echo "📶  SIMSDEY WIRELESS DEBUGGING HELPER"
echo "=========================================================="
echo "Select your wireless debugging method:"
echo "1) Android 11+ (Pair with Pairing Code - No USB needed)"
echo "2) Connect with USB cable first (adb tcpip 5555)"
echo "3) Connect directly to known Device IP (e.g., 192.168.x.x:5555)"
echo "4) Show currently connected devices"
echo "=========================================================="
read -p "Enter choice [1-4]: " choice

case $choice in
  1)
    echo ""
    echo "👉 On your Android device:"
    echo "   1. Go to Settings > Developer Options"
    echo "   2. Enable 'Wireless debugging'"
    echo "   3. Tap 'Pair device with pairing code'"
    echo ""
    read -p "Enter IP address & pairing port (e.g., 192.168.1.50:37123): " pair_addr
    read -p "Enter 6-digit pairing code: " pair_code
    echo "Pairing with $pair_addr..."
    "$ADB_PATH" pair "$pair_addr" "$pair_code"
    echo ""
    read -p "Now enter the IP & connect port shown on the main Wireless Debugging screen (e.g., 192.168.1.50:41235): " conn_addr
    "$ADB_PATH" connect "$conn_addr"
    ;;
  2)
    echo ""
    echo "🔌 Plug your Android phone into this Mac with a USB cable."
    echo "Checking USB connection..."
    "$ADB_PATH" devices
    echo ""
    echo "Switching ADB to TCP/IP mode on port 5555..."
    "$ADB_PATH" tcpip 5555
    echo ""
    echo "✅ Success! You can now UNPLUG the USB cable."
    echo "Find your phone's Wi-Fi IP address in Settings > About Phone > Status > IP Address."
    read -p "Enter phone IP address (e.g. 192.168.1.50): " phone_ip
    "$ADB_PATH" connect "${phone_ip}:5555"
    ;;
  3)
    echo ""
    read -p "Enter phone IP address and port (e.g. 192.168.1.50:5555): " phone_addr
    "$ADB_PATH" connect "$phone_addr"
    ;;
  4)
    ;;
  *)
    echo "Invalid option."
    exit 1
    ;;
esac

echo ""
echo "📱 Connected Devices:"
"$ADB_PATH" devices -l
echo ""
echo "🚀 To run the Flutter app on your wireless device:"
echo "   flutter run"
echo "=========================================================="

