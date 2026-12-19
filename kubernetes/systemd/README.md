# Systemd Unit Files

These unit files are configured for the example cluster defined in
`cluster-inventory.yaml`.

If you use different infrastructure, update the following values before bootstrapping the cluster.

## etcd.service

- `--name`
- `--initial-cluster`
- `--initial-advertise-peer-urls`
- `--initial-cluster-token` (optional)

## kube-apiserver.service

- `--advertise-address`
- `--service-account-issuer`
- `--service-cluster-ip-range`
- `--etcd-servers` (if using multiple etcd members)

## kube-controller-manager.service

- `--cluster-cidr`
- `--service-cluster-ip-range`
- `--cluster-name`

The remaining unit files are generic and typically do not require changes.
