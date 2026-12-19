# Bare-Metal Kubernetes

Provisioning a Kubernetes v1.34.0 cluster from first principles on self-managed KVM/QEMU/libvirt VMs, following [Kubernetes the Hard Way](https://github.com/kelseyhightower/kubernetes-the-hard-way) without `kubeadm`, managed control planes, or overlay CNI plugins.

> Note: This lab runs virtualized on a single Arch Linux host using KVM/QEMU/libvirt to simulate bare-metal infrastructure. It separates VM lifecycle automation (`infrastructure/libvirt/`) from manual, script-assisted Kubernetes control-plane and worker bootstrapping (`kubernetes/`).

## Architecture

```mermaid
flowchart TB
    Host["Arch Linux Host (KVM / QEMU / libvirt)"]
    Net["libvirt NAT Network: kthw (virbr-kthw, 10.200.0.0/24)"]
    Jump["jumpbox (admin) - 2 vCPU / 1024 MiB / 10G"]
    Ctrl["control-0 (10.200.0.156) - etcd, apiserver, controller-manager, scheduler"]
    W0["worker-0 (10.200.0.181) - Pod CIDR 10.244.1.0/24 - containerd, kubelet, kube-proxy"]
    W1["worker-1 (10.200.0.185) - Pod CIDR 10.244.2.0/24 - containerd, kubelet, kube-proxy"]

    Host --> Net
    Net --> Jump
    Net --> Ctrl
    Net --> W0
    Net --> W1
    Jump -- "SSH + kubectl (api.kubernetes.local:6443)" --> Ctrl
    Jump -- "SSH / SCP" --> W0
    Jump -- "SSH / SCP" --> W1
    W0 <-->|"Static pod routes (ip route replace)"| W1
```

Detailed diagrams and trust boundaries: [docs/architecture.md](docs/architecture.md).

## Component Versions

Pinned in [kubernetes/versions.yaml](kubernetes/versions.yaml):

| Component | Version | Role |
| --- | --- | --- |
| Kubernetes | `1.34.0` | `kube-apiserver`, `kube-controller-manager`, `kube-scheduler`, `kubelet`, `kube-proxy`, `kubectl` |
| etcd | `3.6.0` | Cluster key-value store |
| containerd | `2.1.4` | CRI container runtime |
| runc | `1.3.2` | OCI container runtime |
| CNI plugins | `1.8.0` | `bridge`, `loopback`, `host-local` networking plugins |
| crictl | `1.34.0` | CRI debugging CLI |
| Guest OS | Ubuntu 24.04 LTS | Cloud image (`noble-server-cloudimg-amd64.img`) |
| Host OS | Arch Linux | KVM/QEMU/libvirt hypervisor |

## Cluster Topology

Defined in [infrastructure/libvirt/inventory/vms.yaml](infrastructure/libvirt/inventory/vms.yaml) and [kubernetes/cluster-inventory.yaml](kubernetes/cluster-inventory.yaml):

| Node | Role | vCPUs | RAM (MiB) | Disk | Example IP | Pod CIDR |
| --- | --- | --- | --- | --- | --- | --- |
| `jumpbox` | `admin` | 2 | 1024 | 10G | DHCP | — |
| `control-0` | `control-plane` | 2 | 2048 | 20G | `10.200.0.156` | — |
| `worker-0` | `worker` | 2 | 2048 | 20G | `10.200.0.181` | `10.244.1.0/24` |
| `worker-1` | `worker` | 2 | 2048 | 20G | `10.200.0.185` | `10.244.2.0/24` |

- Virtual network: `kthw` (`virbr-kthw`), `10.200.0.0/24`, gateway `10.200.0.1`, DHCP `10.200.0.100–200`
- Service CIDR: `10.32.0.0/24` (API ClusterIP `10.32.0.1`)
- Cluster Pod CIDR: `10.244.0.0/16`
- API endpoint: `https://api.kubernetes.local:6443`

## What Is Implemented

- **Inventory-driven VM provisioning (`infrastructure/libvirt/`)**: `create-vm.sh`, `destroy-vm.sh`, `rebuild-vm.sh`, `list-vms.sh`, and `generate-cloud-init.sh` using QCOW2 backing-file overlays, `cloud-localds` seed ISOs, SSH key-only access, and `qemu-guest-agent`.
- **Dedicated libvirt NAT network**: [infrastructure/libvirt/network/kthw.xml](infrastructure/libvirt/network/kthw.xml) isolating cluster traffic on `virbr-kthw`.
- **Idempotent binary management**: [kubernetes/scripts/download-binaries.sh](kubernetes/scripts/download-binaries.sh) downloads version-pinned `amd64`/`arm64` artifacts split by `client`, `controller`, `worker`, and `cni`.
- **PKI and kubeconfig automation**: [kubernetes/scripts/generate-certificates.sh](kubernetes/scripts/generate-certificates.sh) generates a 4096-bit RSA Root CA and signed component/node certificates from [ca.conf.tpl](kubernetes/certificates/templates/ca.conf.tpl); [kubernetes/scripts/generate-kubeconfig.sh](kubernetes/scripts/generate-kubeconfig.sh) emits self-contained kubeconfigs with embedded certs.
- **Hostname and `/etc/hosts` sync**: [kubernetes/scripts/sync-hostnames.sh](kubernetes/scripts/sync-hostnames.sh) manages node FQDNs and idempotent `/etc/hosts` blocks across the jumpbox and cluster nodes.
- **Overlay-free pod routing**: [kubernetes/scripts/generate-pod-routes.sh](kubernetes/scripts/generate-pod-routes.sh) generates per-node `systemd` oneshot units configuring static routes via `ip route replace`.
- **Hardened baseline configs**: Secrets encryption at rest (`aescbc`), `Node,RBAC` authorization, `SystemdCgroup = true`, webhook kubelet authentication/authorization, anonymous kubelet access disabled, and `kube-apiserver-to-kubelet` RBAC manifest.
- **Smoke-test procedure**: End-to-end verification of etcd secret encryption, nginx deployment, `kubectl port-forward`, `logs`, `exec`, and `NodePort` reachability in [docs/setup-guide.md](docs/setup-guide.md).

## Repository Layout

```text
.
├── infrastructure/
│   ├── libvirt/
│   │   ├── cloud-init/templates/   # user-data, meta-data, network-config templates
│   │   ├── inventory/vms.yaml      # VM compute sizing source of truth
│   │   ├── network/kthw.xml        # libvirt NAT network definition
│   │   └── scripts/                # VM create, destroy, rebuild, list, cloud-init scripts
│   └── ssh/                        # (gitignored) cluster SSH keypair
├── kubernetes/
│   ├── certificates/templates/     # OpenSSL CA & SAN template (ca.conf.tpl)
│   ├── configs/templates/          # CNI, containerd, encryption, kubelet, kube-proxy, scheduler configs
│   ├── manifests/rbac/             # kube-apiserver -> kubelet ClusterRole & binding
│   ├── scripts/                    # Binary download, host sync, PKI, kubeconfig, pod route scripts
│   ├── systemd/                    # Unit files for etcd, containerd, and Kubernetes components
│   ├── cluster-inventory.yaml      # Cluster domain, CIDRs, API endpoint, node IPs
│   └── versions.yaml               # Pinned component versions
└── docs/
    ├── architecture.md             # Topology, layers, and trust boundaries
    ├── networking.md               # NAT, CIDRs, CNI bridge, and static pod routing
    ├── setup-guide.md              # End-to-end provisioning and smoke-test runbook
    ├── troubleshooting.md          # Evidence-based issues and fixes
    └── draft-notes/                # Original working notes from the learning process
```

## Quick Start

1. Define and start the `kthw` libvirt network from `infrastructure/libvirt/network/kthw.xml`.
2. Download the Ubuntu 24.04 cloud image to `/var/lib/libvirt/images/kthw/noble-server-cloudimg-amd64.img` and generate `infrastructure/ssh/cluster{,.pub}`.
3. Create the VMs with `./infrastructure/libvirt/scripts/create-vm.sh <vm-name>` and record DHCP IPs via `./infrastructure/libvirt/scripts/list-vms.sh`.
4. Update node IPs in `kubernetes/cluster-inventory.yaml` and systemd flags in `kubernetes/systemd/` (`etcd.service`, `kube-apiserver.service`).
5. On `jumpbox`, run `sync-hostnames.sh`, `download-binaries.sh`, `generate-certificates.sh`, `generate-kubeconfig.sh`, and `generate-pod-routes.sh`.
6. Distribute binaries, certs, kubeconfigs, encryption config, and systemd units to `control-0`, `worker-0`, and `worker-1`, apply RBAC, and run smoke tests.

Full copy-paste commands: [docs/setup-guide.md](docs/setup-guide.md).

## Prerequisites

- **Host**: Linux with KVM (`qemu-system-x86_64`), `libvirt`, `virt-install`, `qemu-img`, `cloud-localds`, `yq`, SSH client.
- **Jumpbox**: `wget`, `curl`, `gettext-base` (`envsubst`), `openssl` (3.x, required for `-section`), `git`, `yq` (both `kislyuk/yq` and `mikefarah/yq` v4 work with `-r`).
- **Workers**: `socat`, `conntrack`, `ipset`, `kmod`.
- **Resources**: ~7 GiB RAM, 8 vCPUs, and ~70G sparse disk capacity on the host.

## Design Decisions and Trade-offs

| Decision | Reason | Trade-off |
| --- | --- | --- |
| QCOW2 backing-file overlays | Fast VM creation and rebuilds with low disk footprint | Tied to one base image file on the host |
| Libvirt NAT (`virbr-kthw`) | Works over host Wi-Fi without LAN/router changes | VMs are isolated from other LAN devices |
| Manual binaries + `systemd` | Exposes every flag, cert, kubeconfig, and unit dependency | Higher operational overhead than `kubeadm` |
| Static `ip route` pod routing | Makes cross-node L3 routing explicit with zero overlay encapsulation | Does not scale dynamically; no NetworkPolicy enforcement |
| Separate `jumpbox` VM | Isolates provisioning tools and credentials from host OS and nodes | Extra 1024 MiB RAM overhead |

## Known Limitations

- Single control-plane node (`control-0`) — no HA control plane or API load balancer.
- `etcd` listens on loopback HTTP (`127.0.0.1:2379` / `2380`) without mTLS.
- `kubernetes/certificates/templates/ca.conf.tpl` hardcodes `worker-0`/`worker-1` sections rather than generating them dynamically from `cluster-inventory.yaml`.
- `containerd-config.toml` uses schema `version = 2`; containerd `2.1.4` auto-migrates it with a startup warning (native `version = 3` migration is pending).
- No CoreDNS, Ingress controller, or persistent storage provisioner manifests are included.
- Host-side `infrastructure/libvirt/scripts/create-vm.sh` and `generate-cloud-init.sh` assume `BASE_IMAGE`, `LIBVIRT_STORAGE`, `NETWORK`, and the admin username `aniket` in `user-data.tpl`.
- Unimplemented `automation/` directory — distribution and remote service installation are documented shell steps rather than Ansible playbooks or Terraform modules.

## Documentation

- [docs/architecture.md](docs/architecture.md) — host, network, control-plane, and security architecture
- [docs/networking.md](docs/networking.md) — addressing plan, CNI bridge, static routes, and DNS/hosts resolution
- [docs/setup-guide.md](docs/setup-guide.md) — complete provisioning, bootstrap, and smoke-test guide
- [docs/troubleshooting.md](docs/troubleshooting.md) — concrete bugs, incompatibilities, and diagnostics

## Acknowledgments

Based on Kelsey Hightower's [Kubernetes the Hard Way](https://github.com/kelseyhightower/kubernetes-the-hard-way), adapted from remote cloud/virtual machines to a local Arch Linux KVM/QEMU/libvirt stack and Kubernetes `1.34.0`.
