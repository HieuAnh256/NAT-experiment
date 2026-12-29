#!/usr/bin/env bash
set -Eeuo pipefail
(( EUID == 0 )) || { echo "Run: sudo bash install.sh"; exit 1; }
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

packages=(iproute2 nftables conntrack tcpdump curl python3 iputils-ping tmux)
commands=(ip nft conntrack tcpdump curl python3 ping ss tmux)
missing=0
for command in "${commands[@]}"; do
    command -v "$command" >/dev/null || missing=1
done
if (( missing )); then
    apt-get update
    apt-get install -y "${packages[@]}"
fi
bash -n netdemo
install -m 0755 netdemo /usr/local/bin/netdemo
echo "Installed /usr/local/bin/netdemo"
netdemo help
