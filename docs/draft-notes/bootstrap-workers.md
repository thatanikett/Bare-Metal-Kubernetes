---
aliases: []
date: "2026-07-12"
---
## Prerequisites (run on jumpbox from repo root folder)
Generate worker-specific configs

```bash
{
  for HOST in $(yq '.nodes[] | select(.role == "worker") | .hostname' kubernetes/cluster-inventory.yaml); do
    SUBNET=$(yq ".nodes[] | select(.hostname == \"$HOST\") | .podCIDR" kubernetes/cluster-inventory.yaml)

    sed "s|SUBNET|$SUBNET|g" \
        kubernetes/configs/templates/10-bridge.conf \
        > 10-bridge.conf

    sed "s|SUBNET|$SUBNET|g" \
        kubernetes/configs/templates/kubelet-config.yaml \
        > kubelet-config.yaml

    scp \
        10-bridge.conf \
        kubelet-config.yaml \
        root@"$HOST":~/
done
}
```


## Copy binaries

This becomes

```bash
{
for HOST in worker-0 worker-1; do
scp \
    kubernetes/binaries/worker/* \
    kubernetes/binaries/client/kubectl \
    kubernetes/configs/templates/99-loopback.conf \
    kubernetes/configs/templates/containerd-config.toml \
    kubernetes/configs/templates/kube-proxy-config.yaml \
    kubernetes/systemd/containerd.service \
    kubernetes/systemd/kubelet.service \
    kubernetes/systemd/kube-proxy.service \
    root@$HOST:~/
done
}
```

---

## Copy CNI plugins

```bash
{
for HOST in worker-0 worker-1; do
    ssh root@$HOST mkdir -p ~/cni-plugins

    scp \
        kubernetes/binaries/cni/* \
        root@$HOST:~/cni-plugins/
done
}
```

Notice the added `mkdir`. Otherwise `scp` may fail if the directory doesn't exist.

---

## SSH

```bash
ssh root@worker-0
```

Everything below is executed on **one worker**.

Repeat on `worker-1`.

---

## Install packages

```bash
{
apt update

apt install -y \
    socat \
    conntrack \
    ipset \
    kmod
}
```

---

## Swap

```bash
swapon --show
```

If needed

```bash
swapoff -a
```

Ubuntu Cloud Images already have swap disabled, so this is mostly a verification step.

---

## Directories

```bash
{
  mkdir -p \
    /etc/cni/net.d \
    /opt/cni/bin \
    /etc/containerd \
    /var/lib/kubelet \
    /var/lib/kube-proxy \
    /var/lib/kubernetes \
    /var/run/kubernetes
}
```

I moved `/etc/containerd` here since you're creating it later anyway.

---

## Install binaries

```bash
{
mv \
    crictl \
    kube-proxy \
    kubelet \
    runc \
    /usr/local/bin/

mv \
    containerd \
    containerd-shim-runc-v2 \
    containerd-stress \
    /bin/

mv \
    cni-plugins/* \
    /opt/cni/bin/
}
```

---

## Configure CNI

```bash
{
mv \
    10-bridge.conf \
    99-loopback.conf \
    /etc/cni/net.d/
}
```

---

## Enable bridge networking

```bash
{
  modprobe br_netfilter

  echo br_netfilter \
  > /etc/modules-load.d/br_netfilter.conf
}
```

Notice I changed the filename.

Creating

```text
/etc/modules-load.d/br_netfilter.conf
```

is cleaner than appending into a generic `modules.conf`.

---

Then

```bash
%% {
  cat <<EOF >/etc/sysctl.d/kubernetes.conf
  net.bridge.bridge-nf-call-iptables = 1
  net.bridge.bridge-nf-call-ip6tables = 1
  EOF

  sysctl --system
} %%



# or

{
  echo "net.bridge.bridge-nf-call-iptables = 1" \
    >> /etc/sysctl.d/kubernetes.conf
  echo "net.bridge.bridge-nf-call-ip6tables = 1" \
    >> /etc/sysctl.d/kubernetes.conf
  sysctl -p /etc/sysctl.d/kubernetes.conf
}
```

I prefer `sysctl --system` over `sysctl -p` because it reloads all sysctl configs consistently.

---

## Configure containerd

```bash
{
mv \
    containerd-config.toml \
    /etc/containerd/config.toml

mv \
    containerd.service \
    /etc/systemd/system/
}
```

---

## Configure kubelet

```bash
{
mv \
    kubelet-config.yaml \
    /var/lib/kubelet/

mv \
    kubelet.service \
    /etc/systemd/system/
}
```

---

## Configure kube-proxy

```bash
{
mv \
    kube-proxy-config.yaml \
    /var/lib/kube-proxy/

mv \
    kube-proxy.service \
    /etc/systemd/system/
}
```

---

## Start services

```bash
{
systemctl daemon-reload

systemctl enable \
    containerd \
    kubelet \
    kube-proxy

systemctl start \
    containerd \
    kubelet \
    kube-proxy
}
```

---

## Verify

```bash
{
  systemctl is-active containerd
  systemctl is-active kubelet
  systemctl is-active kube-proxy
}
```

All should report

```text
active
```

---

Repeat everything on `worker-1`.

---

## Final verification

From **jumpbox**

```bash
{
  ssh root@control-0 \
  "kubectl get nodes \
  --kubeconfig admin.kubeconfig"
}
```

Expected

```text
NAME        STATUS   ROLES           AGE
control-0   Ready    control-plane
worker-0    Ready    <none>
worker-1    Ready    <none>
```


