#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
bash netdemo setup dnat
bash netdemo test before dnat
bash netdemo enable dnat
bash netdemo test after dnat
