# Architecture

## Host

- Arch Linux
- KVM
- QEMU
- libvirt

## Virtual Network

```FlowChart
Internet
    │
Host Wi-Fi
    │
libvirt NAT
    │
10.200.0.0/24
    │
├── jumpbox
├── control-0
├── worker-0
└── worker-1
```
