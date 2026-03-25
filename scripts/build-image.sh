#!/usr/bin/env bash
set -euo pipefail

ACR_NAME="${1:?Usage: build-image.sh <acr-name> <context-dir>}"
CONTEXT_DIR="${2:?Usage: build-image.sh <acr-name> <context-dir>}"

echo "Building image in ACR: ${ACR_NAME}"
az acr build \
  --registry "${ACR_NAME}" \
  --image memtier-bench:latest \
  --platform linux/amd64 \
  "${CONTEXT_DIR}"

echo "Image built and pushed: ${ACR_NAME}.azurecr.io/memtier-bench:latest"
