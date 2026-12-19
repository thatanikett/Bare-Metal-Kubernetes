---
aliases: []
date: "2026-07-12"
---

## Verify connectivity

Run on the **jumpbox**.

Instead of:

```bash
curl --cacert ca.crt \
  https://server.kubernetes.local:6443/version
```

Use:

```bash
curl --cacert kubernetes/certificates/generated/ca.crt \
  https://api.kubernetes.local:6443/version
```

You should get something like:

```json
{
  "major": "1",
  "minor": "34",
  ...
}
```

---

## Configure kubectl

Since your certificates and kubeconfigs are already under `kubernetes/`, use them directly:

```bash
{
kubectl config set-cluster bare-metal-kubernetes \
  --certificate-authority=kubernetes/certificates/generated/ca.crt \
  --embed-certs=true \
  --server=https://api.kubernetes.local:6443

kubectl config set-credentials admin \
  --client-certificate=kubernetes/certificates/generated/admin.crt \
  --client-key=kubernetes/certificates/generated/admin.key \
  --embed-certs=true

kubectl config set-context bare-metal-kubernetes \
  --cluster=bare-metal-kubernetes \
  --user=admin

kubectl config use-context bare-metal-kubernetes
}
```

I also added `--embed-certs=true` for the admin credentials. This embeds the client certificate and key into `~/.kube/config`, making it self-contained. You can later move or remove the files under `kubernetes/certificates/generated/` without breaking your local `kubectl` configuration.

---

## Verification

Check the client and server versions:

```bash
kubectl version
```

Expected output:

```text
Client Version: v1.34.x
Server Version: v1.34.x
```

---

List the nodes:

```bash
kubectl get nodes
```

Expected:

```text
NAME        STATUS   ROLES           AGE     VERSION
worker-0    Ready    <none>          ...
worker-1    Ready    <none>          ...
```

control-0
├── etcd
├── kube-apiserver
├── kube-controller-manager
└── kube-scheduler

This version keeps the control plane separate and only bootstraps worker kubelets.

So what is the benefit?

Quite a few, actually.

1. Strong isolation
2. Smaller attack surface
