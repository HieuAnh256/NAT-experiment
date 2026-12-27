#!/usr/bin/env bash
set -Eeuo pipefail

if (( EUID != 0 )); then echo "Run: sudo bash $0"; exit 1; fi
trap 'echo "ERROR: step 3 failed at line $LINENO. Check the capture logs and rerun." >&2' ERR
STATE=/run/nat-lab-demo
ip netns exec r1 nft list table ip nat >/dev/null 2>&1 || {
    echo "Run steps 1 and 2 first."; exit 1;
}

echo "=== REQUIREMENT 3: CAPTURE AND CONNECTION TRACKING ==="
port=$((40000 + RANDOM % 10000))
echo "Both LAN hosts will use source port $port for the same destination."
url=http://198.51.100.2:8000

# Capture both interfaces simultaneously. Time limits prevent hanging.
timeout --signal=INT 5 ip netns exec r1 tcpdump -nnl -i br0 \
    'tcp port 8000' > "$STATE/lan.txt" 2>&1 &
lan_pid=$!
timeout --signal=INT 5 ip netns exec r1 tcpdump -nnl -i wan0 \
    'tcp port 8000' > "$STATE/wan.txt" 2>&1 &
wan_pid=$!

sleep 1

ip netns exec h1 curl --noproxy '*' -fsS --max-time 3 \
    --local-port "$port" -o /dev/null "$url" &
h1_pid=$!
ip netns exec h2 curl --noproxy '*' -fsS --max-time 3 \
    --local-port "$port" -o /dev/null "$url" &
h2_pid=$!
traffic_ok=1
wait "$h1_pid" || traffic_ok=0
wait "$h2_pid" || traffic_ok=0
wait "$lan_pid" || true
wait "$wan_pid" || true
(( traffic_ok )) || { echo "Traffic failed; check step 2."; exit 1; }

echo
echo "--- LAN SIDE: BEFORE TRANSLATION ---"
grep 'Flags \[S\]' "$STATE/lan.txt" || true
echo
echo "--- WAN SIDE: AFTER TRANSLATION ---"
grep 'Flags \[S\]' "$STATE/wan.txt" || true

echo
echo "--- CONNECTION TRACKING ---"
ip netns exec r1 conntrack -L -p tcp > "$STATE/conntrack.txt" 2>&1
grep 'dport=8000' "$STATE/conntrack.txt" || true

grep -Fq "192.168.10.2.$port > 198.51.100.2.8000" "$STATE/lan.txt"
grep -Fq "192.168.10.3.$port > 198.51.100.2.8000" "$STATE/lan.txt"

# Each simultaneous connection should have a distinct translated WAN port.
mapfile -t translated < <(sed -nE \
    's/.*IP 198\.51\.100\.1\.([0-9]+) > 198\.51\.100\.2\.8000: Flags \[S\].*/\1/p' \
    "$STATE/wan.txt" | sort -u)
if (( ${#translated[@]} < 2 )); then
    echo "ERROR: capture did not show both translated connections." >&2
    echo "Rerun step 3 to obtain a fresh capture." >&2
    exit 1
fi

echo
echo "LAN source port: $port (same on both hosts)"
echo "WAN source ports: ${translated[*]} (distinct)"
echo "PASS: IP and port translation observed."
echo "Full capture logs: $STATE/lan.txt and $STATE/wan.txt"
