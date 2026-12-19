#!/bin/bash

# Sink names identified with `pactl list short sinks`.

set -euxo pipefail

MONO_VOLUME="${MONO_VOLUME:-50%}"
MANAGED_SINKS="hdmi_delayed hdmi_mono_sum combined_sync"

unload_modules_by_name() {
  local mod_name="$1"
  while read -r mod_id name _; do
    if [[ "${name:-}" == "${mod_name}" ]]; then
      pactl unload-module "${mod_id}" || true
    fi
  done < <(pactl list short modules)
}

cleanup_routing() {
  unload_modules_by_name "module-combine-sink"
  unload_modules_by_name "module-loopback"
  unload_modules_by_name "module-remap-sink"

  # Only unload null sinks created by these scripts if present
  while read -r idx sink_name _; do
    for managed in ${MANAGED_SINKS}; do
      if [[ "${sink_name:-}" == "${managed}" ]]; then
        unload_modules_by_name "module-null-sink"
        break 2
      fi
    done
  done < <(pactl list short sinks)
}

cleanup_routing

HDMI_DEVICE="$(pactl list sinks short | awk '$2 ~ /hdmi-stereo/ {print $2; exit}')"
[[ -n "${HDMI_DEVICE}" ]] || { echo "HDMI sink not found" >&2; exit 1; }

pactl set-sink-volume "${HDMI_DEVICE}" 100%
pactl set-sink-mute "${HDMI_DEVICE}" 0

# 1-channel mono sum sink (L+R combined here)
pactl load-module module-null-sink \
  sink_name=hdmi_mono_sum \
  sink_properties="device.description=HDMI_Mono_Sum" \
  channels=1 \
  channel_map=mono >/dev/null

# Route stereo HDMI sink monitor into the mono sum (wait: loop from a stereo null sink?
# Better: use a stereo null sink as source so both channels are captured cleanly)
pactl load-module module-null-sink \
  sink_name=hdmi_delayed \
  sink_properties="device.description=HDMI_Mono_Input" \
  channels=2 \
  channel_map=front-left,front-right >/dev/null

pactl load-module module-loopback \
  source=hdmi_delayed.monitor \
  sink=hdmi_mono_sum \
  latency_msec=20 \
  adjust_time=0 >/dev/null

pactl load-module module-loopback \
  source=hdmi_mono_sum.monitor \
  sink="${HDMI_DEVICE}" \
  channels=1 \
  channel_map=front-left \
  remix=no \
  latency_msec=20 \
  adjust_time=0 >/dev/null

pactl load-module module-loopback \
  source=hdmi_mono_sum.monitor \
  sink="${HDMI_DEVICE}" \
  channels=1 \
  channel_map=front-right \
  remix=no \
  latency_msec=20 \
  adjust_time=0 >/dev/null

pactl set-sink-volume hdmi_mono_sum "${MONO_VOLUME}"
pactl set-sink-mute hdmi_mono_sum 0
pactl set-default-sink hdmi_delayed

echo "Mode: HDMI mono (no Bluetooth)"
pactl list short sinks

echo "Test with \`play-left-right-test\` or \"https://www.youtube.com/watch?v=6TWJaFD6R2s\"" || exit 1
