---
aliases: []
date: "2026-07-11"
---

> Run all commands from the repository root (`~/Bare-Metal-Kubernetes`).


```bash
{
export CERT_DIR=kubernetes/certificates/generated
export CONFIG_DIR=kubernetes/configs/generated
}
```

Then your commands become much shorter.

### Worker certificates

```bash
{
for worker in worker-0 worker-1; do
    ssh root@$worker "mkdir -p /var/lib/kubelet"

    scp "$CERT_DIR/ca.crt" \
        root@$worker:/var/lib/kubelet/

    scp "$CERT_DIR/$worker.crt" \
        root@$worker:/var/lib/kubelet/kubelet.crt

    scp "$CERT_DIR/$worker.key" \
        root@$worker:/var/lib/kubelet/kubelet.key
done
}
```

### Controller certificates

```bash
{
for HOST in control-0; do
    scp \
        "$CERT_DIR/ca.crt" \
        "$CERT_DIR/ca.key" \
        "$CERT_DIR/kube-api-server.crt" \
        "$CERT_DIR/kube-api-server.key" \
        "$CERT_DIR/service-accounts.crt" \
        "$CERT_DIR/service-accounts.key" \
        root@$HOST:~/
done
}
```

---

### Worker kubeconfigs

```bash
{
for worker in worker-0 worker-1; do
    ssh root@$worker "mkdir -p /var/lib/{kubelet,kube-proxy}"

    scp "$CONFIG_DIR/$worker.kubeconfig" \
        root@$worker:/var/lib/kubelet/kubeconfig

    scp "$CONFIG_DIR/kube-proxy.kubeconfig" \
        root@$worker:/var/lib/kube-proxy/kubeconfig
done
}
```

### Controller kubeconfigs

```bash
{
for HOST in control-0; do
    scp \
        "$CONFIG_DIR/admin.kubeconfig" \
        "$CONFIG_DIR/kube-controller-manager.kubeconfig" \
        "$CONFIG_DIR/kube-scheduler.kubeconfig" \
        root@$HOST:~/
done
}
```

---

### Encryption config

```bash
export ENCRYPTION_KEY=$(head -c 32 /dev/urandom | base64)
```

```bash
{
envsubst \
    < kubernetes/configs/templates/encryption-config.yaml \
    > "$CONFIG_DIR/encryption-config.yaml"
}
```

```bash
{
for HOST in control-0; do
    scp \
        "$CONFIG_DIR/encryption-config.yaml" \
        root@$HOST:~/
done
}
```

---

### etcd bootstrap

```bash
{
for HOST in control-0; do
    scp \
        kubernetes/binaries/controller/etcd \
        kubernetes/binaries/client/etcdctl \
        kubernetes/systemd/etcd.service \
        root@$HOST:~/
done
}
```

- `CERT_DIR` → all certificates
- `CONFIG_DIR` → generated kubeconfigs and encryption config
- `PROJECT_DIR` → project root (binaries, templates, systemd files)
