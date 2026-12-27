#!/usr/bin/env bash
set -Eeuo pipefail

if (( EUID != 0 )); then echo "Run: sudo bash $0"; exit 1; fi
trap 'echo "ERROR: step 1 stopped at line $LINENO. Run reset.sh before retrying." >&2' ERR

echo "=== REQUIREMENT 1: BUILD LAN ==="
packages=(iproute2 nftables conntrack tcpdump curl python3 iputils-ping)
commands=(ip nft conntrack tcpdump curl python3 ping)
missing=0
for command in "${commands[@]}"; do
    command -v "$command" >/dev/null || missing=1
done
if (( missing )); then
    echo "Installing missing dependencies (Internet required)..."
    apt-get update
    apt-get install -y "${packages[@]}"
fi

for ns in h1 h2 r1 ext; do
    if ip netns list | awk '{print $1}' | grep -Fxq "$ns"; then
        echo "Namespace $ns already exists. Run sudo bash reset.sh if it belongs to this lab." >&2
        exit 1
    fi
done

STATE=/run/nat-lab-demo
install -d -m 700 "$STATE"

echo "[1/4] Creating network namespaces..."
for ns in h1 h2 r1 ext; do
    ip netns add "$ns"
    ip -n "$ns" link set lo up
done

echo "[2/4] Connecting virtual Ethernet links..."
ip link add h1eth netns h1 type veth peer name r1h1 netns r1
ip link add h2eth netns h2 type veth peer name r1h2 netns r1
ip link add wan0 netns r1 type veth peer name ext0 netns ext

ip -n r1 link add br0 type bridge
ip -n r1 link set r1h1 master br0
ip -n r1 link set r1h2 master br0
ip -n r1 link set br0 up
ip -n r1 link set r1h1 up
ip -n r1 link set r1h2 up

echo "[3/4] Assigning addresses and routes..."
ip -n h1 addr add 192.168.10.2/24 dev h1eth
ip -n h2 addr add 192.168.10.3/24 dev h2eth
ip -n r1 addr add 192.168.10.1/24 dev br0
ip -n r1 addr add 198.51.100.1/24 dev wan0
ip -n ext addr add 198.51.100.2/24 dev ext0
ip -n h1 link set h1eth up
ip -n h2 link set h2eth up
ip -n r1 link set wan0 up
ip -n ext link set ext0 up
ip -n h1 route add default via 192.168.10.1
ip -n h2 route add default via 192.168.10.1
ip netns exec r1 sysctl -qw net.ipv4.ip_forward=1

echo "[4/4] Verifying connections..."
echo "Host 1 -> Host 2:"
ip netns exec h1 ping -c 2 -W 2 192.168.10.3
echo "Router -> External host:"
ip netns exec r1 ping -c 2 -W 2 198.51.100.2

echo
echo "PASS: LAN created. Two hosts, one NAT router and one external host."
