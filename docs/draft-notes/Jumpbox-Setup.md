---
aliases:
  - Jumpbox VM Setup
date: "2026-07-11"
---

# Jumpbox VM Setup

> **The goal is simply:**
> "I want the jumpbox to be able to execute commands on every machine without typing a password."

```Diagram Three layers of the Project

                    Your Laptop (Host)
           Arch Linux + libvirt + cloud-init
                    │
          creates all the VMs
                    │
     ┌──────────────┴──────────────┐
     │                             │
 Jumpbox                      Kubernetes Cluster
(admin machine)         ┌──────────────────────────┐
                        │                          │
                   control-0                 worker-0
                   (control plane)          (worker)
                                             worker-1
```



## in jumpbox

export TERM=xterm-256color


```bash
{
  apt-get update
  apt-get -y install wget curl vim gettext-base openssl git

  wget -O /usr/local/bin/yq https://github.com/mikefarah/yq/releases/latest/download/yq_linux_amd64

  chmod +x /usr/local/bin/yq
}
```

./sync-hostnames.sh
./download-binaries.sh

{
sudo install -m 755 \
~/Bare-Metal-Kubernetes/kubernetes/binaries/client/kubectl \
/usr/local/bin/kubectl

sudo install -m 755 \
~/Bare-Metal-Kubernetes/kubernetes/binaries/client/etcdctl \
/usr/local/bin/etcdctl
}
.

.

.

.

./generate-certificates.sh
./generate-kubeconfigs

go to --> [[jumpbox-s2]]

**Distribute worker certificates**
{
CERT_DIR=~/Bare-Metal-Kubernetes/kubernetes/certificates/generated

for worker in worker-0 worker-1; do

    ssh root@${worker} "mkdir -p /var/lib/kubelet"

    scp \
        "${CERT_DIR}/ca.crt" \
        root@${worker}:/var/lib/kubelet/

    scp \
        "${CERT_DIR}/${worker}.crt" \
        root@${worker}:/var/lib/kubelet/kubelet.crt

    scp \
        "${CERT_DIR}/${worker}.key" \
        root@${worker}:/var/lib/kubelet/kubelet.key

done
}

{
CERT_DIR=~/Bare-Metal-Kubernetes/kubernetes/certificates/generated

scp \
"${CERT_DIR}/ca.crt" \
    "${CERT_DIR}/ca.key" \
"${CERT_DIR}/kube-api-server.crt" \
    "${CERT_DIR}/kube-api-server.key" \
"${CERT_DIR}/service-accounts.crt" \
    "${CERT_DIR}/service-accounts.key" \
root@control-0:~/
}

**Then distribute kubeconfigs**
{
CONFIG_DIR=~/Bare-Metal-Kubernetes/kubernetes/configs/generated

for worker in worker-0 worker-1; do

    ssh root@${worker} "mkdir -p /var/lib/{kubelet,kube-proxy}"

    scp \
        "${CONFIG_DIR}/${worker}.kubeconfig" \
        root@${worker}:/var/lib/kubelet/kubeconfig

    scp \
        "${CONFIG_DIR}/kube-proxy.kubeconfig" \
        root@${worker}:/var/lib/kube-proxy/kubeconfig

done
}

{
CONFIG_DIR=~/Bare-Metal-Kubernetes/kubernetes/configs/generated

scp \
"${CONFIG_DIR}/admin.kubeconfig" \
    "${CONFIG_DIR}/kube-controller-manager.kubeconfig" \
"${CONFIG_DIR}/kube-scheduler.kubeconfig" \
root@control-0:~/
}

**Generate the encryption key**

{
envsubst < ~/Bare-Metal-Kubernetes/kubernetes/configs/templates/encryption-config.yaml > ~/Bare-Metal-Kubernetes/kubernetes/configs/generated/encryption-config.yaml
}

```bash
{
scp ~/Bare-Metal-Kubernetes/kubernetes/configs/generated/encryption-config.yaml \
  root@control-0:~/
}
```

OR

```bash
{
for HOST in control-0; do
    scp ~/Bare-Metal-Kubernetes/kubernetes/configs/generated/encryption-config.yaml \
  root@$HOST:~/
done
}
```

**Bootstrapping etcd**

```bash
scp \
    ~/Bare-Metal-Kubernetes/kubernetes/binaries/controller/etcd \
    ~/Bare-Metal-Kubernetes/kubernetes/binaries/client/etcdctl \
    ~/Bare-Metal-Kubernetes/kubernetes/systemd/templates/etcd.service \
    root@control-0:~/
```
