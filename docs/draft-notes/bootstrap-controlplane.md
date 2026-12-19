---
aliases:
  - Install kube-apiserver.service
date: "2026-07-12"
---

## Prerequisites (Run on the jumpbox)

From your repository root (`Bare-Metal-Kubernetes`):

```bash
{
for HOST in control-0; do
    scp \
        kubernetes/binaries/controller/kube-apiserver \
        kubernetes/binaries/controller/kube-controller-manager \
        kubernetes/binaries/controller/kube-scheduler \
        kubernetes/binaries/client/kubectl \
        kubernetes/systemd/kube-apiserver.service \
        kubernetes/systemd/kube-controller-manager.service \
        kubernetes/systemd/kube-scheduler.service \
        kubernetes/configs/templates/kube-scheduler.yaml \
        root@$HOST:~/
done
}
```

## SSH into a controller

``sh root@control-0``

Everything below is executed on each control-plane node (control-0, control-1, control-2, ...).

Repeat the same steps on every controller after logging into it.

---

## Create configuration directory

```bash
mkdir -p /etc/kubernetes/config
```

## Install Kubernetes binaries

```bash
mv \
    kube-apiserver \
    kube-controller-manager \
    kube-scheduler \
    kubectl \
    /usr/local/bin/
```

## Prepare Kubernetes data directory

```bash
mkdir -p /var/lib/kubernetes
```

## Move certificates

Since you already copied them during the certificate distribution stage:

```bash
mv \
    ca.crt \
    ca.key \
    kube-api-server.crt \
    kube-api-server.key \
    service-accounts.crt \
    service-accounts.key \
    encryption-config.yaml \
    /var/lib/kubernetes/
```

Verify:

```bash
ls -l /var/lib/kubernetes
```

Expected files:

```text

ca.crt
ca.key
kube-api-server.crt
kube-api-server.key
service-accounts.crt
service-accounts.key
encryption-config.yaml
```

---

## Install kube-apiserver.service

```bash
mv kube-apiserver.service \
    /etc/systemd/system/
```

## Configure Controller Manager

Move the kubeconfig:

```bash
mv kube-controller-manager.kubeconfig \
    /var/lib/kubernetes/
```

Install the service:

```bash
mv kube-controller-manager.service \
    /etc/systemd/system/
```

## Configure Scheduler

Move the kubeconfig:

```bash
mv kube-scheduler.kubeconfig \
    /var/lib/kubernetes/
```

Move scheduler configuration:

```bash
mv kube-scheduler.yaml \
    /etc/kubernetes/config/
```

Install scheduler service:

```bash
mv kube-scheduler.service \
    /etc/systemd/system/
```

## Verify everything before starting services

Before starting anything, I'd recommend checking that all expected files are in place.

```bash
ls -R /var/lib/kubernetes
```

You should have something similar to:

```text
ca.crt
ca.key
encryption-config.yaml
kube-api-server.crt
kube-api-server.key
kube-controller-manager.kubeconfig
kube-scheduler.kubeconfig
service-accounts.crt
service-accounts.key
```

Also verify:

```bash
ls /etc/systemd/system | grep kube
```

Expected:

```
kube-apiserver.service
kube-controller-manager.service
kube-scheduler.service
```

## Reload systemd

```bash
systemctl daemon-reload
```

---

## Enable services

```bash
systemctl enable \
    kube-apiserver \
    kube-controller-manager \
    kube-scheduler
```

---

## Start services

```bash
systemctl start \
    kube-apiserver \
    kube-controller-manager \
    kube-scheduler
```

---

## Verify services

Instead of immediately running `kubectl`, verify each service individually.

```bash
{
  systemctl is-active kube-apiserver
  systemctl is-active kube-controller-manager
  systemctl is-active kube-scheduler
}
```

Each should return:

```
active
```

---

## Verify the control plane

Once all three services are active:

```bash
kubectl cluster-info \
    --kubeconfig admin.kubeconfig
```

Expected:

```
Kubernetes control plane is running at https://127.0.0.1:6443
``` 

## RBAC for Kubelet Authorization


From the **jumpbox**:

```bash
kubectl apply \
  -f kubernetes/manifests/rbac/kube-apiserver-to-kubelet.yaml
```

Verify:

```bash
kubectl get clusterrole system:kube-apiserver-to-kubelet
```

and

```bash
kubectl get clusterrolebinding system:kube-apiserver
```

 
