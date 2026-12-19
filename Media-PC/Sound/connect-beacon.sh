#!/usr/bin/env bash

set -eux
set -o pipefail

MAC="D8:45:A3:EE:07:96"
sleep 2 || exit 1
if bluetoothctl info "$MAC" | grep -q "Connected: yes"
then
  exit 0
fi
bluetoothctl connect "$MAC" >/dev/null 2>&1 || true
"${HOME}/Linux/Media-PC/Desktop/Speakers Room And Bluetooth" || exit 1
