#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Configuration
RESOURCE_GROUP="${RESOURCE_GROUP:-redisbench-rg}"
LOCATION="${LOCATION:-swedencentral}"
BASE_NAME="${BASE_NAME:-redisbench}"

echo "============================================"
echo "  Redis Benchmark - Full Deployment"
echo "============================================"
echo "Resource Group: ${RESOURCE_GROUP}"
echo "Location:       ${LOCATION}"
echo "Base Name:      ${BASE_NAME}"
echo ""

# 1. Create Resource Group
echo ">>> Creating resource group..."
az group create \
  --name "${RESOURCE_GROUP}" \
  --location "${LOCATION}" \
  --output none

# 2. Deploy Infrastructure (Bicep)
echo ">>> Deploying infrastructure (this may take 15-30 minutes for Redis)..."
az deployment group create \
  --resource-group "${RESOURCE_GROUP}" \
  --template-file "${PROJECT_DIR}/infra/main.bicep" \
  --parameters "${PROJECT_DIR}/infra/parameters.bicepparam" \
  --parameters baseName="${BASE_NAME}" location="${LOCATION}" \
  --output none

echo ">>> Fetching deployment outputs..."
DEPLOY_OUTPUT=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name main \
  --query 'properties.outputs' \
  --output json)

ACR_NAME=$(echo "${DEPLOY_OUTPUT}" | jq -r '.acrName.value')
ACR_LOGIN_SERVER=$(echo "${DEPLOY_OUTPUT}" | jq -r '.acrLoginServer.value')
AKS_NAME=$(echo "${DEPLOY_OUTPUT}" | jq -r '.aksName.value')
REDIS_HOST=$(echo "${DEPLOY_OUTPUT}" | jq -r '.redisHostName.value')

echo "  ACR:        ${ACR_LOGIN_SERVER}"
echo "  AKS:        ${AKS_NAME}"
echo "  Redis Host: ${REDIS_HOST}"

# 3. Build Container Image
echo ""
echo ">>> Building container image via ACR build task..."
"${SCRIPT_DIR}/build-image.sh" "${ACR_NAME}" "${PROJECT_DIR}/container"

# 4. Get AKS Credentials
echo ""
echo ">>> Getting AKS credentials..."
az aks get-credentials \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${AKS_NAME}" \
  --overwrite-existing

# 5. Get Redis Access Key
echo ">>> Fetching Redis access key..."
REDIS_NAME="${BASE_NAME}-redis"
REDIS_KEY=$(az redisenterprise database list-keys \
  --resource-group "${RESOURCE_GROUP}" \
  --cluster-name "${REDIS_NAME}" \
  --query 'primaryKey' \
  --output tsv)

# 6. Create K8s ConfigMap and Secret
echo ">>> Creating Kubernetes config..."
kubectl delete configmap bench-config --ignore-not-found
kubectl create configmap bench-config \
  --from-literal=REDIS_HOST="${REDIS_HOST}"

kubectl delete secret bench-secret --ignore-not-found
kubectl create secret generic bench-secret \
  --from-literal=REDIS_PASSWORD="${REDIS_KEY}"

# 7. Run Benchmarks
echo ""
echo ">>> Running benchmarks..."
export ACR_LOGIN_SERVER
"${SCRIPT_DIR}/run-benchmark.sh"

# 8. Collect Results
echo ""
"${SCRIPT_DIR}/collect-results.sh"

echo ""
echo "============================================"
echo "  Deployment & Benchmark Complete!"
echo "============================================"
