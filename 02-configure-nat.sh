#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
bash netdemo setup nat
bash netdemo test before nat
bash netdemo enable nat
bash netdemo test after nat
