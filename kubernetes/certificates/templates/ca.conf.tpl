[req]
distinguished_name = req_distinguished_name
prompt             = no
x509_extensions    = ca_x509_extensions

[ca_x509_extensions]
basicConstraints = CA:TRUE
keyUsage         = cRLSign, keyCertSign

[req_distinguished_name]
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad
CN = Bare-Metal Kubernetes CA

###########################################################
# Admin
###########################################################

[admin]
distinguished_name = admin_distinguished_name
prompt             = no
req_extensions     = default_req_extensions

[admin_distinguished_name]
CN = admin
O  = system:masters

###########################################################
# Service Accounts
###########################################################

[service-accounts]
distinguished_name = service-accounts_distinguished_name
prompt             = no
req_extensions     = default_req_extensions

[service-accounts_distinguished_name]
CN = service-accounts

###########################################################
# Worker-0
###########################################################

[worker-0]
distinguished_name = worker-0_distinguished_name
prompt             = no
req_extensions     = worker-0_req_extensions

[worker-0_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth, serverAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client
nsComment            = "Worker-0 Certificate"
subjectAltName       = DNS:worker-0,IP:127.0.0.1
subjectKeyIdentifier = hash

[worker-0_distinguished_name]
CN = system:node:worker-0
O  = system:nodes
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad

###########################################################
# Worker-1
###########################################################

[worker-1]
distinguished_name = worker-1_distinguished_name
prompt             = no
req_extensions     = worker-1_req_extensions

[worker-1_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth, serverAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client
nsComment            = "Worker-1 Certificate"
subjectAltName       = DNS:worker-1,IP:127.0.0.1
subjectKeyIdentifier = hash

[worker-1_distinguished_name]
CN = system:node:worker-1
O  = system:nodes
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad

###########################################################
# Kube Proxy
###########################################################

[kube-proxy]
distinguished_name = kube-proxy_distinguished_name
prompt             = no
req_extensions     = kube-proxy_req_extensions

[kube-proxy_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth, serverAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client
nsComment            = "Kube Proxy Certificate"
subjectAltName       = DNS:kube-proxy,IP:127.0.0.1
subjectKeyIdentifier = hash

[kube-proxy_distinguished_name]
CN = system:kube-proxy
O  = system:node-proxier
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad

###########################################################
# Controller Manager
###########################################################

[kube-controller-manager]
distinguished_name = kube-controller-manager_distinguished_name
prompt             = no
req_extensions     = kube-controller-manager_req_extensions

[kube-controller-manager_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth, serverAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client
nsComment            = "Kube Controller Manager Certificate"
subjectAltName       = DNS:kube-controller-manager,IP:127.0.0.1
subjectKeyIdentifier = hash

[kube-controller-manager_distinguished_name]
CN = system:kube-controller-manager
O  = system:kube-controller-manager
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad

###########################################################
# Scheduler
###########################################################

[kube-scheduler]
distinguished_name = kube-scheduler_distinguished_name
prompt             = no
req_extensions     = kube-scheduler_req_extensions

[kube-scheduler_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth, serverAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client
nsComment            = "Kube Scheduler Certificate"
subjectAltName       = DNS:kube-scheduler,IP:127.0.0.1
subjectKeyIdentifier = hash

[kube-scheduler_distinguished_name]
CN = system:kube-scheduler
O  = system:kube-scheduler
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad

###########################################################
# API Server
###########################################################

[kube-api-server]
distinguished_name = kube-api-server_distinguished_name
prompt             = no
req_extensions     = kube-api-server_req_extensions

[kube-api-server_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth, serverAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client, server
nsComment            = "Kube API Server Certificate"
subjectAltName       = @kube-api-server_alt_names
subjectKeyIdentifier = hash

[kube-api-server_alt_names]
IP.0  = 127.0.0.1
IP.1  = ${SERVICE_CLUSTER_IP}
IP.2 = ${CONTROL_PLANE_IP}


DNS.0 = kubernetes
DNS.1 = kubernetes.default
DNS.2 = kubernetes.default.svc
DNS.3 = kubernetes.default.svc.cluster
DNS.4 = kubernetes.default.svc.cluster.local
DNS.5 = ${CONTROL_PLANE_HOSTNAME}
DNS.6 = ${CONTROL_PLANE_FQDN}
DNS.7 = ${API_ENDPOINT}

[kube-api-server_distinguished_name]
CN = kubernetes
C  = IN
ST = Uttar Pradesh
L  = Ghaziabad

###########################################################
# Default Extensions
###########################################################

[default_req_extensions]
basicConstraints     = CA:FALSE
extendedKeyUsage     = clientAuth
keyUsage             = critical, digitalSignature, keyEncipherment
nsCertType           = client
nsComment            = "Admin Client Certificate"
subjectKeyIdentifier = hash
