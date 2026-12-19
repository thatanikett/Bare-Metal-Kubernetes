# Architecture

This project runs a virtualized, single-control-plane Kubernetes `1.34.0` cluster on a single Arch Linux host to replicate bare-metal provisioning from first principles.

## Layers

1. **Hypervisor layer (Host — Arch Linux)**
   - KVM, QEMU, and libvirt (`qemu:///system`) manage four virtual machines backed by QCOW2 overlays on top of an Ubuntu 24.04 LTS cloud image.
   - `cloud-init` seed ISOs (`cloud-localds`) configure hostnames, `qemu-guest-agent`, and SSH key-only authentication on first boot.
2. **Admin layer (`jumpbox`)**
   - Hosts provisioning scripts, downloaded binaries, Root CA private key, generated certificates, and kubeconfigs.
   - Executes SSH/SCP and `kubectl` operations against cluster nodes over the `kthw` virtual network.
3. **Control-plane layer (`control-0`)**
   - Runs `etcd`, `kube-apiserver`, `kube-controller-manager`, and `kube-scheduler` as `systemd` services.
   - Does not run `kubelet`, `containerd`, or user workloads.
4. **Worker layer (`worker-0`, `worker-1`)**
   - Runs `containerd` (with `runc` and `SystemdCgroup = true`), CNI plugins (`bridge`, `loopback`, `host-local`), `kubelet`, and `kube-proxy` as `systemd` services.

## Topology Diagram

```mermaid
flowchart TB
    subgraph Host["Arch Linux Host"]
        WiFi["Host Network / Wi-Fi"]
        Libvirt["libvirt NAT: kthw (virbr-kthw | 10.200.0.0/24)"]
    end

    WiFi --> Libvirt

    subgraph Admin["Provisioning Node"]
        Jump["jumpbox (PKI, binaries, kubectl, SSH)"]
    end

    subgraph CP["control-0 (10.200.0.156)"]
        ETCD["etcd (127.0.0.1:2379)"]
        API["kube-apiserver (:6443)"]
        CM["kube-controller-manager"]
        SCH["kube-scheduler"]
        ETCD <--> API
        CM --> API
        SCH --> API
    end

    subgraph W0["worker-0 (10.200.0.181)"]
        K0["kubelet :10250"]
        KP0["kube-proxy (iptables)"]
        C0["containerd + runc"]
        CNI0["cni0 (10.244.1.0/24)"]
        K0 --> C0
        C0 --> CNI0
    end

    subgraph W1["worker-1 (10.200.0.185)"]
        K1["kubelet :10250"]
        KP1["kube-proxy (iptables)"]
        C1["containerd + runc"]
        CNI1["cni0 (10.244.2.0/24)"]
        K1 --> C1
        C1 --> CNI1
    end

    Libvirt --- Jump
    Libvirt --- CP
    Libvirt --- W0
    Libvirt --- W1

    Jump -- "HTTPS mTLS / kubectl" --> API
    K0 -- "HTTPS mTLS" --> API
    K1 -- "HTTPS mTLS" --> API
    KP0 -- "HTTPS mTLS" --> API
    KP1 -- "HTTPS mTLS" --> API
    CNI0 <-->|"static ip route"| CNI1
```

## Compute Allocation

Defined in [vms.yaml](../infrastructure/libvirt/inventory/vms.yaml):

| VM | Role | vCPUs | Memory (MiB) | Disk (QCOW2 Overlay) |
| --- | --- | --- | --- | --- |
| `jumpbox` | `admin` | 2 | 1024 | 10G |
| `control-0` | `control-plane` | 2 | 2048 | 20G |
| `worker-0` | `worker` | 2 | 2048 | 20G |
| `worker-1` | `worker` | 2 | 2048 | 20G |
| **Total** | | **8** | **7168** | **70G (sparse)** |

## Security & Trust Boundaries

| Boundary | Mechanism | Current State |
| --- | --- | --- |
| Host -> VMs SSH | OpenSSH (`PermitRootLogin prohibit-password`, `PasswordAuthentication no`) | Enforced via `cloud-init` |
| API Server TLS & clients | 4096-bit RSA Root CA (`ca.crt`), per-component/worker x509 certs with SANs | Enabled (`generate-certificates.sh`) |
| API Authorization | `--authorization-mode=Node,RBAC` + `system:kube-apiserver-to-kubelet` binding | Enabled |
| Admission Control | `NamespaceLifecycle,NodeRestriction,LimitRanger,ServiceAccount,DefaultStorageClass,ResourceQuota` | Enabled |
| Kubelet API (`:10250`) | `anonymous.enabled: false`, `webhook` + `x509` authn, `Webhook` authz | Enabled |
| Secrets at Rest | `EncryptionConfiguration` (`aescbc` + `identity` fallback) | Enabled |
| `kube-apiserver` <-> `etcd` | Loopback HTTP (`http://127.0.0.1:2379`) | Unencrypted loopback only (single-node) |

## Control-Plane Separation

`control-0` runs no container runtime and no `kubelet`. It does not appear in `kubectl get nodes`; only `worker-0` and `worker-1` register as schedulable nodes. This reduces attack surface and keeps control-plane resource usage isolated from workloads.

## Future Improvements

- Migrate `etcd` to mTLS and expand to a 3-node HA control plane behind a load balancer.
- Generate OpenSSL SAN sections dynamically from `kubernetes/cluster-inventory.yaml`.
- Automate artifact distribution and service installation under `automation/` (e.g., Ansible).
- Add CoreDNS manifests for in-cluster service discovery.
