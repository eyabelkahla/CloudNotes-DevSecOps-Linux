#!/usr/bin/env bash
# Fabrique un kubeconfig à droits limités pour le pipeline (compte de service cicd/ci-deployer).
# Usage : bash platform/make-ci-kubeconfig.sh > ci-kubeconfig.yaml
# Le fichier produit est un SECRET : il est exclu de Git (.gitignore) et donné à Jenkins (credential kubeconfig-ci).
set -euo pipefail
CLUSTER=${CLUSTER:-devsecops}
DIR="$(cd "$(dirname "$0")" && pwd)"

kubectl apply -f "$DIR/rbac-ci.yaml" >/dev/null
TOKEN=$(kubectl -n cicd create token ci-deployer --duration=720h)
CA=$(kubectl config view --raw \
  -o jsonpath="{.clusters[?(@.name==\"kind-$CLUSTER\")].cluster.certificate-authority-data}")

if [ -z "$CA" ]; then
  echo "Contexte kind-$CLUSTER introuvable : le cluster existe-t-il ? (kind get clusters)" >&2
  exit 1
fi

cat <<EOF
apiVersion: v1
kind: Config
clusters:
  - name: $CLUSTER
    cluster:
      server: https://$CLUSTER-control-plane:6443
      certificate-authority-data: $CA
users:
  - name: ci-deployer
    user:
      token: $TOKEN
contexts:
  - name: ci
    context:
      cluster: $CLUSTER
      user: ci-deployer
current-context: ci
EOF
