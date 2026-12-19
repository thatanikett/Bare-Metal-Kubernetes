# Setup Guide

End-to-end provisioning and bootstrap guide matching the scripts, inventories, and templates in this repository. All repository-relative commands run from the repo root (`Bare-Metal-Kubernetes/`).

> Run Phase 1 on the **Arch Linux host**. Run Phases 2–7 from **`jumpbox`**, except where explicitly marked for `control-0` or workers.

## Phase 1: Host Preparation & VM Provisioning

### 1.1 Define the libvirt NAT network

```bash
sudo virsh net-define infrastructure/libvirt/network/kthw.xml
sudo virsh net-start kthw
sudo virsh net-autostart kthw
```

Verify:

```bash
sudo virsh net-list --all
```

### 1.2 Prepare base cloud image and SSH keypair

Download the Ubuntu 24.04 cloud image to the path expected by `infrastructure/libvirt/scripts/create-vm.sh`:

```bash
sudo mkdir -p /var/lib/libvirt/images/kthw
sudo curl -L \
  https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img \
  -o /var/lib/libvirt/images/kthw/noble-server-cloudimg-amd64.img
```

Generate the cluster SSH keypair (gitignored under `infrastructure/ssh/`):

```bash
mkdir -p infrastructure/ssh
ssh-keygen -t ed25519 -f infrastructure/ssh/cluster -N ""
```

### 1.3 Create VMs

```bash
for vm in jumpbox control-0 worker-0 worker-1; do
  ./infrastructure/libvirt/scripts/create-vm.sh "$vm"
done
```

Wait for DHCP leases and inspect assigned IPs:

```bash
./infrastructure/libvirt/scripts/list-vms.sh
```

Update `kubernetes/cluster-inventory.yaml` with the assigned IPs for `control-0`, `worker-0`, and `worker-1`. Also update `--advertise-address` in `kubernetes/systemd/kube-apiserver.service` if `control-0`'s IP differs from `10.200.0.156`.

### 1.4 Copy repo and SSH key to `jumpbox`

Replace `<JUMPBOX_IP>` with the IP from `list-vms.sh`:

```bash
scp -i infrastructure/ssh/cluster infrastructure/ssh/cluster root@<JUMPBOX_IP>:~/.ssh/id_ed25519
scp -r -i infrastructure/ssh/cluster . root@<JUMPBOX_IP>:~/Bare-Metal-Kubernetes
ssh -i infrastructure/ssh/cluster root@<JUMPBOX_IP>
```

On `jumpbox`, set key permissions and enter the repo:

```bash
chmod 600 ~/.ssh/id_ed25519
cd ~/Bare-Metal-Kubernetes
```

## Phase 2: Jumpbox Tooling, Hostnames, Binaries, PKI & Kubeconfigs

### 2.1 Install jumpbox dependencies

```bash
apt-get update
apt-get -y install wget curl vim gettext-base openssl git
wget -O /usr/local/bin/yq https://github.com/mikefarah/yq/releases/latest/download/yq_linux_amd64
chmod +x /usr/local/bin/yq
```

### 2.2 Sync hostnames and `/etc/hosts`

```bash
./kubernetes/scripts/sync-hostnames.sh
```

### 2.3 Download binaries

```bash
./kubernetes/scripts/download-binaries.sh
sudo install -m 755 kubernetes/binaries/client/kubectl /usr/local/bin/kubectl
sudo install -m 755 kubernetes/binaries/client/etcdctl /usr/local/bin/etcdctl
```

### 2.4 Generate certificates and kubeconfigs

```bash
./kubernetes/scripts/generate-certificates.sh
./kubernetes/scripts/generate-kubeconfig.sh
```

### 2.5 Generate secrets encryption config

```bash
export ENCRYPTION_KEY=$(head -c 32 /dev/urandom | base64)
envsubst \
  < kubernetes/configs/templates/encryption-config.yaml \
  > kubernetes/configs/generated/encryption-config.yaml
```

### 2.6 Distribute certificates, kubeconfigs, and encryption config

```bash
CERT_DIR=kubernetes/certificates/generated
CONFIG_DIR=kubernetes/configs/generated

for worker in worker-0 worker-1; do
  ssh root@"$worker" "mkdir -p /var/lib/{kubelet,kube-proxy}"
  scp "$CERT_DIR/ca.crt" root@"$worker":/var/lib/kubelet/
  scp "$CERT_DIR/${worker}.crt" root@"$worker":/var/lib/kubelet/kubelet.crt
  scp "$CERT_DIR/${worker}.key" root@"$worker":/var/lib/kubelet/kubelet.key
  scp "$CONFIG_DIR/${worker}.kubeconfig" root@"$worker":/var/lib/kubelet/kubeconfig
  scp "$CONFIG_DIR/kube-proxy.kubeconfig" root@"$worker":/var/lib/kube-proxy/kubeconfig
done

scp \
  "$CERT_DIR/ca.crt" \
  "$CERT_DIR/ca.key" \
  "$CERT_DIR/kube-api-server.crt" \
  "$CERT_DIR/kube-api-server.key" \
  "$CERT_DIR/service-accounts.crt" \
  "$CERT_DIR/service-accounts.key" \
  "$CONFIG_DIR/admin.kubeconfig" \
  "$CONFIG_DIR/kube-controller-manager.kubeconfig" \
  "$CONFIG_DIR/kube-scheduler.kubeconfig" \
  "$CONFIG_DIR/encryption-config.yaml" \
  root@control-0:~/
```

## Phase 3: Bootstrap `etcd` (`control-0`)

From `jumpbox`:

```bash
scp \
  kubernetes/binaries/controller/etcd \
  kubernetes/binaries/client/etcdctl \
  kubernetes/systemd/etcd.service \
  root@control-0:~/
```

On `control-0` (`ssh root@control-0`):

```bash
mv etcd etcdctl /usr/local/bin/
mkdir -p /var/lib/etcd
chmod 700 /var/lib/etcd
mv etcd.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now etcd
etcdctl member list
```

> Note: `kubernetes/systemd/etcd.service` binds plaintext HTTP on `127.0.0.1:2379` / `2380` for single-node loopback access, so no TLS certificates are required under `/etc/etcd/`.

## Phase 4: Bootstrap Control Plane (`control-0`)

From `jumpbox`:

```bash
scp \
  kubernetes/binaries/controller/kube-apiserver \
  kubernetes/binaries/controller/kube-controller-manager \
  kubernetes/binaries/controller/kube-scheduler \
  kubernetes/binaries/client/kubectl \
  kubernetes/systemd/kube-apiserver.service \
  kubernetes/systemd/kube-controller-manager.service \
  kubernetes/systemd/kube-scheduler.service \
  kubernetes/configs/templates/kube-scheduler.yaml \
  root@control-0:~/
```

On `control-0`:

```bash
mkdir -p /etc/kubernetes/config /var/lib/kubernetes
mv kube-apiserver kube-controller-manager kube-scheduler kubectl /usr/local/bin/
mv \
  ca.crt ca.key \
  kube-api-server.crt kube-api-server.key \
  service-accounts.crt service-accounts.key \
  encryption-config.yaml \
  kube-controller-manager.kubeconfig \
  kube-scheduler.kubeconfig \
  /var/lib/kubernetes/
mv kube-scheduler.yaml /etc/kubernetes/config/
mv kube-apiserver.service kube-controller-manager.service kube-scheduler.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now kube-apiserver kube-controller-manager kube-scheduler
systemctl is-active kube-apiserver kube-controller-manager kube-scheduler
kubectl cluster-info --kubeconfig ~/admin.kubeconfig
```

## Phase 5: Configure `kubectl` on `jumpbox` & Apply RBAC

From `jumpbox`:

```bash
curl --cacert kubernetes/certificates/generated/ca.crt \
  https://api.kubernetes.local:6443/version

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

kubectl apply -f kubernetes/manifests/rbac/kube-apiserver-to-kubelet.yaml
```

## Phase 6: Bootstrap Workers (`worker-0`, `worker-1`)

From `jumpbox`:

```bash
for HOST in $(yq -r '.nodes[] | select(.role == "worker") | .hostname' kubernetes/cluster-inventory.yaml); do
  SUBNET=$(yq -r ".nodes[] | select(.hostname == \"$HOST\") | .podCIDR" kubernetes/cluster-inventory.yaml)
  sed "s|SUBNET|$SUBNET|g" kubernetes/configs/templates/10-bridge.conf > "/tmp/${HOST}-10-bridge.conf"
  scp "/tmp/${HOST}-10-bridge.conf" root@"$HOST":~/10-bridge.conf

  ssh root@"$HOST" "mkdir -p ~/cni-plugins"
  scp kubernetes/binaries/cni/* root@"$HOST":~/cni-plugins/

  scp \
    kubernetes/binaries/worker/* \
    kubernetes/binaries/client/kubectl \
    kubernetes/configs/templates/99-loopback.conf \
    kubernetes/configs/templates/containerd-config.toml \
    kubernetes/configs/templates/kubelet-config.yaml \
    kubernetes/configs/templates/kube-proxy-config.yaml \
    kubernetes/systemd/containerd.service \
    kubernetes/systemd/kubelet.service \
    kubernetes/systemd/kube-proxy.service \
    root@"$HOST":~/
done
```

On **each worker** (`ssh root@worker-0`, repeat on `worker-1`):

```bash
apt-get update
apt-get install -y socat conntrack ipset kmod

swapon --show

mkdir -p \
  /etc/cni/net.d \
  /opt/cni/bin \
  /etc/containerd \
  /var/lib/kubelet \
  /var/lib/kube-proxy \
  /var/lib/kubernetes \
  /var/run/kubernetes

mv crictl kube-proxy kubelet runc kubectl /usr/local/bin/
mv containerd containerd-shim-runc-v2 containerd-stress /bin/
mv cni-plugins/* /opt/cni/bin/
mv 10-bridge.conf 99-loopback.conf /etc/cni/net.d/

modprobe br_netfilter
echo br_netfilter > /etc/modules-load.d/br_netfilter.conf
cat <<EOF > /etc/sysctl.d/kubernetes.conf
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
EOF
sysctl --system

mv containerd-config.toml /etc/containerd/config.toml
mv containerd.service kubelet.service kube-proxy.service /etc/systemd/system/
mv kubelet-config.yaml /var/lib/kubelet/
mv kube-proxy-config.yaml /var/lib/kube-proxy/

systemctl daemon-reload
systemctl enable --now containerd kubelet kube-proxy
systemctl is-active containerd kubelet kube-proxy
```

## Phase 7: Configure Static Pod Routes

From `jumpbox`:

```bash
./kubernetes/scripts/generate-pod-routes.sh

for HOST in control-0 worker-0 worker-1; do
  scp "kubernetes/systemd/generated/${HOST}-pod-routes.service" root@"$HOST":~/pod-routes.service
  ssh root@"$HOST" "mv ~/pod-routes.service /etc/systemd/system/pod-routes.service && systemctl daemon-reload && systemctl enable --now pod-routes"
done
```

## Phase 8: Smoke Tests

From `jumpbox`:

```bash
# Only worker nodes register with kubelet
kubectl get nodes -o wide

# 1. Encryption at rest
kubectl create secret generic bare-metal-kubernetes --from-literal="mykey=mydata"
ssh root@control-0 'etcdctl get /registry/secrets/default/bare-metal-kubernetes | hexdump -C'
# Expect prefix: k8s:enc:aescbc:v1:key1

# 2. Deployment, port-forward, logs, exec
kubectl create deployment nginx --image=nginx:latest
kubectl get pods -l app=nginx
POD_NAME=$(kubectl get pod -l app=nginx -o jsonpath='{.items[0].metadata.name}')
kubectl logs "$POD_NAME"
kubectl exec -it "$POD_NAME" -- nginx -v
kubectl port-forward "$POD_NAME" 8080:80
# In another shell: curl -I http://127.0.0.1:8080

# 3. NodePort service
kubectl expose deployment nginx --type=NodePort --port=80
NODE_PORT=$(kubectl get svc nginx -o jsonpath='{.spec.ports[0].nodePort}')
NODE_NAME=$(kubectl get pod -l app=nginx -o jsonpath='{.items[0].spec.nodeName}')
curl -I "http://${NODE_NAME}:${NODE_PORT}"
```

