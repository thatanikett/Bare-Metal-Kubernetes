# Troubleshooting

Documented configuration issues, tool incompatibilities, and verification checks identified while building and auditing this repository.

## 1. `yq` Dialect Mismatch (`kislyuk/yq` vs `mikefarah/yq`)

- **Symptoms**: Scripts emit quoted strings such as `"1.34.0"` or `"worker-0"`, or `if ! yq ".vms.\"${VM}\"" ...` succeeds even when `<vm-name>` does not exist.
- **Cause**: Arch Linux packages `python-yq` (`kislyuk/yq`, a `jq` wrapper), which outputs JSON-quoted strings unless `-r` is passed and returns `null` with exit code `0` for missing keys. Ubuntu jumpboxes typically install `mikefarah/yq` v4.
- **Resolution**: Standardize on `yq -r` across all scripts (supported by both implementations) and compare missing-key checks explicitly against `"null"`.

## 2. `kube-apiserver` Service CIDR Mismatch

- **Symptoms**: Services receive ClusterIPs from `10.0.0.0/24` instead of `10.32.0.0/24`, mismatching `kube-controller-manager` and the `kube-api-server` certificate SAN (`10.32.0.1`).
- **Cause**: `kubernetes/systemd/kube-apiserver.service` previously specified `--service-cluster-ip-range=10.0.0.0/24`.
- **Resolution**: Updated to `--service-cluster-ip-range=10.32.0.0/24` to match `kubernetes/cluster-inventory.yaml`, `kube-controller-manager.service`, and `ca.conf.tpl`.

## 3. `kube-api-server` Certificate DNS SAN Typo

- **Symptoms**: In-cluster TLS verification against `kubernetes.default.svc.cluster.local` fails hostname validation.
- **Cause**: `DNS.4` in `kubernetes/certificates/templates/ca.conf.tpl` omitted `.default.` (`kubernetes.svc.cluster.local`).
- **Resolution**: Corrected to `kubernetes.default.svc.cluster.local`. Also replaced hardcoded `IP.1 = 10.32.0.1` with `${SERVICE_CLUSTER_IP}` derived from `serviceCIDR`.

## 4. `systemd` Quoting on `--runtime-config`

- **Symptoms**: `kube-apiserver` can reject `--runtime-config='api/all=true'` because `systemd` does not strip single quotes that appear mid-argument (after `=`).
- **Resolution**: Changed to `--runtime-config=api/all=true` in `kubernetes/systemd/kube-apiserver.service`.

## 5. `download-binaries.sh` Architecture Detection on Arch Linux

- **Symptoms**: `dpkg --print-architecture` fails if run on a non-Debian host.
- **Resolution**: Replaced with `uname -m` mapping (`x86_64|amd64` -> `amd64`, `aarch64|arm64` -> `arm64`).

## 6. `containerd` Config Schema v2 Warning on v2.1.4

- **Symptoms**: `containerd` logs a warning that configuration was migrated from `version = 2` (`io.containerd.grpc.v1.cri`).
- **Cause**: `containerd` `2.x` introduced config `version = 3` (`io.containerd.cri.v1.runtime`).
- **Resolution**: `version = 2` continues to work via automatic migration in `2.1.4`. To eliminate the warning on a running worker, run `containerd config migrate > /etc/containerd/config.toml` and verify `SystemdCgroup = true` and CNI paths are preserved.

## 7. OpenSSL `-section` Requirement

- **Symptoms**: `generate-certificates.sh` fails with `unknown option -section`.
- **Cause**: `openssl req -section` requires OpenSSL 3.x.
- **Resolution**: Run certificate generation on Ubuntu 24.04 (`jumpbox`), which ships OpenSSL 3.x.

## 8. Common Runtime Checks

| Area | Command |
| --- | --- |
| VM state & DHCP leases | `./infrastructure/libvirt/scripts/list-vms.sh` |
| Service status | `systemctl status etcd kube-apiserver kube-controller-manager kube-scheduler` |
| Service logs | `journalctl -u kube-apiserver -n 100 --no-pager` |
| Worker runtime & kubelet | `systemctl status containerd kubelet kube-proxy` |
| Pod routes | `systemctl status pod-routes && ip route` |
| Secret encryption in etcd | `etcdctl get /registry/secrets/default/bare-metal-kubernetes \| hexdump -C` |

## Unarchived Host Incidents

The original notes in `docs/draft-notes/Bare-metal-VMs.md` reference two local Obsidian incident notes not stored in this repository (`two-separate-libvirt-instances`, `consolelogin-vs-sshlogin`) and a pending investigation into libvirt `nftables` vs Docker `iptables` rules.
