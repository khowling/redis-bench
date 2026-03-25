#!/usr/bin/env bash
set -euo pipefail

echo "============================================"
echo "  Collecting Benchmark Results"
echo "============================================"

collect_job_results() {
  local job_name="$1"
  local mode="$2"

  echo ""
  echo "--- ${mode} Results (${job_name}) ---"
  echo ""

  PODS=$(kubectl get pods -l "job-name=${job_name}" -o jsonpath='{.items[*].metadata.name}')

  if [[ -z "${PODS}" ]]; then
    echo "  No pods found for job ${job_name}"
    return 1
  fi

  local total_ops=0
  local total_hits=0
  local total_misses=0
  local pod_count=0
  local latency_sum_p50=0
  local latency_sum_p99=0
  local latency_sum_p999=0

  for pod in ${PODS}; do
    echo "  Pod: ${pod}"

    # Extract JSON results from logs
    JSON=$(kubectl logs "${pod}" | sed -n '/JSON_RESULTS_START/,/JSON_RESULTS_END/p' | grep -v 'JSON_RESULTS')

    if [[ -z "${JSON}" ]]; then
      echo "    WARNING: No JSON results found in pod logs"
      echo "    --- Raw output (last 20 lines) ---"
      kubectl logs "${pod}" | tail -20
      echo "    ---"
      continue
    fi

    # Parse totals from JSON
    OPS=$(echo "${JSON}" | jq -r '."ALL STATS".Totals."Ops/sec"' 2>/dev/null || echo "0")
    HITS=$(echo "${JSON}" | jq -r '."ALL STATS".Totals.Hits' 2>/dev/null || echo "0")
    MISSES=$(echo "${JSON}" | jq -r '."ALL STATS".Totals.Misses' 2>/dev/null || echo "0")
    P50=$(echo "${JSON}" | jq -r '."ALL STATS".Totals."Percentile Latencies"."p50.00"' 2>/dev/null || echo "0")
    P99=$(echo "${JSON}" | jq -r '."ALL STATS".Totals."Percentile Latencies"."p99.00"' 2>/dev/null || echo "0")
    P999=$(echo "${JSON}" | jq -r '."ALL STATS".Totals."Percentile Latencies"."p99.90"' 2>/dev/null || echo "0")

    echo "    Ops/sec: ${OPS}"
    echo "    p50: ${P50}ms  p99: ${P99}ms  p99.9: ${P999}ms"

    total_ops=$(echo "${total_ops} + ${OPS}" | bc 2>/dev/null || echo "${total_ops}")
    latency_sum_p50=$(echo "${latency_sum_p50} + ${P50}" | bc 2>/dev/null || echo "${latency_sum_p50}")
    latency_sum_p99=$(echo "${latency_sum_p99} + ${P99}" | bc 2>/dev/null || echo "${latency_sum_p99}")
    latency_sum_p999=$(echo "${latency_sum_p999} + ${P999}" | bc 2>/dev/null || echo "${latency_sum_p999}")
    pod_count=$((pod_count + 1))
  done

  echo ""
  echo "============================================"
  echo "  AGGREGATE ${mode} RESULTS (${pod_count} pods)"
  echo "============================================"
  echo "  Total Ops/sec:  ${total_ops}"

  if [[ ${pod_count} -gt 0 ]]; then
    avg_p50=$(echo "scale=3; ${latency_sum_p50} / ${pod_count}" | bc 2>/dev/null || echo "N/A")
    avg_p99=$(echo "scale=3; ${latency_sum_p99} / ${pod_count}" | bc 2>/dev/null || echo "N/A")
    avg_p999=$(echo "scale=3; ${latency_sum_p999} / ${pod_count}" | bc 2>/dev/null || echo "N/A")
    echo "  Avg p50:        ${avg_p50}ms"
    echo "  Avg p99:        ${avg_p99}ms"
    echo "  Avg p99.9:      ${avg_p999}ms"
  fi
  echo "============================================"
}

collect_job_results "memtier-setget" "SET/GET"
collect_job_results "memtier-hset" "HSET/HGET"
