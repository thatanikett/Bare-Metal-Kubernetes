#!/usr/bin/env bash

set -Eeuo pipefail

[[ $# -eq 1 ]] || {
    echo "Usage: $0 <vm-name>"
    exit 1
}

VM="$1"

DIR="$(cd "$(dirname "$0")" && pwd)"

"$DIR/destroy-vm.sh" "$VM"

"$DIR/create-vm.sh" "$VM"
