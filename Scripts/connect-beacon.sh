#!/usr/bin/env bash
MAC="D8:45:A3:EE:07:96"
sleep 2
if bluetoothctl info "$MAC" | grep -q "Connected: yes"; then
  exit 0
fi
bluetoothctl connect "$MAC" >/dev/null 2>&1 || true
