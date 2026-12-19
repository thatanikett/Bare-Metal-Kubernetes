---
aliases:
  - Why does etcd use the API server certificate?
date: "2026-07-12"
---

## Step 2 — SSH into the controller

```bash
ssh root@control-0
```

Everything below runs on **control-0**.

---

## Step 3 — Install the binaries

```bash
mv etcd etcdctl /usr/local/bin/
```

Verify:

```bash
{
  which etcd
  which etcdctl
}
```

Expected:

```text
/usr/local/bin/etcd
/usr/local/bin/etcdctl
```

---

## Step 4 — Create the etcd directories

```bash
{
  mkdir -p /etc/etcd
  mkdir -p /var/lib/etcd
  chmod 700 /var/lib/etcd
}
```

Verify:

```bash
ls -ld /etc/etcd /var/lib/etcd
```

---

## Step 5 — Copy the certificates

This is where your earlier certificate distribution pays off.

Move the required certificates into place:

```bash
{
  cp \
    ca.crt \
    kube-api-server.crt \
    kube-api-server.key \
    /etc/etcd/
}
```

Verify:

```bash
ls -l /etc/etcd
```

Expected:

```text
ca.crt
kube-api-server.crt
kube-api-server.key
```

---

# Why does etcd use the API server certificate?

This often confuses people.

The API server is the **client** of etcd.

When the API server connects to etcd over TLS, it presents the `kube-api-server.crt` certificate as its client identity.

So etcd needs:

- the CA certificate (to trust the client)
- the API server certificate
- the API server private key

Later, the `etcd.service` file will reference these.

---

## Step 6 — Install the systemd unit

```bash
mv etcd.service /etc/systemd/system/
```

```bash
{
	systemctl daemon-reload
	systemctl enable etcd
	systemctl start etcd
}
```


## Verification

List the etcd cluster members:

```bash
etcdctl member list
```

```text
6702b0a34e2cfd39, started, controller, http://127.0.0.1:2380, http://127.0.0.1:2379, false
```


