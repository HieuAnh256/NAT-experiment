#!/usr/bin/env bash
set -Eeuo pipefail

if (( EUID != 0 )); then echo "Run: sudo bash $0"; exit 1; fi
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

for script in 01-build-network.sh 02-configure-nat.sh 03-capture-packets.sh 04-test-dnat.sh; do
    echo
    echo "============================================================"
    bash "$script"
done
echo
echo "============================================================"
echo "ALL FOUR REQUIREMENTS PASSED."
