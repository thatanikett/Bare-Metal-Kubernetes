#!/usr/bin/env bash

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

INVENTORY="$PROJECT_DIR/cluster-inventory.yaml"
OUTPUT_DIR="$PROJECT_DIR/systemd/generated"

mkdir -p "$OUTPUT_DIR"

for HOST in $(yq -r '.nodes[].hostname' "$INVENTORY"); do

    SERVICE_FILE="$OUTPUT_DIR/${HOST}-pod-routes.service"

    {
        cat <<EOF
[Unit]
Description=Configure Kubernetes Pod Routes
Documentation=https://github.com/<YOUR_USERNAME>/Bare-Metal-Kubernetes
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
EOF

        yq -r '
            .nodes[]
            | select(.role == "worker")
            | "\(.hostname) \(.ip) \(.podCIDR)"
        ' "$INVENTORY" |
        while read -r DEST_HOST DEST_IP DEST_SUBNET; do
            [[ "$HOST" == "$DEST_HOST" ]] && continue

            echo "ExecStart=/usr/sbin/ip route replace ${DEST_SUBNET} via ${DEST_IP}"
        done

        cat <<EOF

RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
    } > "$SERVICE_FILE"

done

echo "Generated:"
ls -1 "$OUTPUT_DIR"
