# Networking

Cluster networking uses three layers: a host-managed libvirt NAT network for VM connectivity, a CNI bridge network for per-node pod IPs, and static host routes for cross-node pod traffic. No overlay protocol (VXLAN/Geneve) is used.

## Addressing Plan

| Scope | CIDR / Value | Source |
| --- | --- | --- |
| Libvirt NAT network (`kthw` / `virbr-kthw`) | `10.200.0.0/24` | [kthw.xml](../infrastructure/libvirt/network/kthw.xml) |
| Libvirt gateway (`dnsmasq`) | `10.200.0.1` | `kthw.xml` |
| Libvirt DHCP pool | `10.200.0.100` – `10.200.0.200` | `kthw.xml` |
| Service CIDR | `10.32.0.0/24` | [cluster-inventory.yaml](../kubernetes/cluster-inventory.yaml) |
| `kubernetes` API Service ClusterIP | `10.32.0.1` | Derived from `serviceCIDR` in `generate-certificates.sh` |
| Cluster Pod CIDR | `10.244.0.0/16` | `cluster-inventory.yaml`, `kube-controller-manager.service`, `kube-proxy-config.yaml` |
| `worker-0` Pod CIDR | `10.244.1.0/24` | `cluster-inventory.yaml` (`10-bridge.conf`) |
| `worker-1` Pod CIDR | `10.244.2.0/24` | `cluster-inventory.yaml` (`10-bridge.conf`) |
| NodePort range | `30000-32767` | `kube-apiserver.service` |

## Layer 1: Libvirt NAT (`virbr-kthw`)

- Defined declaratively in [infrastructure/libvirt/network/kthw.xml](../infrastructure/libvirt/network/kthw.xml).
- Uses `<forward mode='nat'/>`, allowing VMs to reach the internet over a host Wi-Fi interface without bridging onto the home LAN.
- Each VM connects via `virtio` NIC `enp1s0` configured with `dhcp4: true` in [network-config.tpl](../infrastructure/libvirt/cloud-init/templates/network-config.tpl).
- Because DHCP leases are not pinned by MAC address in `kthw.xml`, node IPs must be recorded after VM creation and updated in `kubernetes/cluster-inventory.yaml` and `kube-apiserver.service` (`--advertise-address`).

## Layer 2: Pod Network (CNI Bridge)

Each worker runs the standard CNI plugins (`bridge`, `loopback`, `host-local`):

- [10-bridge.conf](../kubernetes/configs/templates/10-bridge.conf): creates Linux bridge `cni0`, assigns a gateway IP (`isGateway: true`), enables SNAT for outbound traffic (`ipMasq: true`), and allocates pod IPs from the worker's `podCIDR` via `host-local` IPAM.
- [99-loopback.conf](../kubernetes/configs/templates/99-loopback.conf): configures pod `lo` interface.
- Kernel requirements on workers: `br_netfilter` module loaded and `net.bridge.bridge-nf-call-iptables = 1`, `net.bridge.bridge-nf-call-ip6tables = 1` applied via `sysctl`.

## Layer 3: Cross-Node Pod Routing

Because pods live in non-overlapping `/24` subnets on each worker, [generate-pod-routes.sh](../kubernetes/scripts/generate-pod-routes.sh) creates a `systemd` `oneshot` unit per node (`<hostname>-pod-routes.service`) that runs `ip route replace`:

- `control-0`: routes `10.244.1.0/24` via `10.200.0.181` and `10.244.2.0/24` via `10.200.0.185`
- `worker-0`: routes `10.244.2.0/24` via `10.200.0.185`
- `worker-1`: routes `10.244.1.0/24` via `10.200.0.181`

Using `RemainAfterExit=yes` and `WantedBy=multi-user.target` persists routes across reboots.

## Service Networking & `kube-proxy`

- `kube-proxy` runs in `iptables` mode ([kube-proxy-config.yaml](../kubernetes/configs/templates/kube-proxy-config.yaml)) with `clusterCIDR: 10.244.0.0/16`.
- `ClusterIP` (`10.32.0.0/24`) and `NodePort` (`30000-32767`) traffic is rewritten by iptables rules programmed by `kube-proxy`.

## Name Resolution

No internal DNS server is deployed for node names. Instead, [sync-hostnames.sh](../kubernetes/scripts/sync-hostnames.sh) writes an idempotent, marker-delimited block into `/etc/hosts` on `jumpbox` and all cluster nodes:

- `api.kubernetes.local` -> `control-0` IP (`10.200.0.156`)
- `<hostname>.kubernetes.local` and `<hostname>` -> each node's IP

## Packet Path: Pod on `worker-0` to Pod on `worker-1`

1. Pod sends packet out `eth0` (veth pair) to `cni0` (`10.244.1.1`) on `worker-0`.
2. `worker-0` routing table matches `10.244.2.0/24 via 10.200.0.185`.
3. Packet traverses `virbr-kthw` on the host directly between `worker-0` and `worker-1` (no NAT or encapsulation).
4. `worker-1` forwards packet into `cni0` (`10.244.2.1`) and across the target pod's veth interface.
