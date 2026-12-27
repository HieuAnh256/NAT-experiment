#!/usr/bin/env bash
set -Eeuo pipefail

if (( EUID != 0 )); then echo "Run: sudo bash $0"; exit 1; fi
trap 'echo "ERROR: step 4 stopped at line $LINENO." >&2' ERR
STATE=/run/nat-lab-demo
ip netns exec r1 nft list table ip nat >/dev/null 2>&1 || {
    echo "Run steps 1 and 2 first."; exit 1;
}

echo "=== REQUIREMENT 4: INBOUND CONNECTIVITY / DNAT ==="
install -d -m 700 "$STATE/h1-site"
printf '%s\n' 'Host 1 internal server: port forwarding successful.' > "$STATE/h1-site/index.html"

if ! ip netns exec h1 ss -ltnH 'sport = :8080' | grep -q .; then
    ip netns exec h1 nohup python3 -m http.server 8080 \
        --bind 192.168.10.2 --directory "$STATE/h1-site" \
        > "$STATE/h1-server.log" 2>&1 </dev/null &
    echo $! > "$STATE/h1-server.pid"
    for attempt in {1..20}; do
        if ip netns exec h1 ss -ltnH 'sport = :8080' | grep -q .; then break; fi
        sleep 0.2
    done
fi

# Verify the internal service independently.
ip netns exec r1 curl --noproxy '*' -fsS --max-time 3 \
    -o /dev/null http://192.168.10.2:8080

# Remove a previous DNAT rule before repeating the before/after test.
if ip netns exec r1 nft list chain ip nat prerouting >/dev/null 2>&1; then
    ip netns exec r1 nft flush chain ip nat prerouting
    ip netns exec r1 nft delete chain ip nat prerouting
fi
ip netns exec r1 conntrack -F >/dev/null 2>&1 || true
url=http://198.51.100.1:8080

echo
echo "--- BEFORE PORT FORWARDING ---"
if ip netns exec ext curl --noproxy '*' -fsS --max-time 2 -o /dev/null "$url" \
    2>"$STATE/before-dnat.log"; then
    echo "Unexpected inbound access; inspect router configuration." >&2
    exit 1
else
    echo "PASS: External host cannot reach the internal server yet."
fi

echo
echo "--- ENABLING DNAT ---"
ip netns exec r1 nft add chain ip nat prerouting \
    '{ type nat hook prerouting priority dstnat; policy accept; }'
ip netns exec r1 nft add rule ip nat prerouting \
    iifname "wan0" tcp dport 8080 dnat to 192.168.10.2:8080

echo
echo "--- AFTER PORT FORWARDING ---"
code=$(ip netns exec ext curl --noproxy '*' -fsS --max-time 3 \
    -o "$STATE/inbound-response.txt" -w '%{http_code}' "$url")
echo "External -> Router:8080 -> Host 1:8080: HTTP $code"
[[ "$code" == 200 ]]
cat "$STATE/inbound-response.txt"

echo
ip netns exec r1 nft list table ip nat
echo "PASS: inbound connectivity works through DNAT."
