# NAT Experiment — Live Network Demonstration

Use one short command per action.als.

## Install or update on Ubuntu

```bash
sudo apt update
sudo apt install -y git
git clone https://github.com/HieuAnh256/NAT-experiment.git
cd NAT-experiment
sudo bash install.sh
```

Already cloned?

```bash
cd ~/NAT-experiment
git pull
sudo bash install.sh
```

The installer installs missing networking tools and copies the command `netdemo` to `/usr/local/bin/netdemo`. Internet access is required for missing packages, not for the lab itself. Install before your presentation.

`netdemo help` lists every command.

If your VM has the old experiment running, reset it before beginning this version:

```bash
sudo netdemo reset
```

Confirm only if the four namespace names belong to this lab. This stops their processes and deletes their namespaces. The reset does not modify the VM's normal network configuration.

## Live six-pane dashboard (recommended for the presentation)

The dashboard uses tmux, which is installed by `install.sh`. Maximize the Ubuntu terminal and reduce its font size if necessary so all six panes are visible. A wide display, ideally around 150 or more terminal columns, makes the side-by-side packet comparison easier to read.

From a regular terminal, start with a clean lab and open the dashboard:

```bash
sudo netdemo dashboard stop
sudo netdemo reset
sudo netdemo dashboard
```

Confirm the reset only if these namespaces are from this experiment. The dashboard does **not** enable NAT, create the LAN or start the HTTP servers automatically. You control those changes using the existing commands.

```text
+----------------------+----------------------+----------------------+
| CONTROL              | HOST 1               | HOST 2               |
| netdemo#             | 192.168.10.2         | 192.168.10.3         |
+----------------------+----------------------+----------------------+
| ROUTER LAN           | ROUTER WAN           | HTTP SERVERS         |
| br0 192.168.10.1     | wan0 198.51.100.1    | ext / h1 access logs |
+----------------------+----------------------+----------------------+
```

- **Control:** enter the original demonstration commands one at a time. This shell already runs as root, so `netdemo setup lan` works without `sudo` (using sudo also works).
- **Host 1 and Host 2:** independent live ICMP and TCP connection packet views from h1eth and h2eth.
- **Router LAN and Router WAN:** two separate live packet captures. Compare the private source address/port on br0 with the translated address/port on wan0.
- **HTTP servers:** real access logs from the external server and internal h1 server; each begins reporting after it is started.

The monitoring panes wait automatically until their interfaces or log files exist. The NAT after-test and packet-capture experiment generate traffic from both hosts, so both host panes show independent activity. Before NAT is enabled, you can see the LAN host’s original packets but the external web server receives no completed HTTP request. Afterwards the server shows the request from the translated IP. For DNAT, the h1 server logs the real inbound HTTP request. The live views use concise packet filters; requirement 3 still provides the detailed captures and conntrack entries.

Click the control pane (or use **Ctrl+B**, then arrow keys) to focus it. Run these commands in order, pausing to explain the real output:

```bash
netdemo setup lan
netdemo test lan

netdemo setup nat
netdemo test before nat
netdemo enable nat
netdemo test after nat

netdemo setup capture
netdemo send traffic
netdemo show lan
netdemo show wan
netdemo show conntrack

netdemo setup dnat
netdemo test before dnat
netdemo enable dnat
netdemo test after dnat
```

Use **Ctrl+B**, then **Z** to zoom the current pane temporarily (repeat to return to the six-pane view). **Ctrl+B**, then **D** detaches from the dashboard. Reopen it with `sudo netdemo dashboard` from a normal terminal. To close the dashboard and clean the lab at the end, detach first:

```bash
sudo netdemo dashboard stop
sudo netdemo reset
```

Closing the dashboard only stops its monitoring panes; it does not remove the simulated network. The explicit reset removes only the four lab namespaces after confirmation.

## Network topology

```text
h1 192.168.10.2 ──┐
                  ├── br0 192.168.10.1   r1   wan0 198.51.100.1 ── ext 198.51.100.2
h2 192.168.10.3 ──┘
      Private LAN (192.168.10.0/24)              WAN (198.51.100.0/24)
```

Linux network namespaces isolate the lab. The router forwards packets; the external server deliberately has no route back to the private LAN.

## Requirement 1 — Build the LAN

Prepare the two hosts, router, bridge, links and routing:

```bash
sudo netdemo setup lan
```

Then inspect the namespace list, interface/IP information, default route and real ping tests:

```bash
sudo netdemo test lan
```

**Explain:** The namespaces simulate separate computers. The bridge connects the LAN, and the router connects the LAN to the WAN.

## Requirement 2 — Configure NAT with masquerading

Prepare the external HTTP server and an empty NAT chain:

```bash
sudo netdemo setup nat
```

Test before NAT:

```bash
sudo netdemo test before nat
```

The actual curl command should time out. Explain why the external server cannot return a packet to the private source address.

Enable NAT:

```bash
sudo netdemo enable nat
```

The exact nftables rule and resulting chain appear in the terminal.

Test after NAT:

```bash
sudo netdemo test after nat
```

Both hosts should receive HTTP 200 and the server response. The external server access log should show the router's WAN address, 198.51.100.1.

**Explain:** The router changes the private source IP to its WAN IP, allowing the external host to send the response back.

## Requirement 3 — Packet capture and connection tracking

Start packet captures on the router's LAN bridge and WAN interface:

```bash
sudo netdemo setup capture
```

Send two concurrent HTTP requests from h1 and h2 using the same source port:

```bash
sudo netdemo send traffic
```

Inspect the original SYN packets on the LAN side:

```bash
sudo netdemo show lan
```

Inspect the translated SYN packets on the WAN side:

```bash
sudo netdemo show wan
```

Inspect the real connection tracking entries:

```bash
sudo netdemo show conntrack
```

Both packets should have a private source IP on the LAN, and the router's WAN IP on the WAN. The common LAN source port should become distinct translated WAN source ports because both connections target the same destination simultaneously. The actual port numbers are selected by the kernel and may vary.

Full packet capture outputs are available as well:

```bash
sudo netdemo show lan full
sudo netdemo show wan full
```

**Explain:** Connection tracking allows the router to distinguish flows and translate returning packets to their original internal sources.

## Requirement 4 — Test inbound connectivity with DNAT

Start an internal web server in h1 and prepare an empty prerouting chain:

```bash
sudo netdemo setup dnat
```

Test access to the router's WAN port 8080:

```bash
sudo netdemo test before dnat
```

The actual curl request should fail because the router has no service listening on port 8080 and no forwarding rule.

Enable DNAT:

```bash
sudo netdemo enable dnat
```

The exact nftables rule and chain appear.

Test again:

```bash
sudo netdemo test after dnat
```

The external host should receive HTTP 200 and the internal server's content. The access log shows the actual external client.

**Explain:** DNAT translates the destination from 198.51.100.1:8080 to 192.168.10.2:8080 and forwards the inbound connection.

## Reset and repeat

```bash
sudo netdemo reset
```

Restart with setup lan. To repeat just NAT, run setup nat again (this also clears previous DNAT). To repeat just DNAT, run setup dnat again. To repeat packet capture, run setup capture then send traffic again. A before-test deliberately shows a real connection failure, not a prewritten success message.

The former script names remain as convenience wrappers; for example, `sudo bash 02-configure-nat.sh` executes the four NAT actions in sequence. For a presentation, use the separate netdemo commands above instead.

To run all requirements sequentially (after installing dependencies, on a clean lab):

```bash
sudo bash run-all.sh
```

## Troubleshooting

- Use a normal Ubuntu VM with root privileges.
- Run the steps in order. The tests depend on the prepared namespaces and servers.
- If a namespace already exists, reset only if it belongs to this lab.
- If packet capture misses a connection, repeat setup capture, send traffic and show the outputs.
- Server and capture files are stored in `/run/nat-lab-demo`. They are intentionally removed by reset.
- Do not reboot between the four requirements.



## Packet Capture Fix

This patch improves the reliability of packet capturing in the NAT
experiment by ensuring that `tcpdump` processes are correctly tracked,
started, and terminated before decoding the captured packets.

### 1. Back Up the Original Script

Before applying the patch, create a backup of the original `netdemo` file.

```bash
cp netdemo netdemo.bak
```

### 2. Apply the Capture Fix

Run the following command from the `NAT-experiment` directory:

```bash
python3 - <<'PY'
from pathlib import Path

p = Path("netdemo")
s = p.read_text()

start = s.index("capture_alive() {")
end = s.index("\nsetup_capture() {", start)

s = s[:start] + r'''capture_alive() {
    local side=$1 pid

    [[ -f "$STATE/$side.pid" ]] || return 1
    read -r pid < "$STATE/$side.pid" || return 1
    [[ "$pid" =~ ^[0-9]+$ && -r "/proc/$pid/comm" ]] || return 1
    [[ $(cat "/proc/$pid/comm" 2>/dev/null) == tcpdump ]] || return 1
    [[ /proc/$pid/ns/net -ef /run/netns/r1 ]]
}

stop_captures() {
    local side pid attempt

    for side in lan wan; do
        if capture_alive "$side"; then
            read -r pid < "$STATE/$side.pid"
            kill -TERM "$pid" 2>/dev/null || true
        fi
    done

    for attempt in {1..30}; do
        if ! capture_alive lan && ! capture_alive wan; then
            rm -f "$STATE/lan.pid" "$STATE/wan.pid"
            return 0
        fi
        sleep 0.1
    done

    die "Packet capture did not stop gracefully."
}

start_capture() {
    local side=$1 iface=$2 attempt

    local -a args=(tcpdump --immediate-mode -U -nn -s 0 \
        -i "$iface" -w - -c 100 'tcp port 8000')

    show_command ip netns exec r1 "${args[@]}"

    rm -f "$STATE/$side.pid"

    nohup ip netns exec r1 bash -c \
        'printf "%s\n" "$$" > "$1"; shift; exec "$@"' \
        bash "$STATE/$side.pid" "${args[@]}" \
        > "$STATE/$side.pcap" \
        2> "$STATE/$side.log" </dev/null &

    for attempt in {1..30}; do
        if grep -Fq 'listening on' "$STATE/$side.log" &&
           capture_alive "$side"; then
            return 0
        fi
        sleep 0.1
    done

    cat "$STATE/$side.log" >&2
    die "Packet capture failed to start."
}

''' + s[end:]

old = '''    wait "$h2pid" || ok=0
    stop_captures
    cat "$STATE/h1-response.txt" "$STATE/h2-response.txt"'''

new = '''    wait "$h2pid" || ok=0
    sleep 1
    stop_captures

    local side
    for side in lan wan; do
        tcpdump -nn -S -r "$STATE/$side.pcap" \
            > "$STATE/$side.txt" \
            2>> "$STATE/$side.log" ||
            die "Could not decode $side capture."
    done

    cat "$STATE/h1-response.txt" "$STATE/h2-response.txt"'''

if s.count(old) != 1:
    raise SystemExit("Unexpected source version; no changes saved.")

s = s.replace(old, new)
p.write_text(s)

print("Capture fix applied.")
PY
```

Expected output:

```text
Capture fix applied.
```

### 3. Verify the Script

Check the modified Bash script for syntax errors:

```bash
bash -n netdemo
```

If no output is displayed, the syntax check has passed.

### 4. Explanation of the Fix

| Modification | Purpose |
| --- | --- |
| PID validation | Verifies that the process is a valid tcpdump process. |
| Namespace validation | Ensures the process belongs to router r1. |
| `--immediate-mode` | Reduces packet capture buffering. |
| `-U` | Writes captured packets promptly. |
| `-nn` | Disables hostname and port name resolution. |
| `-s 0` | Captures complete packets up to tcpdump's snapshot limit. |
| `kill -TERM` | Terminates packet captures gracefully. |
| `sleep 1` | Allows additional time for remaining packets to arrive. |
| `.pcap` files | Stores raw captured packets for later analysis. |
| `tcpdump -nn -S -r` | Decodes captured packets using absolute TCP sequence numbers. |

### 5. Restore the Original Script (Optional)

If the patch causes unexpected behavior, restore the backup:

```bash
cp netdemo.bak netdemo
```

### Notes

- Apply this patch only once.
- The patch requires the expected original version of `netdemo`.
- Packet captures are limited to TCP traffic on port 8000.
- Each capture is limited to 100 packets.
- The patch should be tested against the original script before use.
- Passing the syntax check does not guarantee correct runtime behavior.
