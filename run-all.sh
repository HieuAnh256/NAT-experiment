#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
for script in 01-build-network.sh 02-configure-nat.sh 03-capture-packets.sh 04-test-dnat.sh; do
    bash "$script"
done
