#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

ACR_LOGIN_SERVER="${ACR_LOGIN_SERVER:?ACR_LOGIN_SERVER must be set}"

# Substitute the ACR login server into job manifests
substitute_and_apply() {
  local file="$1"
  local job_name="$2"

  echo ">>> Deleting previous job '${job_name}' if exists..."
  kubectl delete job "${job_name}" --ignore-not-found

  echo ">>> Applying ${file}..."
  sed "s|\${ACR_LOGIN_SERVER}|${ACR_LOGIN_SERVER}|g" "${file}" | kubectl apply -f -
}

wait_for_job() {
  local job_name="$1"
  local timeout="${2:-300}"

  echo ">>> Waiting for job '${job_name}' to complete (timeout: ${timeout}s)..."
  if kubectl wait --for=condition=complete "job/${job_name}" --timeout="${timeout}s"; then
    echo "    Job '${job_name}' completed successfully."
  else
    echo "    WARNING: Job '${job_name}' did not complete within ${timeout}s."
    echo "    Checking pod status..."
    kubectl get pods -l "app=memtier-bench" -o wide
    return 1
  fi
}

# Run SET/GET benchmark
echo "============================================"
echo "  Phase 1: SET/GET Benchmark"
echo "============================================"
substitute_and_apply "${PROJECT_DIR}/k8s/job-setget.yaml" "memtier-setget"
wait_for_job "memtier-setget" 600

echo ""

# Run HSET/HGET benchmark
echo "============================================"
echo "  Phase 2: HSET/HGET Benchmark"
echo "============================================"
substitute_and_apply "${PROJECT_DIR}/k8s/job-hset.yaml" "memtier-hset"
wait_for_job "memtier-hset" 600
