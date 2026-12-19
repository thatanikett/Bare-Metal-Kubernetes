---
aliases: []
date: "2026-07-12"
---

## Step 3

Run

```bash
chmod +x kubernetes/scripts/generate-pod-routes.sh

./kubernetes/scripts/generate-pod-routes.sh
```

You should get

```
kubernetes/systemd/generated/

control-0-pod-routes.service
worker-0-pod-routes.service
worker-1-pod-routes.service
```

---

## Step 4

Copy them

```bash
{
  scp kubernetes/systemd/generated/control-0-pod-routes.service \
      root@control-0:~/

  scp kubernetes/systemd/generated/worker-0-pod-routes.service \
      root@worker-0:~/

  scp kubernetes/systemd/generated/worker-1-pod-routes.service \
      root@worker-1:~/
}
```

---

## Step 5

On **every machine**

Example:

```bash
ssh root@worker-0
```

```bash
mv control-0-pod-routes.service \
   /etc/systemd/system/pod-routes.service
```

```bash
{
  systemctl daemon-reload
  systemctl enable pod-routes
  systemctl start pod-routes
}
```

## Step 6

```bash
systemctl status pod-routes
```

```bash
ip route
```

