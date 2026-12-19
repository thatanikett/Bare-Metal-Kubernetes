#!/usr/bin/env bash

set -euo pipefail

############################################################
#
# Generate Kubernetes kubeconfig files.
#
# This script MUST be executed on the jumpbox.
#
############################################################

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")"/../.. && pwd)"

K8S_DIR="${PROJECT_ROOT}/kubernetes"

INVENTORY="$K8S_DIR/cluster-inventory.yaml"

CERT_DIR="$K8S_DIR/certificates/generated"

OUTPUT_DIR="$K8S_DIR/configs/generated"

mkdir -p "$OUTPUT_DIR"

############################################################
# Read inventory
############################################################

CLUSTER_NAME=$(yq -r '.cluster.name' "$INVENTORY")
API_SERVER=$(yq -r '.apiServer.endpoint' "$INVENTORY")
API_PORT=$(yq -r '.apiServer.port' "$INVENTORY")

SERVER="https://${API_SERVER}:${API_PORT}"

############################################################
# Worker kubeconfigs
############################################################

WORKERS=$(yq -r '.nodes[] | select(.role=="worker") | .hostname' "$INVENTORY")

for WORKER in $WORKERS; do

  echo "Generating ${WORKER}.kubeconfig"

  kubectl config set-cluster "${CLUSTER_NAME}" \
    --certificate-authority="${CERT_DIR}/ca.crt" \
    --embed-certs=true \
    --server="${SERVER}" \
    --kubeconfig="${OUTPUT_DIR}/${WORKER}.kubeconfig"

  kubectl config set-credentials system:node:${WORKER} \
    --client-certificate="${CERT_DIR}/${WORKER}.crt" \
    --client-key="${CERT_DIR}/${WORKER}.key" \
    --embed-certs=true \
    --kubeconfig="${OUTPUT_DIR}/${WORKER}.kubeconfig"

  kubectl config set-context default \
    --cluster="${CLUSTER_NAME}" \
    --user=system:node:${WORKER} \
    --kubeconfig="${OUTPUT_DIR}/${WORKER}.kubeconfig"

  kubectl config use-context default \
    --kubeconfig="${OUTPUT_DIR}/${WORKER}.kubeconfig"

done

############################################################
# kube-proxy
############################################################

echo "Generating kube-proxy.kubeconfig"

kubectl config set-cluster "${CLUSTER_NAME}" \
  --certificate-authority="${CERT_DIR}/ca.crt" \
  --embed-certs=true \
  --server="${SERVER}" \
  --kubeconfig="${OUTPUT_DIR}/kube-proxy.kubeconfig"

kubectl config set-credentials system:kube-proxy \
  --client-certificate="${CERT_DIR}/kube-proxy.crt" \
  --client-key="${CERT_DIR}/kube-proxy.key" \
  --embed-certs=true \
  --kubeconfig="${OUTPUT_DIR}/kube-proxy.kubeconfig"

kubectl config set-context default \
  --cluster="${CLUSTER_NAME}" \
  --user=system:kube-proxy \
  --kubeconfig="${OUTPUT_DIR}/kube-proxy.kubeconfig"

kubectl config use-context default \
  --kubeconfig="${OUTPUT_DIR}/kube-proxy.kubeconfig"

############################################################
# Controller Manager
############################################################

echo "Generating kube-controller-manager.kubeconfig"

kubectl config set-cluster "${CLUSTER_NAME}" \
  --certificate-authority="${CERT_DIR}/ca.crt" \
  --embed-certs=true \
  --server="${SERVER}" \
  --kubeconfig="${OUTPUT_DIR}/kube-controller-manager.kubeconfig"

kubectl config set-credentials system:kube-controller-manager \
  --client-certificate="${CERT_DIR}/kube-controller-manager.crt" \
  --client-key="${CERT_DIR}/kube-controller-manager.key" \
  --embed-certs=true \
  --kubeconfig="${OUTPUT_DIR}/kube-controller-manager.kubeconfig"

kubectl config set-context default \
  --cluster="${CLUSTER_NAME}" \
  --user=system:kube-controller-manager \
  --kubeconfig="${OUTPUT_DIR}/kube-controller-manager.kubeconfig"

kubectl config use-context default \
  --kubeconfig="${OUTPUT_DIR}/kube-controller-manager.kubeconfig"

############################################################
# Scheduler
############################################################

echo "Generating kube-scheduler.kubeconfig"

kubectl config set-cluster "${CLUSTER_NAME}" \
  --certificate-authority="${CERT_DIR}/ca.crt" \
  --embed-certs=true \
  --server="${SERVER}" \
  --kubeconfig="${OUTPUT_DIR}/kube-scheduler.kubeconfig"

kubectl config set-credentials system:kube-scheduler \
  --client-certificate="${CERT_DIR}/kube-scheduler.crt" \
  --client-key="${CERT_DIR}/kube-scheduler.key" \
  --embed-certs=true \
  --kubeconfig="${OUTPUT_DIR}/kube-scheduler.kubeconfig"

kubectl config set-context default \
  --cluster="${CLUSTER_NAME}" \
  --user=system:kube-scheduler \
  --kubeconfig="${OUTPUT_DIR}/kube-scheduler.kubeconfig"

kubectl config use-context default \
  --kubeconfig="${OUTPUT_DIR}/kube-scheduler.kubeconfig"

############################################################
# Admin
############################################################

echo "Generating admin.kubeconfig"

kubectl config set-cluster "${CLUSTER_NAME}" \
  --certificate-authority="${CERT_DIR}/ca.crt" \
  --embed-certs=true \
  --server=https://127.0.0.1:6443 \
  --kubeconfig="${OUTPUT_DIR}/admin.kubeconfig"

kubectl config set-credentials admin \
  --client-certificate="${CERT_DIR}/admin.crt" \
  --client-key="${CERT_DIR}/admin.key" \
  --embed-certs=true \
  --kubeconfig="${OUTPUT_DIR}/admin.kubeconfig"

kubectl config set-context default \
  --cluster="${CLUSTER_NAME}" \
  --user=admin \
  --kubeconfig="${OUTPUT_DIR}/admin.kubeconfig"

kubectl config use-context default \
  --kubeconfig="${OUTPUT_DIR}/admin.kubeconfig"

echo
echo "All kubeconfigs generated successfully."
