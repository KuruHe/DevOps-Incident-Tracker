#!/usr/bin/env bash
# Points k8s/overlays/prod at the images for one commit.
#   scripts/bump-image-tag.sh <ghcr-owner> <tag>
# ArgoCD notices the change in Git and rolls it out.
set -euo pipefail

owner=${1:?usage: bump-image-tag.sh <ghcr-owner> <tag>}
tag=${2:?usage: bump-image-tag.sh <ghcr-owner> <tag>}
file="$(dirname "$0")/../k8s/overlays/prod/kustomization.yaml"

sed -i -E \
    -e "s#(newName: ghcr.io/)[^/]+(/pulse-)#\1${owner}\2#" \
    -e "s#(newTag: ).*#\1${tag}#" \
    "$file"
echo "k8s/overlays/prod now uses ghcr.io/${owner}/pulse-*:${tag}"
