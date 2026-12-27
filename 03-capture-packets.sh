#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
bash netdemo setup capture
bash netdemo send traffic
bash netdemo show lan
bash netdemo show wan
bash netdemo show conntrack
