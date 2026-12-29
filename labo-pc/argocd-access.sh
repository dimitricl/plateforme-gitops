#!/bin/sh
# Run as root on the lab's k3s server. Gives Argo CD an account limited to the "demo" namespace, then prints the Secret
# that declares this cluster to Argo CD. That output holds a token: pipe it to the other cluster, never to a screen or a file.
set -eu
[ ! -t 1 ] || { echo "The output holds a token: pipe it, see docs/exploitation.md" >&2; exit 1; }
[ -f /var/lib/rancher/k3s/server/node-token ] && [ "$(uname -m)" = x86_64 ] || { echo "Not the k3s server of the lab" >&2; exit 1; }
address=$(sed -n 's/^node-ip: //p' /etc/rancher/k3s/config.yaml)
[ -n "$address" ] || { echo "No node-ip in the k3s configuration" >&2; exit 1; }

k3s kubectl apply -f - >&2 <<'EOF'
apiVersion: v1
kind: Namespace
metadata:
  name: demo
  labels: {pod-security.kubernetes.io/enforce: restricted}
---
# Same limits as on the server.
apiVersion: v1
kind: ResourceQuota
metadata: {name: quota, namespace: demo}
spec:
  hard:
    pods: "3"
    requests.cpu: 30m
    requests.memory: 96Mi
    limits.cpu: 600m
    limits.memory: 192Mi
    persistentvolumeclaims: "0"
    services.nodeports: "0"
    services.loadbalancers: "0"
---
apiVersion: v1
kind: ServiceAccount
metadata: {name: argocd, namespace: demo}
automountServiceAccountToken: false
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata: {name: argocd, namespace: demo}
rules:
  - {apiGroups: [apps], resources: [deployments], verbs: [get, list, watch, create, update, patch, delete]}
  - {apiGroups: [""], resources: [services, configmaps], verbs: [get, list, watch, create, update, patch, delete]}
  - {apiGroups: [networking.k8s.io], resources: [networkpolicies], verbs: [get, list, watch, create, update, patch, delete]}
  - {apiGroups: [apps], resources: [replicasets], verbs: [get, list, watch]}
  - {apiGroups: [""], resources: [pods], verbs: [get, list, watch]}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata: {name: argocd, namespace: demo}
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: argocd}
subjects: [{kind: ServiceAccount, name: argocd, namespace: demo}]
---
# Kubernetes fills it with a token that does not expire. Deleting this Secret revokes it.
apiVersion: v1
kind: Secret
metadata:
  name: argocd-token
  namespace: demo
  annotations: {kubernetes.io/service-account.name: argocd}
type: kubernetes.io/service-account-token
EOF

field() { k3s kubectl -n demo get secret argocd-token -o "jsonpath={.data.$1}"; }
tries=0
until [ -n "$(field token)" ]; do
  tries=$((tries + 1)); [ $tries -le 30 ] || { echo "Kubernetes made no token" >&2; exit 1; }
  sleep 1
done
token=$(field token | base64 -d)
ca=$(field 'ca\.crt')
cat <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: cluster-labo
  namespace: argocd
  labels: {argocd.argoproj.io/secret-type: cluster}
stringData:
  name: labo
  server: https://$address:6443
  namespaces: demo
  clusterResources: "false"
  config: '{"bearerToken":"$token","tlsClientConfig":{"insecure":false,"caData":"$ca"}}'
EOF
