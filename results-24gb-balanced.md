# Benchmark Results — Azure Managed Redis 24GB Balanced (B20)

**Date:** 2026-03-25
**Region:** Sweden Central
**Redis SKU:** Balanced_B20 (24 GB, EnterpriseCluster policy, TLS enabled)

---

## Summary

| Benchmark | Total Ops/sec | Avg p50 | Avg p99 | Avg p99.9 | Peak Server Load |
|-----------|--------------|---------|---------|-----------|-----------------|
| **SET/GET** | **718,081** | 10.8ms | 20.0ms | 29.3ms | 86% |
| **HSET/HGET** | **709,748** | 11.0ms | 19.9ms | 29.4ms | 85% |

---

## Test Infrastructure

| Component | Configuration |
|-----------|---------------|
| **Redis** | Azure Managed Redis Balanced_B20 (24 GB), EnterpriseCluster, TLS, port 10000 |
| **AKS Node VM** | Standard_D4s_v5 (4 vCPU, 16 GB RAM, accelerated networking) |
| **Benchmark Pods** | 4 replicas (1 per node), host networking, pod anti-affinity |
| **Container** | memtier_benchmark built from source (debian:bookworm-slim) |
| **Network** | Same VNet, private endpoint, no public internet path |

---

## Test Parameters

### SET/GET Command

```
memtier_benchmark \
  --server=redisbench2-redis.swedencentral.redis.azure.net \
  --port=10000 \
  --tls --tls-skip-verify \
  --authenticate=<REDIS_KEY> \
  --threads=4 \
  --clients=50 \
  --pipeline=10 \
  --data-size=256 \
  --ratio=1:10 \
  --key-pattern=G:G \
  --key-minimum=1 \
  --key-maximum=10000000 \
  --test-time=120 \
  --print-percentiles=50,90,99,99.9 \
  --json-out-file=/tmp/results.json
```

### HSET/HGET Command

```
memtier_benchmark \
  --server=redisbench2-redis.swedencentral.redis.azure.net \
  --port=10000 \
  --tls --tls-skip-verify \
  --authenticate=<REDIS_KEY> \
  --threads=4 \
  --clients=50 \
  --pipeline=10 \
  --key-minimum=1 \
  --key-maximum=10000000 \
  --test-time=120 \
  --command='HSET __key__ field <256B_VALUE>' --command-key-pattern=G --command-ratio=1 \
  --command='HGET __key__ field' --command-key-pattern=G --command-ratio=10 \
  --print-percentiles=50,90,99,99.9 \
  --json-out-file=/tmp/results.json
```

### Parameter Summary

| Parameter | Value | Description |
|-----------|-------|-------------|
| Threads per pod | 4 | Matches vCPU count |
| Clients per thread | 50 | 200 connections per pod |
| Total connections | 800 | 4 pods × 200 |
| Pipeline depth | 10 | Commands pipelined per round-trip |
| Payload size | 256 bytes | Data value size |
| Write:Read ratio | 1:10 | 10% writes, 90% reads |
| Key pattern | G:G (Gaussian) | SET and GET both use Gaussian distribution |
| Keyspace | 1 – 10,000,000 | 10M possible keys |
| Test duration | 120 seconds | Per benchmark phase |
| TLS | Enabled | Required by Azure Managed Redis |
| Port | 10000 | Azure Managed Redis Enterprise port |

---

## Redis Server Metrics (during benchmark)

### Peak Metrics (during load)

| Metric | Avg (under load) | Peak | Idle |
|--------|-----------------|------|------|
| **Server Load** | 44–47% | **86%** | 5–6% |
| **CPU (percentProcessorTime)** | 44–47% | **86%** | 5–6% |
| **Operations/sec** | 709,470–725,622 | **735,648** | 20 |
| **Connected Clients** | 400–401 | **801** | 5 |
| **Used Memory** | ~446 MB | **446 MB** (1% of 24 GB) | 20 MB |
| **Memory Utilisation** | 1% | **1%** | 0% |
| **Cache Read** | 60–73 MB/s | **121 MB/s** | 0.3 MB/s |
| **Cache Write** | 16–35 MB/s | **69 MB/s** | 0.3 MB/s |
| **Cache Latency (server-side)** | 3,871–3,956 μs | **3,996 μs** | — |
| **Total Keys** | 10,457 | **10,457** | 0 |
| **Cache Hits/sec** | 1,138–1,262 | **1,269** | 0 |
| **Cache Misses/sec** | 648,117–649,946 | **651,269** | 0 |

### Server Load Timeline

```
Time (UTC)    Ops/sec    Server Load (avg/max)   Connections
───────────   ─────────  ─────────────────────   ───────────
13:42         20         6% / 6%                 5
13:43         69,025     13% / 37%               205        ← SET/GET ramp-up
13:44         735,648    47% / 86%               801        ← SET/GET peak
13:45         709,902    47% / 86%               801        ← SET/GET sustained
13:46         720,554    44% / 84%               801        ← HSET/HGET phase
13:47         719,737    45% / 85%               801        ← HSET/HGET sustained
13:48         28         13% / 38%               5          ← cooldown
13:49         22         6% / 7%                 5          ← idle
```

> **Note:** Server load peaked at 86% — there is headroom to push further with more clients or higher pipeline depth. The 801 connected clients figure represents the max across both shards (400 per shard from the 4 pods × 200 connections each, plus internal connections).

---

## SET/GET — Per-Replica Detail

### Replica 1: memtier-setget-cbs5q (node: vmss000002)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **185,757.94** |
| KB/sec | 11,650.36 |
| Hits/sec | 164.66 |
| Misses/sec | 168,705.50 |
| Avg Latency | 10.0ms |
| p50 | 10.495ms |
| p90 | 14.207ms |
| p99 | 19.455ms |
| p99.9 | 29.439ms |

| Operation | Ops/sec | KB/sec | Avg Latency | p50 | p99 | p99.9 |
|-----------|---------|--------|-------------|-----|-----|-------|
| SET | 16,887.79 | 5,013.45 | 10.756ms | 10.495ms | 19.455ms | 29.439ms |
| GET | 168,870.16 | 6,636.92 | 10.756ms | 10.495ms | 19.455ms | 29.439ms |

### Replica 2: memtier-setget-j9n46 (node: vmss000000)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **175,548.00** |
| KB/sec | 11,012.39 |
| Hits/sec | 164.93 |
| Misses/sec | 159,423.43 |
| Avg Latency | 11.0ms |
| p50 | 11.071ms |
| p90 | 14.911ms |
| p99 | 20.223ms |
| p99.9 | 29.439ms |

| Operation | Ops/sec | KB/sec | Avg Latency | p50 | p99 | p99.9 |
|-----------|---------|--------|-------------|-----|-----|-------|
| SET | 15,959.64 | 4,737.90 | 11.384ms | 11.071ms | 20.223ms | 29.439ms |
| GET | 159,588.36 | 6,274.48 | 11.382ms | 11.071ms | 20.223ms | 29.439ms |

### Replica 3: memtier-setget-v9xdz (node: vmss000003)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **175,783.07** |
| KB/sec | 11,027.18 |
| Hits/sec | 165.32 |
| Misses/sec | 159,636.72 |
| Avg Latency | 11.0ms |
| p50 | 11.007ms |
| p90 | 14.911ms |
| p99 | 20.351ms |
| p99.9 | 28.927ms |

| Operation | Ops/sec | KB/sec | Avg Latency | p50 | p99 | p99.9 |
|-----------|---------|--------|-------------|-----|-----|-------|
| SET | 15,981.02 | 4,744.25 | 11.364ms | 11.007ms | 20.223ms | 29.055ms |
| GET | 159,802.05 | 6,282.93 | 11.362ms | 11.007ms | 20.351ms | 28.927ms |

### Replica 4: memtier-setget-vqz2h (node: vmss000001)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **180,991.59** |
| KB/sec | 11,353.41 |
| Hits/sec | 168.24 |
| Misses/sec | 164,368.84 |
| Avg Latency | 11.0ms |
| p50 | 10.815ms |
| p90 | 14.591ms |
| p99 | 19.839ms |
| p99.9 | 29.567ms |

| Operation | Ops/sec | KB/sec | Avg Latency | p50 | p99 | p99.9 |
|-----------|---------|--------|-------------|-----|-----|-------|
| SET | 16,454.50 | 4,884.82 | 11.136ms | 10.815ms | 19.839ms | 29.567ms |
| GET | 164,537.09 | 6,468.59 | 11.133ms | 10.815ms | 19.839ms | 29.567ms |

### SET/GET Aggregate

| Metric | Value |
|--------|-------|
| **Total Ops/sec** | **718,080.60** |
| Total SET Ops/sec | 65,282.95 |
| Total GET Ops/sec | 652,797.66 |
| Avg p50 | 10.847ms |
| Avg p90 | 14.655ms |
| Avg p99 | 19.967ms |
| Avg p99.9 | 29.343ms |

---

## HSET/HGET — Per-Replica Detail

### Replica 1: memtier-hset-4m6m4 (node: vmss000002)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **177,984.03** |
| KB/sec | 28,446.02 |
| Avg Latency | 11.0ms |
| p50 | 10.943ms |
| p90 | 14.719ms |
| p99 | 19.839ms |
| p99.9 | 29.055ms |

### Replica 2: memtier-hset-k9l8t (node: vmss000001)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **174,553.02** |
| KB/sec | 27,897.92 |
| Avg Latency | 11.0ms |
| p50 | 11.135ms |
| p90 | 14.975ms |
| p99 | 20.223ms |
| p99.9 | 30.207ms |

### Replica 3: memtier-hset-nw66c (node: vmss000000)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **183,225.04** |
| KB/sec | 29,283.17 |
| Avg Latency | 10.0ms |
| p50 | 10.623ms |
| p90 | 14.335ms |
| p99 | 19.455ms |
| p99.9 | 29.439ms |

### Replica 4: memtier-hset-t4hlx (node: vmss000003)

| Metric | Value |
|--------|-------|
| **Ops/sec** | **173,985.97** |
| KB/sec | 27,807.33 |
| Avg Latency | 11.0ms |
| p50 | 11.199ms |
| p90 | 15.039ms |
| p99 | 20.223ms |
| p99.9 | 29.055ms |

### HSET/HGET Aggregate

| Metric | Value |
|--------|-------|
| **Total Ops/sec** | **709,748.06** |
| Avg p50 | 10.975ms |
| Avg p90 | 14.767ms |
| Avg p99 | 19.935ms |
| Avg p99.9 | 29.439ms |

---

## Observations

1. **HSET/HGET throughput is within 1.2% of SET/GET** — hash operations add negligible overhead at 256-byte payload size.

2. **Server load peaked at 86%** — there is ~14% headroom remaining. Increasing clients or pipeline depth could push throughput closer to the Redis limit.

3. **Consistent per-replica performance** — all 4 replicas delivered 174K–186K ops/sec, confirming the anti-affinity and host networking configuration distributes load evenly.

4. **~10,457 unique keys created** — out of the 10M keyspace, only ~10K keys were written during the 120s test (Gaussian distribution concentrates writes). Misses/sec is high because GET requests hit keys that haven't been SET yet.

5. **Memory usage: 446 MB (1% of 24 GB)** — the dataset is small relative to the cache size. A larger keyspace or longer test would utilise more memory.

6. **Cache latency (server-side): ~3.9ms** — this is the Redis-reported latency, compared to 10.8ms client-side p50. The ~7ms delta is TLS overhead + network round-trip through the private endpoint.

7. **Pipeline depth of 10 inflates client-side latency** — the 10.8ms p50 is the time for 10 pipelined commands to complete. Per-command latency is effectively ~1ms.

## Potential Optimisations

- **Increase `CLIENTS` to 100+** — server load at 86% suggests Redis can handle more connections.
- **Increase `PIPELINE` to 20–50** — trades latency for throughput if targeting peak ops/sec.
- **Scale to 8 pods** — could approach 1.4M ops/sec if Redis is not the bottleneck (would need larger AKS node pool).
- **Larger Redis SKU** (B50/B100) — more shards for higher theoretical throughput ceiling.
- **Pre-populate keyspace** — reduces cache misses, which may improve throughput slightly.
