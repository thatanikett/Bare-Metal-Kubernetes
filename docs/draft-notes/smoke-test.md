---
aliases: []
date: "2026-07-14"
---
## 1. Verify Encryption at Rest

Create a secret:

```bash
kubectl create secret generic bare-metal-kubernetes \
    --from-literal="mykey=mydata"
```

Verify it's encrypted inside etcd:

```bash
ssh root@control-0 \
'etcdctl get /registry/secrets/default/bare-metal-kubernetes | hexdump -C'
```

You should see something like:

```text
k8s:enc:aescbc:v1:key1
```

If you see your plaintext (`mydata`), encryption is **not** working.

---

# 2. Deploy NGINX

```bash
kubectl create deployment nginx \
    --image=nginx:latest
```

Verify:

```bash
kubectl get pods -l app=nginx
```

---

# 3. Port Forward

```bash
POD_NAME=$(kubectl get pod \
    -l app=nginx \
    -o jsonpath='{.items[0].metadata.name}')
```

```bash
kubectl port-forward "$POD_NAME" 8080:80
```

In another terminal:

```bash
curl -I http://127.0.0.1:8080
```

Stop the port-forward with `Ctrl+C`.

---

# 4. Logs

```bash
kubectl logs "$POD_NAME"
```

---

# 5. Exec

```bash
kubectl exec -it "$POD_NAME" -- nginx -v
```

---

# 6. NodePort Service

```bash
kubectl expose deployment nginx \
    --type=NodePort \
    --port=80
```

Retrieve the port:

```bash
NODE_PORT=$(kubectl get svc nginx \
    -o jsonpath='{.spec.ports[0].nodePort}')
```

Retrieve the node:

```bash
NODE_NAME=$(kubectl get pod \
    -l app=nginx \
    -o jsonpath='{.items[0].spec.nodeName}')
```

Access it:

```bash
curl -I "http://${NODE_NAME}:${NODE_PORT}"
```

or, if your local DNS for `worker-0` and `worker-1` isn't configured on the machine making the request, use the worker's IP:

```bash
kubectl get nodes -o wide
```

then:

```bash
curl -I http://<worker-ip>:${NODE_PORT}
```


