# NAT Experiment — Live Network Demonstration

Use one short command per action. Preparation is automated, but the important tests and configuration changes are performed separately so the presenter can explain the real cause and effect.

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
