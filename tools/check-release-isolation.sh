#!/usr/bin/env bash
# Proves the two builds stay separate (views addendum §5.4, real-recording §3):
#   - no prototype-only symbol reaches a release build;
#   - no live-only symbol (real recording, real sensors) reaches a prototype.
# Each check has a control: the symbol must be present in the other build,
# or the grep proves nothing.
set -euo pipefail

key="${1:-developer_key.der}"
fake_symbols=(FakeSource FakeController Scenario)
live_symbols=(GarminRecorder LiveSource)

for device in venusq venusqm; do
    monkeyc -f monkey.jungle    -o "bin/release-$device.prg" -y "$key" -d "$device" -l 3 > /dev/null
    monkeyc -f prototype.jungle -o "bin/proto-$device.prg"   -y "$key" -d "$device" -l 3 > /dev/null
    release="bin/release-$device.prg.debug.xml"
    proto="bin/proto-$device.prg.debug.xml"

    for symbol in "${fake_symbols[@]}"; do
        if ! grep -q "$symbol" "$proto"; then
            echo "CONTROL FAILED: $symbol not found in the prototype build for $device"
            exit 1
        fi
        if grep -q "$symbol" "$release"; then
            echo "LEAK: $symbol is in the release build for $device"
            exit 1
        fi
    done

    for symbol in "${live_symbols[@]}"; do
        if ! grep -q "$symbol" "$release"; then
            echo "CONTROL FAILED: $symbol not found in the release build for $device"
            exit 1
        fi
        if grep -q "$symbol" "$proto"; then
            echo "LEAK: $symbol is in the prototype build for $device"
            exit 1
        fi
    done
done

echo "Release isolation OK: no prototype symbols in release, no live symbols in prototype (venusq, venusqm)."
