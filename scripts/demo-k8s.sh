#!/usr/bin/env bash
# Demonstrates scaling, a rolling update and a rollback on the running cluster.
#   scripts/demo-k8s.sh [new-frontend-image]
# With no argument it re-tags the running frontend image to simulate a new release (kind only).
# Under ArgoCD self-heal, pause auto-sync first (or the manual change is reverted):
#   kubectl -n argocd patch app pulse --type merge -p '{"spec":{"syncPolicy":null}}'
set -euo pipefail
ns=pulse
k="kubectl -n $ns"
step() { printf '\n== %s ==\n' "$*"; }

step "1. Scaling: backend 2 -> 4 -> 2"
$k scale deploy/backend --replicas=4
$k rollout status deploy/backend --timeout=120s
$k get deploy backend
$k scale deploy/backend --replicas=2
$k rollout status deploy/backend --timeout=120s

step "2. Rolling update: frontend to a new image"
current=$($k get deploy frontend -o jsonpath='{.spec.template.spec.containers[0].image}')
new=${1:-}
if [ -z "$new" ]; then
    new="${current%%:*}:v2"
    docker tag "$current" "$new"
    kind load docker-image "$new" --name "${KIND_CLUSTER:-pulse}" >/dev/null
fi
echo "current: $current"
echo "new:     $new"
$k set image deploy/frontend frontend="$new"
$k rollout status deploy/frontend --timeout=120s
$k rollout history deploy/frontend

step "3. Rollback"
$k rollout undo deploy/frontend
$k rollout status deploy/frontend --timeout=120s
echo "image is back to: $($k get deploy frontend -o jsonpath='{.spec.template.spec.containers[0].image}')"
$k get pods -l app=frontend
