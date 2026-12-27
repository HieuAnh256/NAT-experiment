#!/usr/bin/env bash
set -Eeuo pipefail

if (( EUID != 0 )); then echo "Run: sudo bash $0"; exit 1; fi
trap 'echo "ERROR: step 2 stopped at line $LINENO." >&2' ERR
STATE=/run/nat-lab-demo
for ns in h1 h2 r1 ext; do
    ip netns list | awk '{print $1}' | grep -Fxq "$ns" || {
        echo "Run 01-build-network.sh first."; exit 1;
    }
done

echo "=== REQUIREMENT 2: CONFIGURE MASQUERADING ==="
install -d -m 700 "$STATE/ext-site"
printf '%s\n' 'External server: NAT demonstration successful.' > "$STATE/ext-site/index.html"

# Start the isolated external HTTP server if it is not already running.
if ! ip netns exec ext ss -ltnH 'sport = :8000' | grep -q .; then
    ip netns exec ext nohup python3 -m http.server 8000 \
        --bind 198.51.100.2 --directory "$STATE/ext-site" \
        > "$STATE/ext-server.log" 2>&1 </dev/null &
    echo $! > "$STATE/ext-server.pid"
    for attempt in {1..20}; do
        if ip netns exec ext ss -ltnH 'sport = :8000' | grep -q .; then break; fi
        sleep 0.2
    done
fi

# Make the demonstration repeatable inside the lab router only.
ip netns exec r1 nft delete table ip nat 2>/dev/null || true
ip netns exec r1 conntrack -F >/dev/null 2>&1 || true
url=http://198.51.100.2:8000

echo "Checking external server from router..."
ip netns exec r1 curl --noproxy '*' -fsS --max-time 3 -o /dev/null "$url"

echo
echo "--- BEFORE NAT ---"
if ip netns exec h1 curl --noproxy '*' -fsS --connect-timeout 2 --max-time 2 \
    -o /dev/null "$url" 2>"$STATE/before-nat.log"; then
    echo "Unexpected success: check that external host has no LAN return route." >&2
    exit 1
else
    echo "PASS: Host 1 cannot access the external server without NAT."
fi

echo
echo "--- ENABLING NAT ---"
ip netns exec r1 nft add table ip nat
ip netns exec r1 nft add chain ip nat postrouting \
    '{ type nat hook postrouting priority srcnat; policy accept; }'
ip netns exec r1 nft add rule ip nat postrouting \
    oifname "wan0" ip saddr 192.168.10.0/24 masquerade

echo
echo "--- AFTER NAT ---"
for ns in h1 h2; do
    code=$(ip netns exec "$ns" curl --noproxy '*' -fsS --max-time 3 \
        -o /dev/null -w '%{http_code}' "$url")
    echo "$ns: HTTP $code"
    [[ "$code" == 200 ]]
done

echo
ip netns exec r1 nft list table ip nat
echo "PASS: both LAN hosts can access the external server."
