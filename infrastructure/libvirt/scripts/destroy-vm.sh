#!/usr/bin/env bash

###############################################################################
#
# Bare-Metal-Kubernetes
#
# Script:
#   destroy-vm.sh
#
# Description:
#   Completely removes a virtual machine.
#
# Responsibilities:
#   - Stops the VM if it is running
#   - Removes the libvirt domain
#   - Deletes the QCOW2 disk
#   - Deletes the cloud-init seed ISO
#   - Removes generated cloud-init files
#
###############################################################################

set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

LIBVIRT_STORAGE="/var/lib/libvirt/images/kthw"
GENERATED="$ROOT/cloud-init/generated"

[[ $# -eq 1 ]] || {
  echo "Usage: $0 <vm-name>"
  exit 1
}

VM="$1"

# LOG_DIR="$ROOT/logs/$VM"
#
# mkdir -p "$LOG_DIR"
#
# LOG_FILE="$LOG_DIR/destroy.log"
#
# exec > >(tee "$LOG_FILE") 2>&1
#
# echo "[INFO] Destroying $VM..."

############################################
# Stop the VM if it is running

if virsh domstate "$VM" &>/dev/null; then

  STATE=$(virsh domstate "$VM")

  if [[ "$STATE" != "shut off" ]]; then
    echo "[INFO] Shutting down..."

    virsh destroy "$VM"
  fi

  echo "[INFO] Removing libvirt definition..."

  virsh undefine "$VM"
fi

echo "[INFO] Removing disk..."

sudo rm -f "$LIBVIRT_STORAGE/$VM.qcow2"
sudo rm -f "$LIBVIRT_STORAGE/${VM}-seed.iso"

echo "[INFO] Removing cloud-init..."

rm -rf "$GENERATED/$VM"

echo "[INFO] Done."
