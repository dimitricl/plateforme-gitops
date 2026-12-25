#!/bin/sh
# Renders every kustomization and checks it against the Kubernetes and CRD schemas.
set -eu
cd "$(dirname "$0")/.."
crds=https://raw.githubusercontent.com/datreeio/CRDs-catalog/949aa8790a8382b195262b7b0655f7c91989fb62
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
for dir in platform/sealed-secrets platform/argocd platform/cloudflared clusters/oracle/bootstrap apps/demo/k8s; do
    file=$out/$(echo "$dir" | tr / -).yaml
    # Some bases are downloaded: a network hiccup deserves another try.
    kubectl kustomize "$dir" > "$file" || { sleep 5; kubectl kustomize "$dir" > "$file"; } || { sleep 20; kubectl kustomize "$dir" > "$file"; }
done
cp clusters/oracle/apps/*.yaml "$out"
kubeconform -strict -summary -kubernetes-version 1.37.3 -skip CustomResourceDefinition \
    -schema-location default \
    -schema-location "$crds/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json" "$out"
