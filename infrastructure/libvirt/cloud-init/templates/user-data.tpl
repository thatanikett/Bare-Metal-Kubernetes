#cloud-config

# Machine identity
hostname: __HOSTNAME__

# Enable the root account.
#
# Debian already creates the root user.
# We simply allow SSH key authentication for it.
disable_root: false

# Disable ALL password authentication.
#
# Only SSH keys can be used.
ssh_pwauth: false



# Create the administrative user.
#
# This user is mainly for recovery,
# debugging and day-to-day administration.
users:
  - name: aniket
    groups:
      - sudo
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - __CLUSTER_PUBLIC_KEY__



# Install the host's public key for root.
#
# This allows the provisioning host
# to SSH directly as root.
write_files:
  - path: /root/.ssh/authorized_keys
    owner: root:root
    permissions: "0600"
    content: |
     __CLUSTER_PUBLIC_KEY__



# Install packages required by libvirt.
package_update: true

packages:
  - qemu-guest-agent




# Configure OpenSSH.
#
# Root login is allowed ONLY using SSH keys.
# Password login is disabled completely.
runcmd:
  - sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config
  - sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
  - systemctl restart ssh


