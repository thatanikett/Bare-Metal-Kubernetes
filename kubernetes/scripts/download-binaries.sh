#!/usr/bin/env bash

set -euo pipefail

############################################################
#
# Download Kubernetes binaries.
#
# This script must be executed on the jumpbox.
#
############################################################

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")"/../.. && pwd)"

K8S_DIR="${PROJECT_ROOT}/kubernetes"

VERSIONS="${K8S_DIR}/versions.yaml"

BIN_DIR="${K8S_DIR}/binaries"

ARCHIVES="${BIN_DIR}/archives"

CLIENT_DIR="${BIN_DIR}/client"

CONTROLLER_DIR="${BIN_DIR}/controller"

WORKER_DIR="${BIN_DIR}/worker"

CNI_DIR="${BIN_DIR}/cni"

############################################################
# Create directories
############################################################

mkdir -p \
  "${ARCHIVES}" \
  "${CLIENT_DIR}" \
  "${CONTROLLER_DIR}" \
  "${WORKER_DIR}" \
  "${CNI_DIR}"

############################################################
# Read versions
############################################################

K8S_VERSION=$(yq -r '.kubernetes' "${VERSIONS}")

ETCD_VERSION=$(yq -r '.etcd' "${VERSIONS}")

CONTAINERD_VERSION=$(yq -r '.containerd' "${VERSIONS}")

CRICTL_VERSION=$(yq -r '.crictl' "${VERSIONS}")

CNI_VERSION=$(yq -r '.cni' "${VERSIONS}")

RUNC_VERSION=$(yq -r '.runc' "${VERSIONS}")

############################################################
# Detect architecture
############################################################

case "$(uname -m)" in

x86_64 | amd64)

  ARCH="amd64"

  ;;

aarch64 | arm64)

  ARCH="arm64"

  ;;

*)

  echo "Unsupported architecture."

  exit 1

  ;;

esac

echo
echo "Architecture : ${ARCH}"
echo "Kubernetes   : ${K8S_VERSION}"
echo "etcd         : ${ETCD_VERSION}"
echo "containerd   : ${CONTAINERD_VERSION}"
echo "crictl       : ${CRICTL_VERSION}"
echo "CNI          : ${CNI_VERSION}"
echo "runc         : ${RUNC_VERSION}"
echo

############################################################
# Download helper
############################################################

download() {

  URL="$1"

  OUTPUT="$2"

  if [[ -f "$OUTPUT" ]]; then

    echo "[SKIP] $(basename "$OUTPUT")"

  else

    echo "[GET ] $(basename "$OUTPUT")"

    wget \
      --https-only \
      --show-progress \
      -O "$OUTPUT" \
      "$URL"

  fi

}

############################################################
# Kubernetes binaries
############################################################

BASE="https://dl.k8s.io/release/v${K8S_VERSION}/bin/linux/${ARCH}"

download \
  "${BASE}/kubectl" \
  "${CLIENT_DIR}/kubectl"

chmod +x "${CLIENT_DIR}/kubectl"

download \
  "${BASE}/kube-apiserver" \
  "${CONTROLLER_DIR}/kube-apiserver"

download \
  "${BASE}/kube-controller-manager" \
  "${CONTROLLER_DIR}/kube-controller-manager"

download \
  "${BASE}/kube-scheduler" \
  "${CONTROLLER_DIR}/kube-scheduler"

download \
  "${BASE}/kubelet" \
  "${WORKER_DIR}/kubelet"

download \
  "${BASE}/kube-proxy" \
  "${WORKER_DIR}/kube-proxy"

chmod +x \
  "${CONTROLLER_DIR}"/* \
  "${WORKER_DIR}"/*

############################################################
# etcd
############################################################

ETCD_ARCHIVE="${ARCHIVES}/etcd-v${ETCD_VERSION}-linux-${ARCH}.tar.gz"

download \
  "https://github.com/etcd-io/etcd/releases/download/v${ETCD_VERSION}/etcd-v${ETCD_VERSION}-linux-${ARCH}.tar.gz" \
  "${ETCD_ARCHIVE}"

tar -xf \
  "${ETCD_ARCHIVE}" \
  -C "${ARCHIVES}"

cp \
  "${ARCHIVES}/etcd-v${ETCD_VERSION}-linux-${ARCH}/etcd" \
  "${CONTROLLER_DIR}/"

cp \
  "${ARCHIVES}/etcd-v${ETCD_VERSION}-linux-${ARCH}/etcdctl" \
  "${CLIENT_DIR}/"

chmod +x \
  "${CONTROLLER_DIR}/etcd" \
  "${CLIENT_DIR}/etcdctl"

############################################################
# containerd
############################################################

CONTAINERD_ARCHIVE="${ARCHIVES}/containerd-${CONTAINERD_VERSION}-linux-${ARCH}.tar.gz"

download \
  "https://github.com/containerd/containerd/releases/download/v${CONTAINERD_VERSION}/containerd-${CONTAINERD_VERSION}-linux-${ARCH}.tar.gz" \
  "${CONTAINERD_ARCHIVE}"

tar -xf \
  "${CONTAINERD_ARCHIVE}" \
  -C "${WORKER_DIR}" \
  --strip-components=1

############################################################
# crictl
############################################################

CRICTL_ARCHIVE="${ARCHIVES}/crictl-v${CRICTL_VERSION}-linux-${ARCH}.tar.gz"

download \
  "https://github.com/kubernetes-sigs/cri-tools/releases/download/v${CRICTL_VERSION}/crictl-v${CRICTL_VERSION}-linux-${ARCH}.tar.gz" \
  "${CRICTL_ARCHIVE}"

tar -xf \
  "${CRICTL_ARCHIVE}" \
  -C "${WORKER_DIR}"

############################################################
# CNI plugins
############################################################

CNI_ARCHIVE="${ARCHIVES}/cni-plugins-linux-${ARCH}-v${CNI_VERSION}.tgz"

download \
  "https://github.com/containernetworking/plugins/releases/download/v${CNI_VERSION}/cni-plugins-linux-${ARCH}-v${CNI_VERSION}.tgz" \
  "${CNI_ARCHIVE}"

tar -xf \
  "${CNI_ARCHIVE}" \
  -C "${CNI_DIR}"

chmod +x "${CNI_DIR}"/*

############################################################
# runc
############################################################

download \
  "https://github.com/opencontainers/runc/releases/download/v${RUNC_VERSION}/runc.${ARCH}" \
  "${WORKER_DIR}/runc"

chmod +x "${WORKER_DIR}/runc"

############################################################
# Summary
############################################################

echo
echo "=========================================="
echo "Download complete."
echo "=========================================="
echo

echo "Client binaries"

ls -1 "${CLIENT_DIR}"

echo

echo "Controller binaries"

ls -1 "${CONTROLLER_DIR}"

echo

echo "Worker binaries"

ls -1 "${WORKER_DIR}"

echo

echo "CNI plugins"

ls -1 "${CNI_DIR}"

echo
