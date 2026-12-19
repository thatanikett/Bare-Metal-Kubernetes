---
aliases:
  - Make VMS on Bare Metal
  - Make VMS on Bare Metal using Linux Virtualization Stack
date: "2026-07-09"
---

# Make VMS on Bare Metal using Linux Virtualization Stack

## S1: Setup default libvirt NAT / eth0 linux bridge

### No Ethernet ?

Kubernetes the Hard Way expects each VM to have its own IP address. However, there's an important distinction:

- It does not require those IPs to be on your home LAN.
- It does require that the VMs can reach each other reliably and that you can SSH into them.

So your VMs can live on a private virtual network just fine.

##### Approach: libvirt NAT (default)

- Libvirt NAT is the default virtual network configuration in linux virt stack

> [!NOTE] NAT ?
> NAT (Network Address Translation) is a networking technique that allows ==multiple devices== on a private network, to ==share a single public IP address== to access the internet
>
> Competing techniques -> IPv6, CGNAT, VPNs, etc ...

- Now the host acts like a tiny router.
- Instead of your home router managing the VMs, libvirt manages them by assigning Static IPs

> [!NOTE] Assign Static IPs ?
>
> - libvirt runs a DHCP server, and give each VM an Static IP
>
>   - A **Static IP** address is a permanent, manually assigned IP address that does not change automatically.
>
>   - **DHCP (Dynamic Host Configuration Protocol) Server** is a network service that automatically assigns IP addresses and configuration settings to devices when they connect to a network
>
> `dnsmasq` --> dependency of libvirt, calls and manages a lightweight DHCP/DNS server

**How is this different from Linux Bridge with Ethernet approach ??**

In classic approach, The router thinks every VM is a real computer on your network.

## S2: Create a dedicated network for Cluster

```bash
mkdir -p ~/kubernetes-the-hard-way/libvirt
cd ~/kubernetes-the-hard-way/libvirt

nvim kthw.xml
```

```XML
<network>
  <name>kthw</name>

  <forward mode='nat'/>

  <bridge name='virbr-kthw' stp='on' delay='0'/>

  <ip address='10.200.0.1' netmask='255.255.255.0'>
    <dhcp>
      <range start='10.200.0.100' end='10.200.0.200'/>
    </dhcp>
  </ip>
</network>
```

Think of it like a Kubernetes manifest.

You don't manually create the network with dozens of commands. Instead, you describe the desired network in XML, and libvirt creates it.

. . .

## S3: Creating VMs

##### understanding the cloud images

`noble-server-cloudimg-amd64.img` is not an ISO, It's already an installed Ubuntu system.

- cloud image is a pre-installed, pre-configured virtual machine template that is ready to launch immediately.

- Unlike an ISO, which requires a lengthy manual installation, a cloud image instantly boots into a functioning OS.

- It uses a tool called **cloud-init** to automatically configure +==networking, SSH keys, and passwords on first boot==

> [!IMPORTANT] Cloud-init
>
> It as an automated provisioning/Bootstrapping tool.
>
> [Cloud-init](https://cloudinit.readthedocs.io/) is the industry-standard, open-source tool for ==automating the initial configuration== of cloud and virtual machines upon their very first boot
>
> Core dependency for Clouds VMs -> EC2, openstack etc ..
> Its like similar to AWS EC2 launch templates
>
> **How Cloud-init works ?**
>
> During a virtual machine's first boot,
>
> - it reads a ==YAML configuration== provided by the user and executes it, automatically setting up hostnames, user accounts, networking, and software packages
>
> - cloud-init/
>   ├── user-data
>   ├── meta-data
>   └── network-config

> [!WARNING]
> Incidents:
> - [[20260709-two-separate-libvirt-instances|Two separate libvirt instances]]
> - [[20260709-consolelogin-vs-sshlogin|Console Login vs SSH Login]]
> TODO: Libvirt nftables rule conflict eith docker iptables rule




