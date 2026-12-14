#!/bin/bash
# Run once before applying the Argo CD apps. Never commit real secrets.
set -euo pipefail
NS=taskflow
kubectl create namespace $NS --dry-run=client -o yaml | kubectl apply -f -
for s in auth task; do
  kubectl -n $NS create secret generic $s-db-secret \
    --from-literal=username=taskflow \
    --from-literal=password="$(openssl rand -hex 16)"
done
kubectl -n $NS create secret generic jwt-secret \
  --from-literal=JWT_SECRET="$(openssl rand -hex 32)"
