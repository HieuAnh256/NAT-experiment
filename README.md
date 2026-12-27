# NAT Experiment — Computer Networks

A four-step Linux network namespace lab for Ubuntu. All commands run inside an Ubuntu VM, using isolated network namespaces. The experiment does not require Internet access once the tools have been installed.

## Topology

```text
h1: 192.168.10.2/24 \
                     br0 (LAN): 192.168.10.1/24
h2: 192.168.10.3/24 /     r1
                     wan0 (WAN): 198.51.100.1/24
                                   |
                     ext: 198.51.100.2/24
```

## Prerequisites

- Ubuntu VM with sudo/root access and Linux network namespace support.
- Required tools: iproute2, nftables, conntrack, tcpdump, curl, python3, iputils-ping.
- Internet access for the initial package installation if tools are missing.
- Run the scripts in the same VM and in order. Do not reboot or reset between steps.
- The lab uses the namespace names h1, h2, r1 and ext. If existing names belong to other projects, stop and do not reset them.

Optional initial installation:

```bash
sudo apt update
sudo apt install -y iproute2 nftables conntrack tcpdump curl python3 iputils-ping git
```

## Run each requirement

Open a terminal inside the Ubuntu VM and change into this folder.

### 1. Build the LAN

```bash
sudo bash 01-build-network.sh
```

Two LAN hosts and the WAN server are connected to the router. The script tests Host 1 to Host 2 and Router to external host connectivity.

### 2. Configure masquerading

```bash
sudo bash 02-configure-nat.sh
```

Before NAT, Host 1 cannot receive a response from the external server because the external namespace lacks a return route to the private LAN. After NAT, both hosts should get HTTP 200.

### 3. Compare packets and inspect conntrack

```bash
sudo bash 03-capture-packets.sh
```

Both hosts use the same dynamically chosen source port. Captures on the LAN and WAN interfaces show different source addresses and distinct WAN source ports. The script also displays the connection tracking entries.

### 4. Test inbound connectivity using DNAT

```bash
sudo bash 04-test-dnat.sh
```

Before port forwarding, inbound access fails. With DNAT, external access to 198.51.100.1:8080 is forwarded to 192.168.10.2:8080 and returns HTTP 200.

## Run the entire experiment

On a clean lab setup:

```bash
sudo bash run-all.sh
```

Each requirement is executed in sequence. The script stops on the first failure.

## Reset the experiment

```bash
sudo bash reset.sh
```

Confirm the prompt only if the listed namespaces belong to this lab. After resetting, repeat the four steps or run run-all.sh again.

## GitHub

Create a repository named NAT-Experiment and upload these seven files to its root. From the Ubuntu VM, replace YOUR_USERNAME with your GitHub account name:

```bash
git clone https://github.com/YOUR_USERNAME/NAT-Experiment.git
cd NAT-Experiment
sudo bash 01-build-network.sh
```

Run the remaining scripts as above. To fetch changes after editing files on GitHub:

```bash
git pull
```

## Troubleshooting

- "Namespace already exists": reset only if those namespaces are from this lab.
- "Operation not permitted": run using sudo and make sure the Ubuntu environment supports network namespaces. A normal Ubuntu VM is recommended.
- If installation fails, check the VM's Internet connection.
- The scripts keep capture and server logs under /run/nat-lab-demo. Use sudo to read them.
- If a step fails, read its error and logs instead of treating it as a successful demonstration.
- If you rerun step 2, the lab router's NAT table is rebuilt, including removal of any earlier DNAT rule. Run step 4 again afterwards.
- Use Bash explicitly to avoid Windows executable-bit issues when transferring files. Preserve LF line endings.

## Suggested demonstration

Run step 1, show the two successful ping tests, run step 2 to show before/after HTTP access, run step 3 to show LAN/WAN translation and conntrack, then run step 4 to demonstrate inbound port forwarding.
