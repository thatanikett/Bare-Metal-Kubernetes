#!/usr/bin/env bash

set -Eeuo pipefail

printf "%-12s %-12s %-16s\n" \
  "NAME" \
  "STATE" \
  "IP"

echo "------------------------------------------------"

for vm in $(virsh list --all --name); do

  STATE=$(virsh domstate "$vm")

  IP=$(
    virsh domifaddr "$vm" \
      --source lease 2>/dev/null |
      awk '/ipv4/ {print $4}' |
      cut -d/ -f1
  )

  [[ -z "$IP" ]] && IP="-"

  printf "%-12s %-12s %-16s\n" \
    "$vm" \
    "$STATE" \
    "$IP"

done
