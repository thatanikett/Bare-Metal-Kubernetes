#!/usr/bin/env bash

set -euo pipefail

############################################################
#
# Synchronize hostnames and /etc/hosts across the cluster.
#
# Source of truth:
#   kubernetes/cluster-inventory.yaml
#
# Configures:
#   - Hostname
#   - /etc/hosts
#   - API endpoint
#
# Safe to run multiple times.
#
############################################################

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")"/../.. && pwd)"

INVENTORY="${1:-${PROJECT_ROOT}/kubernetes/cluster-inventory.yaml}"

BEGIN_MARKER="# >>> Bare-Metal-Kubernetes >>>"
END_MARKER="# <<< Bare-Metal-Kubernetes <<<"

############################################################
# Validation
############################################################

command -v yq >/dev/null || {
  echo "yq is required."
  exit 1
}

[[ -f "$INVENTORY" ]] || {
  echo "Inventory not found:"
  echo "$INVENTORY"
  exit 1
}

############################################################
# Read cluster configuration
############################################################

DOMAIN=$(yq -r '.cluster.domain' "$INVENTORY")

API_ENDPOINT=$(yq -r '.apiServer.endpoint' "$INVENTORY")

CONTROL_IP=$(yq -r '.nodes[] | select(.role=="control-plane") | .ip' "$INVENTORY")

############################################################
# Configure hostname on every machine
############################################################

echo
echo "Configuring hostnames..."
echo

while IFS='|' read -r HOST IP ROLE; do

  FQDN="${HOST}.${DOMAIN}"

  echo "[INFO] ${HOST}"

  ssh -n root@"${IP}" "

        hostnamectl set-hostname ${HOST}

        if grep -q '^127.0.1.1' /etc/hosts
        then
            sed -i 's/^127.0.1.1.*/127.0.1.1\t${FQDN} ${HOST}/' /etc/hosts
        else
            echo '127.0.1.1 ${FQDN} ${HOST}' >> /etc/hosts
        fi

        systemctl restart systemd-hostnamed

    "

done < <(

  yq -r '
        .nodes[]
        |
        .hostname + "|" +
        .ip + "|" +
        .role
    ' "$INVENTORY"

)

############################################################
# Build managed hosts block
############################################################

HOSTS_BLOCK="$(
  {

    echo "$BEGIN_MARKER"

    CONTROL_HOSTNAME=$(yq -r '.nodes[] | select(.role=="control-plane") | .hostname' "$INVENTORY")
    CONTROL_FQDN="${CONTROL_HOSTNAME}.${DOMAIN}"
    echo "${CONTROL_IP} ${API_ENDPOINT} ${CONTROL_FQDN} ${CONTROL_HOSTNAME}"

    while IFS='|' read -r HOST IP; do
      echo "${IP} ${HOST}.${DOMAIN} ${HOST}"
    done < <(
      yq -r '.nodes[] | .hostname + "|" + .ip' "$INVENTORY"
    )

    echo "$END_MARKER"

  }
)"

############################################################
# Update jumpbox
############################################################

echo
echo "Updating jumpbox..."

sudo sed -i \
  "/$BEGIN_MARKER/,/$END_MARKER/d" \
  /etc/hosts

printf "\n%s\n" "$HOSTS_BLOCK" |
  sudo tee -a /etc/hosts >/dev/null

############################################################
# Update cluster machines
############################################################

echo
echo "Updating cluster hosts..."

while IFS='|' read -r HOST IP ROLE; do

  echo "[INFO] ${HOST}"

  ssh -n root@"${IP}" "

        sed -i '/$BEGIN_MARKER/,/$END_MARKER/d' /etc/hosts

        cat >> /etc/hosts <<'EOF'

$HOSTS_BLOCK

EOF

    "

done < <(

  yq -r '
        .nodes[]
        |
        .hostname + "|" +
        .ip + "|" +
        .role
    ' "$INVENTORY"

)

############################################################
# Verification
############################################################

echo
echo "Verification"
echo "------------"

while IFS='|' read -r HOST IP ROLE; do

  echo
  echo "${HOST}"

  ssh -n root@"${IP}" "
        hostname --fqdn
        getent hosts ${API_ENDPOINT}
    "

done < <(

  yq -r '
        .nodes[]
        |
        .hostname + "|" +
        .ip + "|" +
        .role
    ' "$INVENTORY"

)

echo
echo "[INFO] Hostname synchronization completed successfully."
