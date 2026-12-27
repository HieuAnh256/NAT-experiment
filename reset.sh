#!/usr/bin/env bash
set -Eeuo pipefail

if (( EUID != 0 )); then echo "Run: sudo bash $0"; exit 1; fi
echo "This resets namespaces used by the lab: h1, h2, r1, ext."
echo "Any processes inside those namespaces will be stopped."
echo "If those names are used by another project, do not continue."

if [[ "${1:-}" != --yes ]]; then
    read -r -p "Reset the lab? [y/N] " answer
    [[ "$answer" == y || "$answer" == Y ]] || { echo "Cancelled."; exit 0; }
fi

for ns in h1 h2 r1 ext; do
    if ip netns list | awk '{print $1}' | grep -Fxq "$ns"; then
        mapfile -t pids < <(ip netns pids "$ns")
        if (( ${#pids[@]} )); then
            kill "${pids[@]}" 2>/dev/null || true
            sleep 0.2
            mapfile -t pids < <(ip netns pids "$ns")
            if (( ${#pids[@]} )); then kill -KILL "${pids[@]}" 2>/dev/null || true; fi
        fi
        ip netns del "$ns"
        echo "Removed namespace: $ns"
    fi
done
rm -rf -- /run/nat-lab-demo
echo "Lab reset complete. Ready for step 1."
