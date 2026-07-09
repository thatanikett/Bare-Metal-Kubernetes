#cloud-config

hostname: __HOSTNAME__

users:
  - name: aniket
    groups:
      - sudo
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - __SSH_KEY__

package_update: true

packages:
  - qemu-guest-agent
