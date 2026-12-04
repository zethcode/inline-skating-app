#!/usr/bin/env bash
# Fails if any prototype-only symbol reaches a release build (addendum §5.4).
# The prototype build is checked too, as a control: if the symbols are missing
# there as well, the grep proves nothing.
set -euo pipefail

key="${1:-developer_key.der}"
symbols=(FakeSource FakeController Scenario)

for device in venusq venusqm; do
    monkeyc -f monkey.jungle    -o "bin/release-$device.prg" -y "$key" -d "$device" -l 3 > /dev/null
    monkeyc -f prototype.jungle -o "bin/proto-$device.prg"   -y "$key" -d "$device" -l 3 > /dev/null

    for symbol in "${symbols[@]}"; do
        if ! grep -q "$symbol" "bin/proto-$device.prg.debug.xml"; then
            echo "CONTROL FAILED: $symbol not found in the prototype build for $device"
            exit 1
        fi
        if grep -q "$symbol" "bin/release-$device.prg.debug.xml"; then
            echo "LEAK: $symbol is in the release build for $device"
            exit 1
        fi
    done
done

echo "Release isolation OK: no prototype symbols in venusq or venusqm release builds."
