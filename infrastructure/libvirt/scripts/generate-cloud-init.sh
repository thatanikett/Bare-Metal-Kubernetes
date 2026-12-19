#!/usr/bin/env bash

###############################################################################
#
# Generates cloud-init configuration for a VM.
#
# Usage:
#
#   ./generate-cloud-init.sh jumpbox
#
###############################################################################

set -Eeuo pipefail

########################################
# Configuration
########################################

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

INVENTORY="$ROOT/inventory/vms.yaml"

TEMPLATES="$ROOT/cloud-init/templates"

GENERATED="$ROOT/cloud-init/generated"

PUBLIC_KEY="$ROOT/../ssh/cluster.pub"

LIBVIRT_STORAGE="/var/lib/libvirt/images/kthw"

########################################
# Logging
########################################

info() {
  echo "[INFO] $*"
}

error() {
  echo "[ERROR] $*" >&2
  exit 1
}

########################################
# Dependency checks
########################################

for cmd in yq cloud-localds sed; do
  command -v "$cmd" >/dev/null ||
    error "$cmd is not installed."
done

########################################
# Validate arguments
########################################

[[ $# -eq 1 ]] || error "Usage: $0 <vm-name>"

VM="$1"

########################################
# Ensure VM exists
########################################

if [[ "$(yq -r ".vms.\"${VM}\".hostname" "$INVENTORY")" == "null" ]]; then
  error "VM '$VM' not found."
fi

########################################
# Read inventory
########################################

HOSTNAME=$(yq -r ".vms.\"${VM}\".hostname" "$INVENTORY")

########################################
# Read SSH public key
########################################

[[ -f "$PUBLIC_KEY" ]] ||
  error "SSH public key not found."

PUBLIC_KEY=$(<"$PUBLIC_KEY")

########################################
# Create destination
########################################

VM_DIR="$GENERATED/$VM"

mkdir -p "$VM_DIR"

########################################
# Generate user-data
########################################

info "Generating user-data..."

sed \
  -e "s|__HOSTNAME__|$HOSTNAME|g" \
  -e "s|__CLUSTER_PUBLIC_KEY__|$PUBLIC_KEY|g" \
  "$TEMPLATES/user-data.tpl" \
  >"$VM_DIR/user-data"

########################################
# Generate meta-data
########################################

info "Generating meta-data..."

sed \
  -e "s|__HOSTNAME__|$HOSTNAME|g" \
  "$TEMPLATES/meta-data.tpl" \
  >"$VM_DIR/meta-data"

########################################
# Generate network-config
########################################

info "Generating network-config..."

cp \
  "$TEMPLATES/network-config.tpl" \
  "$VM_DIR/network-config"

########################################
# Create cloud-init ISO
########################################

info "Creating cloud-init ISO..."

SEED_ISO="$VM_DIR/${VM}-seed.iso"

cloud-localds \
  --network-config="$VM_DIR/network-config" \
  "$SEED_ISO" \
  "$VM_DIR/user-data" \
  "$VM_DIR/meta-data"

sudo cp "$SEED_ISO" "$LIBVIRT_STORAGE/"

########################################
# Verify
########################################

[[ -f "$LIBVIRT_STORAGE/${VM}-seed.iso" ]] ||
  error "Failed to generate seed ISO."

########################################
# Done
########################################

info "Cloud-init generated successfully."

echo
echo "$VM_DIR"
