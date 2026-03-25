#!/usr/bin/env bash
set -euo pipefail

# Configuration via environment variables
REDIS_HOST="${REDIS_HOST:?REDIS_HOST is required}"
REDIS_PORT="${REDIS_PORT:-10000}"
REDIS_PASSWORD="${REDIS_PASSWORD:-}"
BENCHMARK_MODE="${BENCHMARK_MODE:-setget}"
THREADS="${THREADS:-4}"
CLIENTS="${CLIENTS:-50}"
PIPELINE="${PIPELINE:-10}"
DATA_SIZE="${DATA_SIZE:-256}"
TEST_TIME="${TEST_TIME:-120}"
RATIO="${RATIO:-1:10}"
KEY_PATTERN="${KEY_PATTERN:-G:G}"
KEY_MINIMUM="${KEY_MINIMUM:-1}"
KEY_MAXIMUM="${KEY_MAXIMUM:-10000000}"

RESULTS_FILE="/tmp/results.json"

# Base arguments
ARGS=(
  --server="${REDIS_HOST}"
  --port="${REDIS_PORT}"
  --tls
  --tls-skip-verify
  --threads="${THREADS}"
  --clients="${CLIENTS}"
  --pipeline="${PIPELINE}"
  --test-time="${TEST_TIME}"
  --json-out-file="${RESULTS_FILE}"
  --key-minimum="${KEY_MINIMUM}"
  --key-maximum="${KEY_MAXIMUM}"
  --print-percentiles="50,90,99,99.9"
)

# Auth
if [[ -n "${REDIS_PASSWORD}" ]]; then
  ARGS+=(--authenticate="${REDIS_PASSWORD}")
fi

if [[ "${BENCHMARK_MODE}" == "setget" ]]; then
  echo "=== Running SET/GET benchmark ==="
  ARGS+=(
    --data-size="${DATA_SIZE}"
    --ratio="${RATIO}"
    --key-pattern="${KEY_PATTERN}"
  )
elif [[ "${BENCHMARK_MODE}" == "hset" ]]; then
  echo "=== Running HSET/HGET benchmark ==="
  # Generate a 256-byte value string
  VALUE=$(head -c "${DATA_SIZE}" /dev/urandom | base64 | head -c "${DATA_SIZE}")
  ARGS+=(
    --command="HSET __key__ field ${VALUE}"
    --command-key-pattern=G
    --command-ratio=1
    --command="HGET __key__ field"
    --command-key-pattern=G
    --command-ratio=10
  )
else
  echo "ERROR: Unknown BENCHMARK_MODE '${BENCHMARK_MODE}'. Use 'setget' or 'hset'."
  exit 1
fi

echo "Starting memtier_benchmark with:"
echo "  Host: ${REDIS_HOST}:${REDIS_PORT}"
echo "  Mode: ${BENCHMARK_MODE}"
echo "  Threads: ${THREADS}, Clients: ${CLIENTS}, Pipeline: ${PIPELINE}"
echo "  Data Size: ${DATA_SIZE}B, Test Time: ${TEST_TIME}s"
echo ""

memtier_benchmark "${ARGS[@]}"

echo ""
echo "=== Benchmark Complete ==="

# Output JSON results to stdout for log collection
if [[ -f "${RESULTS_FILE}" ]]; then
  echo "=== JSON_RESULTS_START ==="
  cat "${RESULTS_FILE}"
  echo ""
  echo "=== JSON_RESULTS_END ==="
fi
