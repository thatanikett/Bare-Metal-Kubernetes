#!/usr/bin/env bash

###############################################################################
#
# Bare-Metal-Kubernetes
#
# Script:
#   create-vm.sh
#
# Description:
#   Creates a new virtual machine using a cloud image and cloud-init.
#
# Responsibilities:
#   - Reads VM configuration from inventory/vms.yaml
#   - Creates a QCOW2 overlay disk
#   - Generates cloud-init configuration
#   - Creates the cloud-init seed ISO
#   - Creates the libvirt domain
#
# Usage:
#
#   ./create-vm.sh jumpbox
#   ./create-vm.sh control-0
#
###############################################################################

set -Eeuo pipefail

########################################
# Configuration
########################################

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

INVENTORY="$ROOT/inventory/vms.yaml"

BASE_IMAGE="/var/lib/libvirt/images/kthw/noble-server-cloudimg-amd64.img"

LIBVIRT_STORAGE="/var/lib/libvirt/images/kthw"

NETWORK="kthw"

SSH_KEY="$HOME/.ssh/id_ed25519.pub"

########################################
# Logging helpers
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

for cmd in \
  yq \
  qemu-img \
  cloud-localds \
  virt-install \
  virsh; do
  command -v "$cmd" >/dev/null ||
    error "$cmd is not installed."
done

########################################
# Validate arguments
########################################

[[ $# -eq 1 ]] || error "Usage: $0 <vm-name>"

VM="$1"

LOG_DIR="$ROOT/logs/$VM"

mkdir -p "$LOG_DIR"

LOG_FILE="$LOG_DIR/init.log"

########################################
# Validate VM exists
########################################

if ! yq ".vms.\"${VM}\"" "$INVENTORY" >/dev/null; then
  error "VM '$VM' does not exist in inventory."
fi

########################################
# Read VM configuration
########################################

HOSTNAME=$(yq -r ".vms.\"${VM}\".hostname" "$INVENTORY")

MEMORY=$(yq -r ".vms.\"${VM}\".memory" "$INVENTORY")

VCPUS=$(yq -r ".vms.\"${VM}\".vcpus" "$INVENTORY")

DISK_SIZE=$(yq -r ".vms.\"${VM}\".disk" "$INVENTORY")

########################################
# Paths
########################################

DISK="$LIBVIRT_STORAGE/${VM}.qcow2"

SEED_ISO="$LIBVIRT_STORAGE/${VM}-seed.iso"

########################################
# Safety checks
########################################

[[ -f "$BASE_IMAGE" ]] ||
  error "Base image not found."

[[ -f "$SSH_KEY" ]] ||
  error "SSH public key not found."

if virsh dominfo "$VM" &>/dev/null; then
  error "VM '$VM' already exists."
fi

########################################
# Create storage directory
########################################

sudo mkdir -p "$LIBVIRT_STORAGE"

########################################
# Create qcow2 overlay
########################################

info "Creating qcow2 overlay..."

sudo qemu-img create \
  -f qcow2 \
  -F qcow2 \
  -b "$BASE_IMAGE" \
  "$DISK" \
  "$DISK_SIZE"

########################################
# Generate cloud-init
########################################

info "Generating cloud-init..."

"$ROOT/scripts/generate-cloud-init.sh" "$VM"

########################################
# Ensure seed ISO exists
########################################

[[ -f "$SEED_ISO" ]] ||
  error "Seed ISO was not created."

########################################
# Install VM
########################################

info "Creating virtual machine..."

sudo virt-install \
  --connect qemu:///system \
  --name "$VM" \
  --memory "$MEMORY" \
  --vcpus "$VCPUS" \
  --cpu host-passthrough \
  --import \
  --disk "$DISK",format=qcow2,bus=virtio \
  --disk "$SEED_ISO",device=cdrom \
  --network network="$NETWORK",model=virtio \
  --osinfo ubuntu24.04 \
  --graphics none \
  --console pty,target_type=serial \
  --noautoconsole

info "VM '$VM' created successfully."

### FOR IP

# info "Waiting for VM to obtain an IP address..."
#
# while true; do
#     IP=$(virsh domifaddr "$VM" --source lease 2>/dev/null \
#         | awk '/ipv4/ {print $4}' \
#         | cut -d/ -f1)
#
#     if [[ -n "$IP" ]]; then
#         break
#     fi
#
#     sleep 2
# done
#
# echo
# info "IP Address : $IP"
