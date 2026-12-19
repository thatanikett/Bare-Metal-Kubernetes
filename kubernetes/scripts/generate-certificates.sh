#!/usr/bin/env bash

set -euo pipefail

############################################################
#
# Generate all Kubernetes certificates.
#
# This script MUST be executed on the jumpbox.
#
############################################################

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")"/../.. && pwd)"

K8S_DIR="${PROJECT_ROOT}/kubernetes"

INVENTORY="$K8S_DIR/cluster-inventory.yaml"

TEMPLATE="$K8S_DIR/certificates/templates/ca.conf.tpl"

OUTPUT="$K8S_DIR/certificates/generated"

mkdir -p "$OUTPUT"

############################################################
# Read inventory
############################################################

DOMAIN=$(yq -r '.cluster.domain' "$INVENTORY")

SERVICE_CLUSTER_IP=$(yq -r '.network.serviceCIDR' "$INVENTORY" | cut -d/ -f1 | awk -F. '{print $1"."$2"."$3".1"}')

CONTROL_PLANE_IP=$(yq -r '.nodes[] | select(.role=="control-plane") | .ip' "$INVENTORY")

CONTROL_PLANE_HOSTNAME=$(yq -r '.nodes[] | select(.role=="control-plane") | .hostname' "$INVENTORY")

CONTROL_PLANE_FQDN="${CONTROL_PLANE_HOSTNAME}.${DOMAIN}"

API_ENDPOINT=$(yq -r '.apiServer.endpoint' "$INVENTORY")

############################################################
# Generate OpenSSL config
############################################################

export SERVICE_CLUSTER_IP
export CONTROL_PLANE_IP
export CONTROL_PLANE_HOSTNAME
export CONTROL_PLANE_FQDN
export API_ENDPOINT

envsubst \
  <"$TEMPLATE" \
  >"$OUTPUT/ca.conf"

cd "$OUTPUT"

############################################################
# Root CA
############################################################

echo
echo "Generating CA..."

openssl genrsa \
  -out ca.key \
  4096

openssl req \
  -x509 \
  -new \
  -sha512 \
  -days 3650 \
  -key ca.key \
  -config ca.conf \
  -section req \
  -out ca.crt

############################################################
# Static certificates
############################################################

STATIC_CERTS=(
  admin
  service-accounts
  kube-controller-manager
  kube-scheduler
  kube-proxy
  kube-api-server
)

for CERT in "${STATIC_CERTS[@]}"; do

  echo
  echo "Generating ${CERT}..."

  openssl genrsa \
    -out "${CERT}.key" \
    4096

  openssl req \
    -new \
    -key "${CERT}.key" \
    -config ca.conf \
    -section "${CERT}" \
    -out "${CERT}.csr"

  EXTENSION="${CERT}_req_extensions"

  if [[ "$CERT" == "admin" || "$CERT" == "service-accounts" ]]; then
    EXTENSION="default_req_extensions"
  fi

  openssl x509 \
    -req \
    -days 3650 \
    -sha256 \
    -CA ca.crt \
    -CAkey ca.key \
    -CAcreateserial \
    -extensions "$EXTENSION" \
    -extfile ca.conf \
    -in "${CERT}.csr" \
    -out "${CERT}.crt"

done

############################################################
# Worker certificates
############################################################

echo
echo "Generating worker certificates..."

WORKERS=$(yq -r '.nodes[] | select(.role=="worker") | .hostname' "$INVENTORY")

for WORKER in $WORKERS; do

  echo
  echo "Generating ${WORKER}..."

  openssl genrsa \
    -out "${WORKER}.key" \
    4096

  openssl req \
    -new \
    -key "${WORKER}.key" \
    -config ca.conf \
    -section "${WORKER}" \
    -out "${WORKER}.csr"

  openssl x509 \
    -req \
    -days 3650 \
    -sha256 \
    -CA ca.crt \
    -CAkey ca.key \
    -CAcreateserial \
    -extensions "${WORKER}_req_extensions" \
    -extfile ca.conf \
    -in "${WORKER}.csr" \
    -out "${WORKER}.crt"

done

echo
echo "Done."
